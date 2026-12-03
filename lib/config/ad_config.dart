/// Centralized advertising configuration for the Sajda app.
///
/// Architecture: Google AdMob Mediation with Meta Audience Network as a
/// bidding demand source. All ad requests go through the Google Mobile Ads
/// SDK (`google_mobile_ads`); Meta participates via the
/// `gma_mediation_meta` adapter. There is NO direct Meta SDK usage.
///
/// ── IMPORTANT (read before shipping) ─────────────────────────────────────
/// Development uses Google's OFFICIAL TEST ad unit IDs (the
/// `ca-app-pub-3940256099942544/...` block). These always fill and are safe
/// to click. Production IDs are placeholders and MUST be replaced with the
/// real IDs from the AdMob dashboard. Never ship with [useTestAds] == true.
class AdConfig {
  AdConfig._();

  /// Master switch. Flip to `false` to disable every ad call (kill switch).
  static const bool adsEnabled = true;

  /// When true, Google's official TEST ad unit IDs are used and real ads are
  /// never requested (safe to click).
  ///
  /// >>> TEST MODE IS ON NOW. Flip to `false` to switch to REAL ads. <<<
  static const bool useTestAds = true;

  /// AdMob App ID (already declared in AndroidManifest.xml as
  /// `com.google.android.gms.ads.APPLICATION_ID`). Kept here for reference
  /// and for any code that needs it (e.g. app-ads.txt verification notes).
  static const String admobAppId = 'ca-app-pub-7718382358896898~9783562574';

  /// Meta (Facebook) App ID. Required by the Meta Audience Network adapter.
  /// Declared in AndroidManifest.xml as `com.facebook.sdk.ApplicationId`.
  static const String metaAppId = '1051048507964609';

  // ── Meta Audience Network placement IDs (REFERENCE ONLY) ────────────────
  // These are NOT used in code. With AdMob mediation, Meta placement IDs are
  // mapped inside the AdMob dashboard (Mediation group → Add ad source →
  // Meta Audience Network). Recorded here only for your reference.
  static const String metaBannerPlacementRef =
      '1051048507964609_1051048664631260';
  static const String metaInterstitialPlacementRef =
      '1051048507964609_1092938973775562';

  // ── Google's official TEST ad unit IDs (Android) ────────────────────────
  // Source: https://developers.google.com/admob/android/test-ads
  static const _testAppOpen = 'ca-app-pub-3940256099942544/9257395921';
  static const _testBanner = 'ca-app-pub-3940256099942544/9214589741';
  static const _testInterstitial = 'ca-app-pub-3940256099942544/1033173712';
  static const _testRewarded = 'ca-app-pub-3940256099942544/5224354917';

  // ── PRODUCTION ad unit IDs (real AdMob dashboard IDs) ───────────────────
  // Banner + Interstitial are live. Rewarded / App Open are not yet created
  // in AdMob, so they fall back to test IDs (see getters below).
  static const _prodAppOpen = 'REPLACE_WITH_PROD_APP_OPEN_UNIT_ID';
  static const _prodBanner = 'ca-app-pub-7718382358896898/2019834579';
  static const _prodInterstitial = 'ca-app-pub-7718382358896898/3077092923';
  static const _prodRewarded = 'REPLACE_WITH_PROD_REWARDED_UNIT_ID';

  /// Returns the production id when it is a real value, otherwise falls back
  /// to the test id so a missing prod unit never fires a broken request.
  static String _resolve(String test, String prod) =>
      (useTestAds || prod.startsWith('REPLACE_')) ? test : prod;

  static String get appOpenUnitId => _resolve(_testAppOpen, _prodAppOpen);
  static String get bannerUnitId => _resolve(_testBanner, _prodBanner);
  static String get interstitialUnitId =>
      _resolve(_testInterstitial, _prodInterstitial);
  static String get rewardedUnitId => _resolve(_testRewarded, _prodRewarded);

  // ── Frequency / safety controls ─────────────────────────────────────────

  /// Minimum gap between two interstitials.
  static const Duration interstitialCooldown = Duration(seconds: 45);

  /// Minimum gap between two load attempts for the same format.
  static const Duration loadCooldown = Duration(seconds: 30);

  /// Backoff after a load failure / no-fill before retrying.
  static const Duration retryBackoff = Duration(seconds: 60);

  /// Ads are never shown while these "sacred" contexts are active. The
  /// caller (AdService.suppressChecker) decides; this documents intent.
  static const String suppressionNote =
      'Never interrupt prayer, Quran/radio playback, or onboarding/location setup.';
}