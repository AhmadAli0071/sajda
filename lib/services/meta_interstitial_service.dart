import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/ads_config.dart';

/// Thin wrapper over the native Meta Audience Network interstitial
/// (MethodChannel `sajda/meta_ads`, implemented in MainActivity.kt).
///
/// Direct (non-mediation) Meta interstitial. Because Audience Network is
/// bidding-only, fill is not guaranteed — callers must handle "not loaded".
class MetaInterstitialService {
  MetaInterstitialService._();
  static final MetaInterstitialService instance = MetaInterstitialService._();

  static const MethodChannel _channel = MethodChannel('sajda/meta_ads');
  static const _kBlockedUntil = 'sajda_meta_ads_blocked_until';

  bool _loaded = false;
  bool _loading = false;
  bool _bound = false;
  DateTime _lastLoadAttempt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Meta error 1002 backoff deadline. Persisted across restarts — a fresh
  /// process must NOT re-issue the request that just got rate-limited.
  DateTime _blockedUntil = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? _hydrated;

  void _bind() {
    if (_bound) return;
    _bound = true;
    _hydrated = _hydrateBlock();
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onInterstitialLoaded':
          _loaded = true;
          _loading = false;
          break;
        case 'onInterstitialError':
          _loaded = false;
          _loading = false;
          _handleError(call.arguments);
          break;
      }
      return null;
    });
  }

  Future<void> _hydrateBlock() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final until = prefs.getInt(_kBlockedUntil) ?? 0;
      if (until > 0) {
        _blockedUntil = DateTime.fromMillisecondsSinceEpoch(until);
      }
    } catch (_) {}
  }

  void _handleError(dynamic arguments) {
    final map = arguments is Map ? arguments : const {};
    final code = map['code'] is num ? (map['code'] as num).toInt() : null;
    final msg = map['message']?.toString().toLowerCase() ?? '';
    // Error 1002: Meta's documented cool-down for this exact error is
    // 30 minutes per (device, placement, format) combo.
    if (code == 1002 || msg.contains('frequently')) {
      _blockedUntil = DateTime.now().add(AdsConfig.rateLimitBackoff);
      debugPrint(
        '[MetaAds] Rate limited (1002) — no more load attempts for '
        '${AdsConfig.rateLimitBackoff.inMinutes} min',
      );
      SharedPreferences.getInstance().then((p) {
        p.setInt(_kBlockedUntil, _blockedUntil.millisecondsSinceEpoch);
      }).catchError((_) {});
    }
  }

  bool get isLoaded => _loaded;

  /// Load an interstitial for [placementId]. No-op if already loading/loaded,
  /// rate-limit-blocked, or attempted within [loadCooldown].
  Future<void> load(String placementId) async {
    _bind();
    // Wait for the persisted block deadline before deciding — otherwise a
    // fresh process could re-issue a request that is still rate-limited.
    await _hydrated;
    if (_loading || _loaded || placementId.isEmpty) return;
    final now = DateTime.now();
    if (now.isBefore(_blockedUntil)) {
      final mins = _blockedUntil.difference(now).inMinutes + 1;
      debugPrint('[MetaAds] Skip load — Meta rate limit, retry in ~${mins}m');
      return;
    }
    if (now.difference(_lastLoadAttempt) < AdsConfig.loadCooldown) return;
    _lastLoadAttempt = now;
    _loading = true;
    debugPrint('[MetaAds] Loading placement: $placementId');
    try {
      final ok = await _channel.invokeMethod(
        'loadInterstitial',
        {'placementId': placementId},
      );
      // Native returns false on immediate failure (empty placement or
      // exception) without firing a callback — reset here so a single
      // failure doesn't permanently block all future loads.
      if (ok == false) _loading = false;
    } catch (_) {
      _loading = false;
    }
  }

  /// Show the loaded interstitial. Returns true if it was shown.
  Future<bool> show() async {
    if (!_loaded) return false;
    try {
      final ok = await _channel.invokeMethod('showInterstitial');
      if (ok == true) {
        _loaded = false;
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}