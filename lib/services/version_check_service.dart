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
import 'play_update_adapter.dart';

/// Installed package identity. [versionName] is display-only;
/// [versionCode] (Android `longVersionCode`) is the update authority.
class InstalledVersion {
  const InstalledVersion({required this.versionName, this.versionCode});

  final String versionName;
  final int? versionCode;
}

typedef VersionConfigFetcher = Future<Map<String, dynamic>> Function();
typedef InstalledVersionLoader = Future<InstalledVersion> Function();
typedef StoreLauncher = Future<bool> Function(Uri uri);
typedef PreferencesLoader = Future<SharedPreferences> Function();
typedef PlayUpdateChecker = Future<PlayUpdateStatus> Function();
typedef PlayImmediateStarter = Future<PlayStartOutcome> Function();

/// Where the Google Play leg of the mandatory-update flow currently stands.
/// The custom `UpdateGateScreen` stays visible for every non-idle phase —
/// Play is an enhancement over the gate, never a replacement for it.
enum PlayGatePhase {
  /// No Play activity pending (gate may still be up via the store fallback).
  idle,

  /// Asking Play for update availability.
  checking,

  /// Google's fullscreen IMMEDIATE update UI has been handed control.
  starting,

  /// Play answered but has no update that satisfies the policy yet
  /// (staged rollout, release not published). Never pretend an install
  /// has started.
  notYetAvailable,

  /// Play In-App Updates cannot run (sideloaded install / no Play
  /// services). Update Now falls back to the official store listing.
  unavailable,

  /// Play check/start failed or the user cancelled. Retry is available.
  failed,
}

/// Startup update gate and remote version-policy client.
///
/// The gate is deliberately stateful: [VersionCheckService.instance] is
/// listened to by `_Root`, which renders the blocking update screen instead of
/// the main app whenever [canEnterApp] is false.
///
/// Comparison authority: integer versionCode whenever the policy defines a
/// `minimumSupportedVersionCode`; legacy versionName only for policies that
/// carry no code floor. See [UpdatePolicy.requiresUpdate].
///
/// Failure policy:
///  * A previously fetched policy is cached for [cacheMaxAge]. While the
///    remote endpoint is unavailable, a cached mandatory update still blocks.
///  * If no usable policy exists, startup shows a retry screen. It never
///    silently allows an unverified client into the app.
///  * A malformed payload is rejected as a whole and cannot accidentally force
///    an update.
///  * When the policy is code-based but the installed versionCode cannot be
///    read, the client blocks in the retry state (unverifiable), never in a
///    false mandatory state and never silently unlocked.
///
/// Google Play: when the gate is mandatory this service runs the official
/// In-App Updates IMMEDIATE flow through [PlayUpdateAdapter] and falls back
/// to the custom gate + store listing whenever Play is unavailable, fails, or
/// is cancelled. FLEXIBLE updates are never used for mandatory updates.
class VersionCheckService extends ChangeNotifier {
  static final VersionCheckService instance = VersionCheckService._();

  @visibleForTesting
  VersionCheckService.forTesting({
    VersionConfigFetcher? fetchConfig,
    InstalledVersionLoader? loadInstalledVersion,
    PreferencesLoader? loadPreferences,
    StoreLauncher? launchStore,
    PlayUpdateChecker? playCheck,
    PlayImmediateStarter? playStart,
    DateTime Function()? clock,
  }) : this._(
         fetchConfig: fetchConfig,
         loadInstalledVersion: loadInstalledVersion,
         loadPreferences: loadPreferences,
         launchStore: launchStore,
         playCheck: playCheck,
         playStart: playStart,
         clock: clock,
       );

  VersionCheckService._({
    VersionConfigFetcher? fetchConfig,
    InstalledVersionLoader? loadInstalledVersion,
    PreferencesLoader? loadPreferences,
    StoreLauncher? launchStore,
    PlayUpdateChecker? playCheck,
    PlayImmediateStarter? playStart,
    DateTime Function()? clock,
  }) : _fetchConfig = fetchConfig ?? _fetchConfigFromApi,
       _loadInstalledVersion =
           loadInstalledVersion ?? _loadInstalledFromPlatform,
       _loadPreferences = loadPreferences ?? SharedPreferences.getInstance,
       _launchStore = launchStore ?? _launchExternalStore,
       _playCheck = playCheck ?? const PlayUpdateAdapter().check,
       _playStart = playStart ?? const PlayUpdateAdapter().startImmediate,
       _clock = clock ?? DateTime.now;

  static const String _cacheKey = 'sajda_version_policy_v1';
  static const Duration cacheMaxAge = Duration(days: 7);
  static const String _logTag = '[VersionCheck]';

  final VersionConfigFetcher _fetchConfig;
  final InstalledVersionLoader _loadInstalledVersion;
  final PreferencesLoader _loadPreferences;
  final StoreLauncher _launchStore;
  final PlayUpdateChecker _playCheck;
  final PlayImmediateStarter _playStart;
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
  InstalledVersion? _installed;
  UpdatePolicy? _policy;
  DateTime? _policyFetchedAt;
  Future<void>? _refreshInFlight;

  PlayGatePhase _playPhase = PlayGatePhase.idle;
  String _playDetail = '';
  bool _playDeniedThisSession = false;
  Future<void>? _playFlowInFlight;

  UpdatePolicy? get policy => _policy;
  String? get currentVersion => _installed?.versionName;
  int? get installedVersionCode => _installed?.versionCode;
  String? get lastError => _lastError;
  bool get isChecking => _isChecking;
  bool get needsRetry => _needsRetry;
  bool get isGateRequired => _gateRequired;
  bool get usingCachedPolicy => _usingCachedPolicy;
  bool get storeReturnUnresolved => _storeReturnUnresolved;
  PlayGatePhase get playPhase => _playPhase;
  String get playDetail => _playDetail;
  bool get isInitializing =>
      !_initialized || (_policy == null && !_needsRetry && !_gateRequired);
  bool get hasMinimumVersion {
    final activePolicy = _policy;
    if (activePolicy == null) return false;
    return activePolicy.minimumSupportedVersion != '0.0.0' ||
        activePolicy.minimumSupportedVersionCode != null;
  }

  /// Display label for the mandatory floor: versionName when the policy
  /// carries one, plus the versionCode build when known.
  String get requiredVersionLabel {
    final activePolicy = _policy;
    if (activePolicy == null) return '';
    final name = activePolicy.effectiveMinimumVersion;
    final code = activePolicy.effectiveMinimumVersionCode;
    if (name != '0.0.0' && code != null) return '$name (build $code)';
    if (name != '0.0.0') return name;
    if (code != null) return 'build $code';
    return '';
  }

  /// Legacy display getter (versionName floor only).
  String get requiredVersion => _policy?.effectiveMinimumVersion ?? '';
  String get latestVersion => _policy?.latestVersion ?? '';
  int? get latestVersionCode => _policy?.latestVersionCode;
  int? get requiredVersionCode => _policy?.effectiveMinimumVersionCode;
  String get updateMessage => _policy?.message ?? '';
  String get storeUrl => _policy?.storeUrl ?? UpdatePolicy.fallbackStoreUrl;

  /// False while policy/version is unknown, required, stale, or unverifiable.
  /// The main shell must not be mounted while this is false.
  bool get canEnterApp {
    final activePolicy = _policy;
    final installed = _installed;
    if (activePolicy == null ||
        installed == null ||
        _needsRetry ||
        _gateRequired ||
        _versionReadFailed) {
      return false;
    }
    if (_usingCachedPolicy &&
        !_cacheIsAcceptable &&
        !activePolicy.requiresUpdate(
          installed.versionName,
          installedVersionCode: installed.versionCode,
        )) {
      return false;
    }
    return true;
  }

  bool get offersOptionalUpdate {
    final installed = _installed;
    final activePolicy = _policy;
    if (installed == null || activePolicy == null || !canEnterApp) {
      return false;
    }
    return activePolicy.offersOptionalUpdate(
      installed.versionName,
      installedVersionCode: installed.versionCode,
    );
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
  /// soon as the installed package satisfies the policy, and so an
  /// interrupted immediate update (DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS)
  /// is resumed.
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
    // An explicit retry re-arms the automatic Play flow after a cancellation.
    _playDeniedThisSession = false;
    await _refreshInstalledVersion();
    await _refreshRemote(markChecking: true);
    if (_gateRequired) _schedulePlayFlow(force: true);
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
    } else {
      debugPrint('$_logTag failed to open store listing: $url');
    }
    return opened;
  }

  /// The gate's "Update Now" action: Google's native IMMEDIATE flow first,
  /// the official Play Store listing as fallback when Play cannot run
  /// (sideload, API failure, cancellation). Returns false only when neither
  /// could be started. Never reports success it did not achieve.
  Future<bool> startUpdateFromGate() async {
    if (!_gateRequired) return false;
    await _runPlayFlow(force: true);
    if (_playPhase == PlayGatePhase.starting) {
      return true; // Google's fullscreen UI has control.
    }
    return openStore();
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
      debugPrint(
        '$_logTag restored cached policy '
        '(min=${parsed.minimumSupportedVersion}'
        '${parsed.minimumSupportedVersionCode != null ? ' code ${parsed.minimumSupportedVersionCode}' : ''}, '
        'force=${parsed.forceUpdate})',
      );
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
      final installed = await _loadInstalledVersion();
      if (installed.versionName.trim().isEmpty) {
        throw const FormatException('Empty version');
      }
      _installed = InstalledVersion(
        versionName: installed.versionName.trim(),
        versionCode: installed.versionCode,
      );
      _versionReadFailed = false;
      _lastError = null;
    } catch (_) {
      _versionReadFailed = true;
      _needsRetry = true;
      debugPrint('$_logTag failed to read installed version');
    }
  }

  void _evaluatePolicy() {
    final activePolicy = _policy;
    final installed = _installed;
    if (activePolicy == null || installed == null) {
      _gateRequired = false;
      return;
    }

    final minCode = activePolicy.effectiveMinimumVersionCode;
    final installedCode = installed.versionCode;
    if (minCode != null && installedCode == null) {
      // Code-based policy, unreadable installed code: unverifiable.
      // Block in the retry state — never silently unlock, never claim a
      // mandatory update we cannot evaluate.
      _gateRequired = false;
      _needsRetry = true;
      _versionReadFailed = true;
      debugPrint(
        '$_logTag policy requires versionCode $minCode but the installed '
        'versionCode could not be read',
      );
      return;
    }

    final wasGated = _gateRequired;
    _gateRequired = activePolicy.requiresUpdate(
      installed.versionName,
      installedVersionCode: installedCode,
    );
    if (_gateRequired) {
      _needsRetry = false;
      _versionReadFailed = false;
      if (!wasGated) {
        debugPrint(
          '$_logTag MANDATORY gate ON: installed '
          '${installed.versionName}${installedCode != null ? ' (code $installedCode)' : ''} '
          '< required ${activePolicy.effectiveMinimumVersion}'
          '${minCode != null ? ' (code $minCode)' : ''} '
          '[policy ${activePolicy.policyVersion.isEmpty ? '-' : activePolicy.policyVersion}]',
        );
      }
      _schedulePlayFlow();
    } else {
      if (wasGated) {
        debugPrint(
          '$_logTag MANDATORY gate OFF: installed '
          '${installed.versionName}${installedCode != null ? ' (code $installedCode)' : ''} '
          'satisfies the policy',
        );
      }
      _storeReturnUnresolved = false;
      if (_cacheIsAcceptable) {
        // A transient version-read failure is resolved by the fresh read above.
        _needsRetry = false;
      }
    }
  }

  // ---------------------------------------------------------------------
  // Google Play In-App Updates (IMMEDIATE only) — orchestrated here so the
  // app has exactly one authoritative update flow.
  // ---------------------------------------------------------------------

  void _schedulePlayFlow({bool force = false}) {
    if (!_gateRequired || _disposed) return;
    if (_playFlowInFlight != null) return;
    unawaited(_runPlayFlow(force: force));
  }

  Future<void> _runPlayFlow({bool force = false}) async {
    if (!_gateRequired || _disposed) return;
    final existing = _playFlowInFlight;
    if (existing != null) return existing;
    final future = _doRunPlayFlow(force: force);
    _playFlowInFlight = future;
    return future.whenComplete(() {
      if (identical(_playFlowInFlight, future)) _playFlowInFlight = null;
    });
  }

  Future<void> _doRunPlayFlow({required bool force}) async {
    _setPlayPhase(PlayGatePhase.checking);
    final status = await _playCheck();
    if (_disposed) return;
    if (!_gateRequired) {
      _setPlayPhase(PlayGatePhase.idle);
      return;
    }

    switch (status.support) {
      case PlaySupport.unsupported:
        // Sideloaded install / no Play services: the custom gate and the
        // store listing remain the only honest path.
        _setPlayPhase(PlayGatePhase.unavailable, detail: status.detail);
        debugPrint(
          '$_logTag Play In-App Updates unavailable (${status.detail}); '
          'gate falls back to the store listing',
        );
        return;
      case PlaySupport.error:
        _setPlayPhase(PlayGatePhase.failed, detail: status.detail);
        debugPrint('$_logTag Play update check failed: ${status.detail}');
        return;
      case PlaySupport.supported:
        break;
    }

    if (status.updateInProgress) {
      // Resume a previously accepted immediate update that was interrupted.
      debugPrint('$_logTag resuming interrupted immediate update');
      await _startPlayImmediate();
      return;
    }
    if (!status.updateAvailable) {
      _setPlayPhase(PlayGatePhase.notYetAvailable);
      debugPrint(
        '$_logTag Play has no update for this install yet while the policy '
        'still mandates one — keeping the gate, no install claimed',
      );
      return;
    }
    final minCode = _policy?.effectiveMinimumVersionCode;
    final available = status.availableVersionCode;
    if (minCode != null && available != null && available < minCode) {
      _setPlayPhase(
        PlayGatePhase.notYetAvailable,
        detail: 'play=$available<min=$minCode',
      );
      debugPrint(
        '$_logTag Play update (code $available) does not satisfy the '
        'policy floor (code $minCode) — keeping the gate',
      );
      return;
    }
    if (_playDeniedThisSession && !force) {
      // The user already declined this session; wait for an explicit
      // Update Now / Retry instead of nagging on every resume.
      _setPlayPhase(PlayGatePhase.idle, detail: 'cancelled-this-session');
      return;
    }
    await _startPlayImmediate();
  }

  Future<void> _startPlayImmediate() async {
    _setPlayPhase(PlayGatePhase.starting);
    final outcome = await _playStart();
    if (_disposed) return;
    switch (outcome) {
      case PlayStartOutcome.started:
        debugPrint(
          '$_logTag Play immediate update started (Play performs install '
          '+ restart)',
        );
        // If Play returns control without restarting (rare), re-verify the
        // installed package before keeping or lifting the gate.
        await _refreshInstalledVersion();
        _evaluatePolicy(); // play-flow scheduling is suppressed in-flight
        _setPlayPhase(PlayGatePhase.idle, detail: 'accepted');
        _notify();
      case PlayStartOutcome.denied:
        _playDeniedThisSession = true;
        _setPlayPhase(PlayGatePhase.failed, detail: 'cancelled');
        debugPrint('$_logTag user cancelled the Play update flow');
      case PlayStartOutcome.failed:
        _setPlayPhase(PlayGatePhase.failed, detail: 'start-failed');
        debugPrint('$_logTag Play immediate update failed to start');
      case PlayStartOutcome.unsupported:
        _setPlayPhase(PlayGatePhase.unavailable, detail: 'start-unsupported');
        debugPrint(
          '$_logTag Play refused the immediate flow (not Play-installed?)',
        );
    }
  }

  void _setPlayPhase(PlayGatePhase phase, {String detail = ''}) {
    if (_playPhase == phase && _playDetail == detail) return;
    _playPhase = phase;
    _playDetail = detail;
    debugPrint(
      '$_logTag play phase → $phase${detail.isEmpty ? '' : ' ($detail)'}',
    );
    _notify();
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
      if (parsed == null) {
        debugPrint('$_logTag rejected malformed app-config payload');
        throw const FormatException('Invalid policy');
      }

      _policy = parsed;
      _policyFetchedAt = _clock().toUtc();
      _usingCachedPolicy = false;
      await _saveCache(parsed, _policyFetchedAt!);
      debugPrint(
        '$_logTag policy fetched: min=${parsed.minimumSupportedVersion}'
        '${parsed.minimumSupportedVersionCode != null ? ' (code ${parsed.minimumSupportedVersionCode})' : ''}, '
        'latest=${parsed.latestVersion}'
        '${parsed.latestVersionCode != null ? ' (code ${parsed.latestVersionCode})' : ''}, '
        'force=${parsed.forceUpdate}',
      );

      if (_installed == null || _versionReadFailed) {
        await _refreshInstalledVersion();
      }
      _evaluatePolicy();
      if (_installed != null && !_versionReadFailed) {
        _needsRetry = false;
        _lastError = null;
      }
    } catch (error) {
      _lastError = error is TimeoutException ? 'timeout' : 'unavailable';
      debugPrint('$_logTag app-config fetch failed: $_lastError');
      _handlePolicyFailure();
    } finally {
      _isChecking = false;
      _notify();
    }
  }

  void _handlePolicyFailure() {
    final installed = _installed;
    final activePolicy = _policy;
    if (activePolicy == null || installed == null) {
      // No verified policy at all: retry screen (user action required),
      // never a permanent lock and never a false mandatory state.
      _needsRetry = true;
      return;
    }
    if (activePolicy.requiresUpdate(
      installed.versionName,
      installedVersionCode: installed.versionCode,
    )) {
      // A confirmed mandatory policy keeps blocking through outages.
      _gateRequired = true;
      _needsRetry = false;
      _schedulePlayFlow();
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
    final current = _installed?.versionName;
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
              isUrdu ? 'نیا ورژن دستیاب ہے' : 'Update Available',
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
                    ? 'ایپ کا نیا ورژن Play Store پر دستیاب ہے۔ بہترین تجربے کے لیے اپ ڈیٹ کریں۔'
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
                      ? 'آپ کا ورژن: $current\nنیا ورژن: ${activePolicy.latestVersion}'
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
                    isUrdu ? 'ابھی اپ ڈیٹ کریں 🚀' : 'Update Now 🚀',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    isUrdu ? 'بعد میں' : 'Later',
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

  /// Reads the installed package. `package_info_plus` is preferred because
  /// its Android `buildNumber` is the platform `longVersionCode`
  /// (verified in package_info_plus `PackageInfoPlugin.kt`), which is the
  /// integer Google Play compares. The native `sajda/app_info` channel is a
  /// fallback and also reports `versionCode`.
  static Future<InstalledVersion> _loadInstalledFromPlatform() async {
    try {
      final info = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 5),
      );
      final name = info.version.trim();
      if (name.isNotEmpty) {
        return InstalledVersion(
          versionName: name,
          versionCode: int.tryParse(info.buildNumber.trim()),
        );
      }
    } catch (_) {
      // Fall through to the native channel.
    }
    if (Platform.isAndroid) {
      try {
        final result = await const MethodChannel(
          'sajda/app_info',
        ).invokeMapMethod<String, dynamic>('getVersion');
        final version = (result?['version'] ?? '').toString().trim();
        if (version.isNotEmpty) {
          return InstalledVersion(
            versionName: version,
            versionCode: int.tryParse(
              (result?['versionCode'] ?? '').toString().trim(),
            ),
          );
        }
      } catch (_) {
        // Handled by the caller as a version-read failure.
      }
    }
    throw StateError('Unable to read the installed app version');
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
