import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/ad_config.dart';

/// Single source of truth for all advertising in the app.
///
/// Design goals:
///  * AdMob is the only entry point; Meta Audience Network participates as a
///    bidding demand source through the `gma_mediation_meta` adapter.
///  * Never interrupt prayer, Quran/radio playback, or setup flows — callers
///    register a [suppressChecker] that returns true to block an ad.
///  * Robust lifecycle: preload, retry with backoff, dispose, no leaks.
///  * Development uses Google's official TEST ad unit IDs (see [AdConfig]).
class AdService with WidgetsBindingObserver {
  AdService._();
  static final AdService instance = AdService._();

  bool _initialized = false;
  bool _consentReady = false;

  /// Caller-provided gate. Return true to SUPPRESS ads (e.g. audio playing).
  bool Function()? suppressChecker;
  bool get _suppressed => suppressChecker?.call() ?? false;

  // ── Interstitial state ──
  InterstitialAd? _interstitial;
  bool _interstitialLoading = false;
  DateTime _lastInterstitial = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastInterstitialLoad = DateTime.fromMillisecondsSinceEpoch(0);

  // ── Rewarded state ──
  RewardedAd? _rewarded;
  bool _rewardedLoading = false;
  DateTime _lastRewardedLoad = DateTime.fromMillisecondsSinceEpoch(0);

  // ── App Open state ──
  AppOpenAd? _appOpen;
  bool _appOpenLoading = false;
  DateTime _lastAppOpen = DateTime.fromMillisecondsSinceEpoch(0);

  bool get isInitialized => _initialized;
  bool get isInterstitialReady => _interstitial != null;
  bool get isRewardedReady => _rewarded != null;

  /// True while running under `flutter test`. The AdMob platform channel is
  /// a no-op there, so any load timeout would linger past the test and fail
  /// the framework's pending-timer assertion.
  static final bool _runningUnderTest =
      Platform.environment.containsKey('FLUTTER_TEST');

  /// Completes once MobileAds.initialize() has actually finished. Awaiting
  /// [init] guarantees the SDK is ready before any ad is requested.
  Future<void>? _initFuture;

  /// Initialize the Google Mobile Ads SDK, gather UMP consent (best-effort),
  /// then preload the formats used across the app. Non-blocking and safe to
  /// call before runApp — failures never crash the app. Idempotent: repeated
  /// calls return the same in-flight/completed future.
  Future<void> init() {
    if (!AdConfig.adsEnabled || _runningUnderTest) return Future.value();
    if (_initFuture != null) return _initFuture!;
    _initFuture = _doInit();
    return _initFuture!;
  }

  Future<void> _doInit() async {
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    try {
      await MobileAds.instance.initialize();
      if (kDebugMode) {
        debugPrint('[Ads] MobileAds initialized (test ads: ${AdConfig.useTestAds})');
      }
    } catch (e) {
      debugPrint('[Ads] MobileAds init failed: $e');
      return;
    }

    unawaited(_gatherConsent());
    // Preload after consent is resolved (or after a short grace period).
    unawaited(_preloadAll());
  }

  Future<void> _gatherConsent() async {
    try {
      final consent = ConsentInformation.instance;
      final params = ConsentRequestParameters();
      final completer = Completer<void>();
      consent.requestConsentInfoUpdate(
        params,
        () async {
          if (await consent.isConsentFormAvailable()) {
            await ConsentForm.loadAndShowConsentFormIfRequired((formError) {
              if (formError != null) {
                debugPrint('[Ads] Consent form error: ${formError.message}');
              }
            });
          }
          _consentReady = true;
          if (!completer.isCompleted) completer.complete();
        },
        (FormError error) {
          debugPrint('[Ads] Consent update failed: ${error.message}');
          _consentReady = true;
          if (!completer.isCompleted) completer.complete();
        },
      );
      await completer.future.timeout(const Duration(seconds: 8), onTimeout: () {
        _consentReady = true;
      });
    } catch (e) {
      debugPrint('[Ads] Consent flow failed: $e');
      _consentReady = true;
    }
  }

  Future<void> _preloadAll() async {
    // Wait briefly for consent so we don't request before it resolves.
    final deadline = DateTime.now().add(const Duration(seconds: 6));
    while (!_consentReady && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    preloadInterstitial();
    preloadRewarded();
  }

  // ── Interstitial ────────────────────────────────────────────────────────

  /// Preload an interstitial if cooldown allows. Safe to call repeatedly.
  Future<void> preloadInterstitial() async {
    if (!AdConfig.adsEnabled || !_initialized) return;
    if (_interstitialLoading || _interstitial != null) return;
    final now = DateTime.now();
    if (now.difference(_lastInterstitialLoad) < AdConfig.loadCooldown) return;
    _lastInterstitialLoad = now;
    _interstitialLoading = true;
    try {
      await InterstitialAd.load(
        adUnitId: AdConfig.interstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            _interstitial = ad;
            _interstitialLoading = false;
            if (kDebugMode) debugPrint('[Ads] Interstitial loaded');
          },
          onAdFailedToLoad: (LoadAdError error) {
            _interstitialLoading = false;
            if (kDebugMode) {
              debugPrint('[Ads] Interstitial failed: ${error.code} ${error.message}');
            }
            _scheduleInterstitialRetry();
          },
        ),
      );
    } catch (e) {
      _interstitialLoading = false;
      debugPrint('[Ads] Interstitial load threw: $e');
      _scheduleInterstitialRetry();
    }
  }

  void _scheduleInterstitialRetry() {
    unawaited(Future<void>.delayed(AdConfig.retryBackoff, preloadInterstitial));
  }

  /// Show an interstitial if one is ready, not suppressed, and cooldown has
  /// elapsed. Returns true when an ad was actually shown.
  Future<bool> showInterstitialIfDue() async {
    if (!AdConfig.adsEnabled) return false;
    if (_suppressed) return false;
    final now = DateTime.now();
    if (now.difference(_lastInterstitial) < AdConfig.interstitialCooldown) {
      return false;
    }
    if (_interstitial == null) {
      unawaited(preloadInterstitial());
      return false;
    }
    _lastInterstitial = now;
    final ad = _interstitial!;
    _interstitial = null;
    var shown = false;
    try {
      await ad.show();
      shown = true;
    } catch (e) {
      debugPrint('[Ads] Interstitial show failed: $e');
    } finally {
      ad.dispose();
      unawaited(preloadInterstitial());
    }
    return shown;
  }

  // ── Rewarded ────────────────────────────────────────────────────────────

  Future<void> preloadRewarded() async {
    if (!AdConfig.adsEnabled || !_initialized) return;
    if (_rewardedLoading || _rewarded != null) return;
    final now = DateTime.now();
    if (now.difference(_lastRewardedLoad) < AdConfig.loadCooldown) return;
    _lastRewardedLoad = now;
    _rewardedLoading = true;
    try {
      await RewardedAd.load(
        adUnitId: AdConfig.rewardedUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _rewarded = ad;
            _rewardedLoading = false;
            if (kDebugMode) debugPrint('[Ads] Rewarded loaded');
          },
          onAdFailedToLoad: (LoadAdError error) {
            _rewardedLoading = false;
            if (kDebugMode) {
              debugPrint('[Ads] Rewarded failed: ${error.code} ${error.message}');
            }
            unawaited(
              Future<void>.delayed(AdConfig.retryBackoff, preloadRewarded),
            );
          },
        ),
      );
    } catch (e) {
      _rewardedLoading = false;
      debugPrint('[Ads] Rewarded load threw: $e');
    }
  }

  /// Show a rewarded ad. [onReward] fires only after the user earns it.
  /// Returns true when an ad was shown.
  Future<bool> showRewarded({
    required void Function(RewardItem reward) onReward,
  }) async {
    if (!AdConfig.adsEnabled || _suppressed) return false;
    if (_rewarded == null) {
      unawaited(preloadRewarded());
      return false;
    }
    final ad = _rewarded!;
    _rewarded = null;
    var shown = false;
    try {
      await ad.show(
        onUserEarnedReward: (AdWithoutView _, RewardItem reward) => onReward(reward),
      );
      shown = true;
    } catch (e) {
      debugPrint('[Ads] Rewarded show failed: $e');
    } finally {
      ad.dispose();
      unawaited(preloadRewarded());
    }
    return shown;
  }

  // ── App Open ────────────────────────────────────────────────────────────

  Future<void> preloadAppOpen() async {
    if (!AdConfig.adsEnabled || !_initialized) return;
    if (_appOpenLoading || _appOpen != null) return;
    _appOpenLoading = true;
    try {
      await AppOpenAd.load(
        adUnitId: AdConfig.appOpenUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (AppOpenAd ad) {
            _appOpen = ad;
            _appOpenLoading = false;
          },
          onAdFailedToLoad: (LoadAdError error) {
            _appOpenLoading = false;
            if (kDebugMode) {
              debugPrint('[Ads] AppOpen failed: ${error.code} ${error.message}');
            }
          },
        ),
      );
    } catch (e) {
      _appOpenLoading = false;
      debugPrint('[Ads] AppOpen load threw: $e');
    }
  }

  /// Show an app-open ad on cold start if available and not suppressed.
  Future<bool> showAppOpenIfAvailable() async {
    if (!AdConfig.adsEnabled || _suppressed) return false;
    final now = DateTime.now();
    if (now.difference(_lastAppOpen) < AdConfig.interstitialCooldown) {
      return false;
    }
    if (_appOpen == null) {
      unawaited(preloadAppOpen());
      return false;
    }
    _lastAppOpen = now;
    final ad = _appOpen!;
    _appOpen = null;
    var shown = false;
    try {
      await ad.show();
      shown = true;
    } catch (e) {
      debugPrint('[Ads] AppOpen show failed: $e');
    } finally {
      ad.dispose();
      unawaited(preloadAppOpen());
    }
    return shown;
  }

  // ── Banner ──────────────────────────────────────────────────────────────

  /// Create and load a banner ad. The caller MUST render it inside an
  /// `AdWidget(ad: banner)` and dispose it when the screen is removed.
  Future<BannerAd?> loadBanner() async {
    if (!AdConfig.adsEnabled) return null;
    // Ensure the SDK is initialized even if a screen mounts before init()
    // finished — otherwise the banner would silently never load.
    if (!_initialized) await init();
    if (!_initialized) return null;
    final completer = Completer<BannerAd?>();
    late final BannerAd banner;
    banner = BannerAd(
      adUnitId: AdConfig.bannerUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          if (!completer.isCompleted) completer.complete(banner);
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          ad.dispose();
          if (kDebugMode) {
            debugPrint('[Ads] Banner failed: ${error.code} ${error.message}');
          }
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    unawaited(banner.load().catchError((Object e) {
      debugPrint('[Ads] Banner load threw: $e');
      if (!completer.isCompleted) completer.complete(null);
    }));
    return completer.future.timeout(const Duration(seconds: 12), onTimeout: () {
      banner.dispose();
      return null;
    });
  }

  // ── Lifecycle ───────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh stock after returning to the app.
      unawaited(preloadInterstitial());
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _interstitial?.dispose();
    _rewarded?.dispose();
    _appOpen?.dispose();
    _interstitial = null;
    _rewarded = null;
    _appOpen = null;
    _initialized = false;
  }
}