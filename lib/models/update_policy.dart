/// Remote version policy for the mandatory-update gate.
///
/// The backend is the source of truth. This model validates the payload
/// defensively so a malformed response can never crash startup or force an
/// unexpected update.
///
/// Two comparison authorities exist:
///  * **versionCode (int)** — authoritative whenever the policy defines one.
///    Google Play keys every update decision off the integer versionCode, so
///    mandatory checks prefer it. (`minimumSupportedVersionCode`.)
///  * **versionName (String)** — legacy fallback for older backends that only
///    emit `minimum_supported_version`. Used only when no versionCode floor
///    is present in the policy; never used to contradict a versionCode floor.
///
/// Legacy fields (`min_required_version`, `play_store_url`, `release_notes`)
/// remain supported for older backend deployments.
class UpdatePolicy {
  const UpdatePolicy({
    required this.minimumSupportedVersion,
    required this.latestVersion,
    required this.storeUrl,
    required this.forceUpdate,
    required this.message,
    required this.policyVersion,
    this.minimumSupportedVersionCode,
    this.latestVersionCode,
  });

  static const String fallbackStoreUrl =
      'https://play.google.com/store/apps/details?id=com.sajda.dataplus';

  /// Google Play rejects versionCodes above this value.
  static const int maxVersionCode = 2100000000;

  static final RegExp _versionPattern = RegExp(
    r'^\d{1,9}(?:\.\d{1,9}){0,3}(?:\+[0-9A-Za-z.-]+)?$',
  );

  static final RegExp _versionCodePattern = RegExp(r'^\d{1,10}$');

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

  /// Authoritative mandatory floor as an integer versionCode, or null when
  /// the policy does not define one (legacy name-only policy).
  final int? minimumSupportedVersionCode;

  /// Newest release known to the backend as an integer versionCode, or null.
  final int? latestVersionCode;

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

  /// Parses an integer versionCode from a JSON number or numeric string.
  /// Returns null for missing, malformed or out-of-range values. Never
  /// compares versionCodes as strings.
  static int? tryParseVersionCode(Object? value) {
    if (value == null) return null;
    int? parsed;
    if (value is int) {
      parsed = value;
    } else if (value is num) {
      // Reject 10.5-style values; versionCodes are integers only.
      if (value != value.roundToDouble()) return null;
      parsed = value.toInt();
    } else {
      final candidate = value.toString().trim();
      if (!_versionCodePattern.hasMatch(candidate)) return null;
      parsed = int.tryParse(candidate);
    }
    if (parsed == null || parsed < 0 || parsed > maxVersionCode) return null;
    return parsed;
  }

  /// Strict HTTPS store URL whose host is an official store.
  static bool isTrustedStoreUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    return _trustedStoreHosts.contains(uri.host.toLowerCase());
  }

  /// Returns null when a supplied version is malformed. Invalid payloads are
  /// rejected instead of being reinterpreted as `0.0.0` — a broken response
  /// can therefore never be mistaken for proof of a mandatory update.
  static UpdatePolicy? tryParse(Map<String, dynamic> data) {
    final minimumRaw = _firstNonEmpty([
      data['minimum_supported_version'],
      data['min_required_version'],
    ]);
    final minimum = minimumRaw == null || minimumRaw == '0.0.0'
        ? '0.0.0'
        : minimumRaw;
    if (minimum != '0.0.0' && !isValidVersion(minimum)) return null;

    var latest = _firstNonEmpty([
      data['latestVersionName'],
      data['latest_version_name'],
      data['latest_version'],
    ]) ?? '';
    if (latest == '0.0.0') latest = '';
    if (latest.isNotEmpty && !isValidVersion(latest)) return null;

    // versionCode fields: a *present but malformed* value rejects the whole
    // policy (retry, never a false gate); an absent value means "no code
    // floor" and falls back to the legacy name comparison.
    final minCodeRaw = _present(data['minimumSupportedVersionCode']) ??
        _present(data['minimum_supported_version_code']);
    int? minimumCode;
    if (minCodeRaw != null) {
      minimumCode = tryParseVersionCode(minCodeRaw);
      if (minimumCode == null) return null;
    }

    final latestCodeRaw = _present(data['latestVersionCode']) ??
        _present(data['latest_version_code']);
    int? latestCode;
    if (latestCodeRaw != null) {
      latestCode = tryParseVersionCode(latestCodeRaw);
      if (latestCode == null) return null;
    }

    final storeCandidate = _firstNonEmpty([
      data['store_url'],
      data['play_store_url'],
      data['playStoreUrl'],
    ]);
    final storeUrl = storeCandidate != null && isTrustedStoreUrl(storeCandidate)
        ? storeCandidate
        : fallbackStoreUrl;

    final message = _truncate(
      _firstNonEmpty([data['update_message'], data['updateMessage'], data['release_notes']]) ?? '',
      600,
    );
    final policyVersion = _truncate(
      _firstNonEmpty([
        data['policy_version'],
        data['policyVersion']?.toString(),
      ]) ?? '',
      64,
    );

    return UpdatePolicy(
      minimumSupportedVersion: minimum,
      latestVersion: latest,
      storeUrl: storeUrl,
      forceUpdate: _asBool(data['force_update']) || _asBool(data['forceUpdate']),
      message: message,
      policyVersion: policyVersion,
      minimumSupportedVersionCode: minimumCode,
      latestVersionCode: latestCode,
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

  /// VersionCode equivalent of [effectiveMinimumVersion]. `force_update`
  /// elevates `latestVersionCode` to the floor; the configured minimum is
  /// never weakened.
  int? get effectiveMinimumVersionCode {
    final min = minimumSupportedVersionCode;
    if (!forceUpdate) return min;
    final latest = latestVersionCode;
    if (latest == null) return min;
    if (min == null) return latest;
    return latest > min ? latest : min;
  }

  /// Whether a mandatory update is required for this install.
  ///
  /// versionCode is the authority whenever the policy defines a code floor
  /// AND the caller could read the installed code. When the policy defines a
  /// code floor but no installed code was supplied, this returns false — the
  /// caller is responsible for treating that as *unverifiable* (retry state),
  /// never as a silent unlock. Name comparison is used only for legacy
  /// policies without any code floor.
  bool requiresUpdate(String installedVersion, {int? installedVersionCode}) {
    final minCode = effectiveMinimumVersionCode;
    if (minCode != null) {
      if (installedVersionCode == null) return false;
      return installedVersionCode < minCode;
    }
    return compareVersions(installedVersion, effectiveMinimumVersion) < 0;
  }

  /// Optional (soft) update offer. Never true while a mandatory update is
  /// pending. Uses the same authority rules as [requiresUpdate].
  bool offersOptionalUpdate(
    String installedVersion, {
    int? installedVersionCode,
  }) {
    if (requiresUpdate(installedVersion, installedVersionCode: installedVersionCode)) {
      return false;
    }
    final latestCode = latestVersionCode;
    if (latestCode != null) {
      if (installedVersionCode == null) return false;
      return installedVersionCode < latestCode;
    }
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
    if (minimumSupportedVersionCode != null)
      'minimum_supported_version_code': minimumSupportedVersionCode,
    if (latestVersionCode != null) 'latest_version_code': latestVersionCode,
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

  /// Distinguishes "field absent" (null → no constraint) from "field present"
  /// (any other value → must parse or the policy is rejected).
  static Object? _present(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : value;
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
