/// Ad configuration — Meta Audience Network (interstitial, direct SDK).
class AdsConfig {
  AdsConfig._();

  /// TEMP KILL SWITCH — false = zero ad calls (no load requests hit Meta,
  /// so the 30-min rate-limit window stays intact while testing other work).
  /// Flip back to `true` after the window to test ads.
  static final bool adsEnabled = false;

  static const String metaAppId = '1051048507964609';
  static const String metaInterstitialPlacementId =
      '1051048507964609_1092938973775562';

  static const Duration interstitialCooldown = Duration(seconds: 30);

  /// Minimum gap between two normal load attempts (avoids hammering the
  /// SDK on every tab switch).
  static const Duration loadCooldown = Duration(seconds: 60);

  /// Meta error 1002 "Ad Load Too Frequently" — per official docs the
  /// (device, placement, format) combo must wait **30 minutes** before the
  /// next request. Persisted so app restarts don't re-trigger the limit.
  static const Duration rateLimitBackoff = Duration(minutes: 30);
}