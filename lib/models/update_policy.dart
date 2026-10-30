/// Remote version policy for the mandatory-update gate.
///
/// The backend is the source of truth. This model validates the payload
/// defensively so a malformed response can never crash startup or force an
/// unexpected update. Legacy fields (`min_required_version`, `play_store_url`,
/// `release_notes`) remain supported for older backend deployments.
class UpdatePolicy {
  const UpdatePolicy({
    required this.minimumSupportedVersion,
    required this.latestVersion,
    required this.storeUrl,
    required this.forceUpdate,
    required this.message,
    required this.policyVersion,
  });

  static const String fallbackStoreUrl =
      'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

  static final RegExp _versionPattern = RegExp(
    r'^\d{1,9}(?:\.\d{1,9}){0,3}(?:\+[0-9A-Za-z.-]+)?$',
  );

  static const Set<String> _trustedStoreHosts = {
    'play.google.com',
    'apps.apple.com',
    'itunes.apple.com',
  };

  final String minimumSupportedVersion;
  final String latestVersion;
  final String storeUrl;
  final bool forceUpdate;
  final String message;
  final String policyVersion;

  /// Numeric dotted-version comparison: `1.2.9 < 1.2.10`, `2.0.0 < 2.0.1`.
  /// Build metadata (`1.0.3+4`) is ignored; missing parts count as 0.
  /// Malformed input never throws and is treated as zero.
  static int compareVersions(String a, String b) {
    final pa = _segments(a);
    final pb = _segments(b);
    final length = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < length; i++) {
      final av = i < pa.length ? pa[i] : 0;
      final bv = i < pb.length ? pb[i] : 0;
      final d = av.compareTo(bv);
      if (d != 0) return d;
    }
    return 0;
  }

  static bool isValidVersion(String value) {
    return _versionPattern.hasMatch(value.trim());
  }

  /// Strict HTTPS store URL whose host is an official store.
  static bool isTrustedStoreUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    return _trustedStoreHosts.contains(uri.host.toLowerCase());
  }

  /// Returns null when a supplied version is malformed. Invalid payloads are
  /// rejected instead of being reinterpreted as `0.0.0`.
  static UpdatePolicy? tryParse(Map<String, dynamic> data) {
    final minimumRaw = _firstNonEmpty([
      data['minimum_supported_version'],
      data['min_required_version'],
    ]);
    final minimum = minimumRaw == null || minimumRaw == '0.0.0'
        ? '0.0.0'
        : minimumRaw;
    if (minimum != '0.0.0' && !isValidVersion(minimum)) return null;

    var latest = _firstNonEmpty([data['latest_version']]) ?? '';
    if (latest == '0.0.0') latest = '';
    if (latest.isNotEmpty && !isValidVersion(latest)) return null;

    final storeCandidate = _firstNonEmpty([
      data['store_url'],
      data['play_store_url'],
    ]);
    final storeUrl = storeCandidate != null && isTrustedStoreUrl(storeCandidate)
        ? storeCandidate
        : fallbackStoreUrl;

    final message = _truncate(
      _firstNonEmpty([data['update_message'], data['release_notes']]) ?? '',
      600,
    );
    final policyVersion = _truncate(
      _firstNonEmpty([data['policy_version']]) ?? '',
      64,
    );

    return UpdatePolicy(
      minimumSupportedVersion: minimum,
      latestVersion: latest,
      storeUrl: storeUrl,
      forceUpdate: _asBool(data['force_update']),
      message: message,
      policyVersion: policyVersion,
    );
  }

  /// `force_update` can elevate the latest release to the mandatory floor,
  /// but it can never weaken the minimum-supported-version rule.
  String get effectiveMinimumVersion {
    if (!forceUpdate || latestVersion.isEmpty) return minimumSupportedVersion;
    return compareVersions(latestVersion, minimumSupportedVersion) > 0
        ? latestVersion
        : minimumSupportedVersion;
  }

  bool requiresUpdate(String installedVersion) {
    return compareVersions(installedVersion, effectiveMinimumVersion) < 0;
  }

  bool offersOptionalUpdate(String installedVersion) {
    if (requiresUpdate(installedVersion)) return false;
    if (latestVersion.isEmpty) return false;
    return compareVersions(installedVersion, latestVersion) < 0;
  }

  Map<String, dynamic> toJson() => {
    'minimum_supported_version': minimumSupportedVersion,
    'latest_version': latestVersion,
    'store_url': storeUrl,
    'force_update': forceUpdate,
    'update_message': message,
    'policy_version': policyVersion,
  };

  static List<int> _segments(String version) {
    final cleaned = version.split('+').first.trim();
    if (cleaned.isEmpty) return const [0];
    return cleaned
        .split('.')
        .map((part) {
          return int.tryParse(part.trim()) ?? 0;
        })
        .toList(growable: false);
  }

  static String? _firstNonEmpty(List<Object?> values) {
    for (final value in values) {
      final text = (value ?? '').toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    final text = (value ?? '').toString().trim().toLowerCase();
    return text == 'true' || text == '1' || text == 'yes';
  }

  static String _truncate(String value, int maxLength) {
    return value.length <= maxLength ? value : value.substring(0, maxLength);
  }
}
