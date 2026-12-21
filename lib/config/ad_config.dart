/// Centralized advertising configuration for the Sajda app.
///
/// Architecture: [useMetaAds] selects the backend —
///  * `true` (CURRENT): Meta Audience Network DIRECT via the
///    `facebook_audience_network` SDK. Google Mobile Ads is not initialized.
///  * `false`: Google AdMob mediation with Meta Audience Network as a
///    bidding demand source through the `gma_mediation_meta` adapter.
///    All ad requests go through the Google Mobile Ads SDK.
///
/// ── IMPORTANT (read before shipping) ─────────────────────────────────────
/// [useTestAds] == false uses the production ad unit IDs below. Google's
/// official TEST IDs (`ca-app-pub-3940256099942544/...`) are only used when
/// a prod slot is still a `REPLACE_` placeholder — those requests stay safe
/// test fills instead of firing a broken live request.
class AdConfig {
  AdConfig._();

  /// Master switch. Flip to `false` to disable every ad call (kill switch).
  static const bool adsEnabled = true;

  /// Ad backend switch.
  /// `true`  = Meta Audience Network direct SDK (facebook_audience_network).
  /// `false` = AdMob (Google Mobile Ads + Meta mediation adapter).
  /// Flip to roll back — all AdMob code paths stay intact.
  static const bool useMetaAds = true;

  /// When true, Google's official TEST ad unit IDs are used and real ads are
  /// never requested (safe to click). Also passes a testingId to Meta so its
  /// direct SDK serves test fills.
  ///
  /// >>> LIVE MODE ON (flipped Dec 2026): Banner + Interstitial serve real
  /// ads. App Open + Rewarded have no prod unit IDs yet, so they fall back
  /// to test IDs via [_resolve]. Flip to `true` to force ALL test ads. <<<
  static const bool useTestAds = false;

  /// AdMob App ID (already declared in AndroidManifest.xml as
  /// `com.google.android.gms.ads.APPLICATION_ID`). Kept here for reference
  /// and for any code that needs it (e.g. app-ads.txt verification notes).
  static const String admobAppId = 'ca-app-pub-7718382358896898~9783562574';

  /// Meta (Facebook) App ID. Required by the Meta Audience Network adapter.
  /// Declared in AndroidManifest.xml as `com.facebook.sdk.ApplicationId`.
  static const String metaAppId = '1051048507964609';

  // ── Meta Audience Network placement IDs ──────────────────────────────────
  // Used DIRECTLY by the app when [useMetaAds] is true (direct SDK).
  // When [useMetaAds] is false they are NOT used in code — with AdMob
  // mediation, Meta placement IDs are mapped inside the AdMob dashboard
  // (Mediation group → Add ad source → Meta Audience Network).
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

  /// Pushes within this window after process start are not eligible for an
  /// interstitial. Cold-start notification taps and deep links navigate
  /// within the first seconds of launch — Google wants the App Open format
  /// there, not an interstitial shown at app launch.
  static const Duration interstitialColdStartGrace = Duration(seconds: 5);

  /// [RouteSettings.name] of the MainShell session entry (location setup →
  /// app). `AdNavObserver` skips it so a first-time user never hits an ad
  /// immediately after finishing onboarding.
  static const String mainShellRouteName = 'main_shell';

  /// Minimum gap between two load attempts for the same format.
  static const Duration loadCooldown = Duration(seconds: 30);

  /// Base backoff after a load failure / no-fill before retrying. Doubles
  /// on every consecutive failure up to [retryBackoffMax] so an unfillable
  /// unit cannot burn a request a minute for the whole session.
  static const Duration retryBackoff = Duration(seconds: 60);

  /// Upper bound for the exponential no-fill backoff above.
  static const Duration retryBackoffMax = Duration(minutes: 10);

  /// How long a caller may wait for a banner before the UI stops showing a
  /// spinner. The ad itself is NOT discarded on timeout — a late fill is
  /// still rendered (see `AdService.acquireBanner`).
  static const Duration bannerLoadTimeout = Duration(seconds: 12);

  /// Grace period a loaded banner stays alive after the widget that rendered
  /// it goes away. Covers a ListView recycling past the tile or a tab flip
  /// without paying for a new request, while still guaranteeing an idle
  /// banner is destroyed instead of sitting in the background refreshing.
  static const Duration bannerReleaseDelay = Duration(seconds: 30);

  /// Ads are never shown while these "sacred" contexts are active. The
  /// caller (AdService.suppressChecker) decides; this documents intent.
  static const String suppressionNote =
      'Never interrupt prayer, Quran/radio playback, or onboarding/location setup.';
}