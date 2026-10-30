import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/update_policy.dart';
import '../theme/app_theme.dart';
import 'api_client.dart';

typedef VersionConfigFetcher = Future<Map<String, dynamic>> Function();
typedef InstalledVersionLoader = Future<String> Function();
typedef StoreLauncher = Future<bool> Function(Uri uri);
typedef PreferencesLoader = Future<SharedPreferences> Function();

/// Startup update gate and remote version-policy client.
///
/// The gate is deliberately stateful: [VersionCheckService.instance] is
/// listened to by `_Root`, which renders the blocking update screen instead of
/// the main app whenever [canEnterApp] is false.
///
/// Failure policy:
///  * A previously fetched policy is cached for [cacheMaxAge]. While the
///    remote endpoint is unavailable, a cached mandatory update still blocks.
///  * If no usable policy exists, startup shows a retry screen. It never
///    silently allows an unverified client into the app.
///  * A malformed payload is rejected as a whole and cannot accidentally force
///    an update.
class VersionCheckService extends ChangeNotifier {
  static final VersionCheckService instance = VersionCheckService._();

  @visibleForTesting
  VersionCheckService.forTesting({
    VersionConfigFetcher? fetchConfig,
    InstalledVersionLoader? loadInstalledVersion,
    PreferencesLoader? loadPreferences,
    StoreLauncher? launchStore,
    DateTime Function()? clock,
  }) : this._(
         fetchConfig: fetchConfig,
         loadInstalledVersion: loadInstalledVersion,
         loadPreferences: loadPreferences,
         launchStore: launchStore,
         clock: clock,
       );

  VersionCheckService._({
    VersionConfigFetcher? fetchConfig,
    InstalledVersionLoader? loadInstalledVersion,
    PreferencesLoader? loadPreferences,
    StoreLauncher? launchStore,
    DateTime Function()? clock,
  }) : _fetchConfig = fetchConfig ?? _fetchConfigFromApi,
       _loadInstalledVersion =
           loadInstalledVersion ?? _loadInstalledVersionFromPlatform,
       _loadPreferences = loadPreferences ?? SharedPreferences.getInstance,
       _launchStore = launchStore ?? _launchExternalStore,
       _clock = clock ?? DateTime.now;

  static const String _cacheKey = 'sajda_version_policy_v1';
  static const Duration cacheMaxAge = Duration(days: 7);

  final VersionConfigFetcher _fetchConfig;
  final InstalledVersionLoader _loadInstalledVersion;
  final PreferencesLoader _loadPreferences;
  final StoreLauncher _launchStore;
  final DateTime Function() _clock;

  bool _initialized = false;
  bool _disposed = false;
  bool _isChecking = false;
  bool _needsRetry = false;
  bool _gateRequired = false;
  bool _usingCachedPolicy = false;
  bool _awaitingStoreReturn = false;
  bool _storeReturnUnresolved = false;
  bool _versionReadFailed = false;
  String? _lastError;
  String? _currentVersion;
  UpdatePolicy? _policy;
  DateTime? _policyFetchedAt;
  Future<void>? _refreshInFlight;

  UpdatePolicy? get policy => _policy;
  String? get currentVersion => _currentVersion;
  String? get lastError => _lastError;
  bool get isChecking => _isChecking;
  bool get needsRetry => _needsRetry;
  bool get isGateRequired => _gateRequired;
  bool get usingCachedPolicy => _usingCachedPolicy;
  bool get storeReturnUnresolved => _storeReturnUnresolved;
  bool get isInitializing =>
      !_initialized || (_policy == null && !_needsRetry && !_gateRequired);
  bool get hasMinimumVersion => _policy?.minimumSupportedVersion != '0.0.0';
  String get requiredVersion => _policy?.effectiveMinimumVersion ?? '';
  String get latestVersion => _policy?.latestVersion ?? '';
  String get updateMessage => _policy?.message ?? '';
  String get storeUrl => _policy?.storeUrl ?? UpdatePolicy.fallbackStoreUrl;

  /// False while policy/version is unknown, required, stale, or unverifiable.
  /// The main shell must not be mounted while this is false.
  bool get canEnterApp {
    if (_policy == null ||
        _currentVersion == null ||
        _needsRetry ||
        _gateRequired ||
        _versionReadFailed) {
      return false;
    }
    if (_usingCachedPolicy &&
        !_cacheIsAcceptable &&
        !_policy!.requiresUpdate(_currentVersion!)) {
      return false;
    }
    return true;
  }

  bool get offersOptionalUpdate {
    final current = _currentVersion;
    final activePolicy = _policy;
    if (current == null || activePolicy == null || !canEnterApp) return false;
    return activePolicy.offersOptionalUpdate(current);
  }

  bool get _cacheIsAcceptable {
    final fetchedAt = _policyFetchedAt;
    if (fetchedAt == null) return false;
    final age = _clock().toUtc().difference(fetchedAt);
    return age <= cacheMaxAge;
  }

  /// Starts the launch check. Safe to call multiple times.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _restoreCache();
    if (_policy != null) {
      await _refreshInstalledVersion();
      _evaluatePolicy();
      _notify();
    }

    if (_policy == null) {
      await _refreshRemote(markChecking: true);
    } else {
      // Let the cached policy unblock/block immediately, then refresh in the
      // background so a newly raised minimum takes effect without a restart.
      unawaited(_refreshRemote(markChecking: false));
    }
  }

  /// Re-reads the installed version and, when needed, refreshes the policy.
  /// Called on app resume so returning from Google Play removes the gate as
  /// soon as the installed package satisfies the policy.
  Future<void> refreshOnResume() async {
    if (!_initialized) return;
    final returningFromStore = _awaitingStoreReturn;
    _awaitingStoreReturn = false;

    await _refreshInstalledVersion();
    _evaluatePolicy();
    if (returningFromStore && _gateRequired) {
      _storeReturnUnresolved = true;
    }
    if (!_gateRequired) _storeReturnUnresolved = false;

    if (returningFromStore ||
        _policy == null ||
        (!_cacheIsAcceptable && !_gateRequired)) {
      unawaited(_refreshRemote(markChecking: false));
    }
    _notify();
  }

  Future<void> retry() async {
    await _refreshInstalledVersion();
    await _refreshRemote(markChecking: true);
  }

  /// Opens the official store listing. Returns false when the device cannot
  /// launch it; the gate stays visible in either case.
  Future<bool> openStore() async {
    final url = storeUrl;
    if (!UpdatePolicy.isTrustedStoreUrl(url)) return false;
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    final opened = await _launchStore(uri);
    if (opened) {
      _awaitingStoreReturn = true;
      _storeReturnUnresolved = false;
      _notify();
    }
    return opened;
  }

  Future<void> _restoreCache() async {
    try {
      final prefs = await _loadPreferences();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await prefs.remove(_cacheKey);
        return;
      }
      final wrapper = Map<String, dynamic>.from(decoded);
      final policyMap = wrapper['policy'];
      final fetchedAt = DateTime.tryParse(
        (wrapper['fetched_at'] ?? '').toString(),
      );
      if (policyMap is! Map || fetchedAt == null) {
        await prefs.remove(_cacheKey);
        return;
      }
      final parsed = UpdatePolicy.tryParse(
        Map<String, dynamic>.from(policyMap),
      );
      if (parsed == null) {
        await prefs.remove(_cacheKey);
        return;
      }
      _policy = parsed;
      _policyFetchedAt = fetchedAt.toUtc();
      _usingCachedPolicy = true;
    } catch (_) {
      // Corrupt cache is equivalent to no cache.
    }
  }

  Future<void> _saveCache(UpdatePolicy policy, DateTime fetchedAt) async {
    try {
      final prefs = await _loadPreferences();
      await prefs.setString(
        _cacheKey,
        jsonEncode({
          'policy': policy.toJson(),
          'fetched_at': fetchedAt.toUtc().toIso8601String(),
        }),
      );
    } catch (_) {
      // A cache write failure must not affect the current session.
    }
  }

  Future<void> _refreshInstalledVersion() async {
    try {
      final version = (await _loadInstalledVersion()).trim();
      if (version.isEmpty) throw const FormatException('Empty version');
      _currentVersion = version;
      _versionReadFailed = false;
      _lastError = null;
    } catch (_) {
      _versionReadFailed = true;
      _needsRetry = true;
    }
  }

  void _evaluatePolicy() {
    final current = _currentVersion;
    final activePolicy = _policy;
    if (activePolicy == null || current == null) {
      _gateRequired = false;
      return;
    }
    _gateRequired = activePolicy.requiresUpdate(current);
    if (_gateRequired) {
      _needsRetry = false;
      _versionReadFailed = false;
    } else {
      _storeReturnUnresolved = false;
      if (_cacheIsAcceptable) {
        // A transient version-read failure is resolved by the fresh read above.
        _needsRetry = false;
      }
    }
  }

  Future<void> _refreshRemote({required bool markChecking}) {
    final existing = _refreshInFlight;
    if (existing != null) return existing;

    final future = _doRefreshRemote(markChecking: markChecking);
    _refreshInFlight = future;
    return future.whenComplete(() {
      if (identical(_refreshInFlight, future)) _refreshInFlight = null;
    });
  }

  Future<void> _doRefreshRemote({required bool markChecking}) async {
    if (markChecking) {
      _isChecking = true;
      _lastError = null;
      _notify();
    }

    try {
      final data = await _fetchConfig();
      final parsed = UpdatePolicy.tryParse(data);
      if (parsed == null) throw const FormatException('Invalid policy');

      _policy = parsed;
      _policyFetchedAt = _clock().toUtc();
      _usingCachedPolicy = false;
      await _saveCache(parsed, _policyFetchedAt!);

      if (_currentVersion == null || _versionReadFailed) {
        await _refreshInstalledVersion();
      }
      _evaluatePolicy();
      if (_currentVersion != null) {
        _needsRetry = false;
        _lastError = null;
      }
    } catch (error) {
      _lastError = error is TimeoutException ? 'timeout' : 'unavailable';
      _handlePolicyFailure();
    } finally {
      _isChecking = false;
      _notify();
    }
  }

  void _handlePolicyFailure() {
    final current = _currentVersion;
    final activePolicy = _policy;
    if (activePolicy == null || current == null) {
      _needsRetry = true;
      return;
    }
    if (activePolicy.requiresUpdate(current)) {
      _gateRequired = true;
      _needsRetry = false;
      return;
    }
    if (!_cacheIsAcceptable) {
      _needsRetry = true;
      _gateRequired = false;
      return;
    }
    _needsRetry = false;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Numeric dotted-version comparison retained for existing callers/tests.
  static int compareVersions(String a, String b) {
    return UpdatePolicy.compareVersions(a, b);
  }

  /// Soft (optional) popup. The mandatory gate uses the full-screen
  /// `UpdateGateScreen` and never calls this method.
  Future<void> showSoftUpdateDialog(BuildContext context) {
    final activePolicy = _policy;
    final current = _currentVersion;
    if (activePolicy == null || current == null) return Future.value();

    final isUrdu = Localizations.maybeLocaleOf(context)?.languageCode == 'ur';
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titlePadding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        actionsPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        title: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: AppColors.gradientTeal,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(
                Icons.system_update_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isUrdu ? 'Ù†ÛŒØ§ ÙˆØ±Ú˜Ù† Ø¯Ø³ØªÛŒØ§Ø¨ ÛÛ’' : 'Update Available',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isUrdu
                    ? 'Ø§ÛŒÙ¾ Ú©Ø§ Ù†ÛŒØ§ ÙˆØ±Ú˜Ù† Play Store Ù¾Ø± Ø¯Ø³ØªÛŒØ§Ø¨ ÛÛ’Û” Ø¨ÛØªØ±ÛŒÙ† ØªØ¬Ø±Ø¨Û’ Ú©Û’ Ù„ÛŒÛ’ Ø§Ù¾ ÚˆÛŒÙ¹ Ú©Ø±ÛŒÚºÛ”'
                    : 'A new version of the app is on the Play Store. Update for the best experience.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: Theme.of(dialogContext).textTheme.bodySmall?.color,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isUrdu
                      ? 'Ø¢Ù¾ Ú©Ø§ ÙˆØ±Ú˜Ù†: $current\nÙ†ÛŒØ§ ÙˆØ±Ú˜Ù†: ${activePolicy.latestVersion}'
                      : 'Your version: $current\nNew version: ${activePolicy.latestVersion}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              if (activePolicy.message.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  activePolicy.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Theme.of(dialogContext).textTheme.bodySmall?.color,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ElevatedButton(
                  onPressed: openStore,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    isUrdu
                        ? 'Ø§Ø¨Ú¾ÛŒ ÚˆÛŒÙ¹ Ú©Ø±ÛŒÚº ðŸš€'
                        : 'Update Now ðŸš€',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    isUrdu ? 'Ø¨Ø¹Ø¯ Ù…ÛŒÚº' : 'Later',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(dialogContext).textTheme.bodySmall?.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Future<Map<String, dynamic>> _fetchConfigFromApi() async {
    final json = await ApiClient.instance.get(
      '/app-config',
      timeout: const Duration(seconds: 8),
    );
    final data = json['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Invalid app-config payload');
  }

  static Future<String> _loadInstalledVersionFromPlatform() async {
    if (Platform.isAndroid) {
      try {
        final result = await const MethodChannel(
          'sajda/app_info',
        ).invokeMapMethod<String, dynamic>('getVersion');
        final version = (result?['version'] ?? '').toString().trim();
        if (version.isNotEmpty) return version;
      } catch (_) {
        // Fall through to package_info_plus when the native channel is
        // unavailable (for example in a desktop test harness).
      }
    }
    final info = await PackageInfo.fromPlatform();
    return info.version.trim();
  }

  static Future<bool> _launchExternalStore(Uri uri) async {
    try {
      if (!await canLaunchUrl(uri)) return false;
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
