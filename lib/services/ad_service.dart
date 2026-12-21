import 'dart:async';
import 'dart:io' show Platform;

import 'package:facebook_audience_network/facebook_audience_network.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/ad_config.dart';
import 'ad_metrics.dart';

/// Single source of truth for all advertising in the app.
///
/// Design goals:
///  * [AdConfig.useMetaAds] picks the backend: Meta Audience Network
///    DIRECT via `facebook_audience_network` (current), or AdMob mediation
///    with Meta as a bidding demand source through `gma_mediation_meta`.
///    Every public method branches internally so call sites never care.
///  * Never interrupt prayer, Quran/radio playback, or setup flows — callers
///    register a [suppressChecker] that returns true to block an ad.
///  * Robust lifecycle: preload, retry with backoff, dispose, no leaks.
///  * Every request / load / show / impression / disposal is recorded in
///    [metrics] so a low fill rate can be diagnosed instead of guessed at.
///  * Development uses Google's official TEST ad unit IDs (see [AdConfig]).
class AdService with WidgetsBindingObserver {
  AdService._();
  static final AdService instance = AdService._();

  /// Event counters + greppable log lines. See [AdMetrics.summary].
  final AdMetrics metrics = AdMetrics.instance;

  bool _initialized = false;
  bool _consentReady = false;

  /// When this instance was created (≈ process start — `main()` touches
  /// `AdService.instance` before `runApp`). Anchors the cold-start grace
  /// window in `AdNavObserver`.
  final DateTime sessionStart = DateTime.now();

  /// Caller-provided gate. Return true to SUPPRESS ads (e.g. audio playing).
  bool Function()? suppressChecker;
  bool get _suppressed => suppressChecker?.call() ?? false;

  // ── Interstitial state ──
  InterstitialAd? _interstitial;
  bool _interstitialLoading = false;
  DateTime _lastInterstitial = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastInterstitialLoad = DateTime.fromMillisecondsSinceEpoch(0);

  /// Consecutive no-fill / load failures. Drives the exponential retry
  /// backoff so an unfillable unit cannot spam requests all session.
  int _interstitialFailures = 0;

  // ── Meta direct-SDK interstitial state (AdConfig.useMetaAds) ──
  /// True between the Meta LOADED callback and an accepted show.
  bool _metaInterstitialLoaded = false;
  /// True between an accepted show and the DISMISSED callback — blocks a
  /// double-show and a preload racing the fullscreen ad.
  bool _metaInterstitialShowing = false;

  // ── Rewarded state ──
  RewardedAd? _rewarded;
  bool _rewardedLoading = false;
  DateTime _lastRewardedLoad = DateTime.fromMillisecondsSinceEpoch(0);

  // ── App Open state ──
  AppOpenAd? _appOpen;
  bool _appOpenLoading = false;
  DateTime _lastAppOpen = DateTime.fromMillisecondsSinceEpoch(0);

  // ── Banner slots ──
  /// One live banner per placement id ('radio', 'settings', 'tasbeeh', ...).
  /// A screen re-mounting — a ListView recycling past the tile, a filter
  /// change, a tab flip — re-attaches the ad it already paid for instead of
  /// firing a second request.
  final Map<String, _BannerSlot> _bannerSlots = <String, _BannerSlot>{};

  bool get isInitialized => _initialized;
  bool get isInterstitialReady => AdConfig.useMetaAds
      ? _metaInterstitialLoaded
      : _interstitial != null;
  bool get isRewardedReady => _rewarded != null;

  /// True while running under `flutter test`. The AdMob platform channel is
  /// a no-op there, so any load timeout would linger past the test and fail
  /// the framework's pending-timer assertion.
  static final bool _runningUnderTest =
      Platform.environment.containsKey('FLUTTER_TEST');

  /// Completes once MobileAds.initialize() has actually finished. Awaiting
  /// [init] guarantees the SDK is ready before any ad is requested.
  Future<void>? _initFuture;

  /// Initialize the selected ad SDK, gather UMP consent (AdMob only,
  /// best-effort), then preload the formats used across the app. Non-blocking
  /// and safe to call before runApp — failures never crash the app.
  /// Idempotent: repeated calls return the same in-flight/completed future.
  Future<void> init() {
    if (!AdConfig.adsEnabled || _runningUnderTest) return Future.value();
    if (_initFuture != null) return _initFuture!;
    _initFuture = _doInit();
    return _initFuture!;
  }

  Future<void> _doInit() async {
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    if (AdConfig.useMetaAds) {
      // Meta direct SDK: no MobileAds, no UMP consent (Google-specific),
      // no mediation adapter status — one init call, then preload.
      try {
        final bool? ok = await FacebookAudienceNetwork.init();
        metrics.log('init_ok', fields: <String, Object?>{
          'network': 'meta',
          'result': ok,
          'test_ads': AdConfig.useTestAds,
        });
      } catch (e) {
        metrics.log('init_fail',
            fields: <String, Object?>{'network': 'meta', 'err': e.toString()});
        return;
      }
      _consentReady = true; // consent is handled outside this SDK path
      unawaited(_preloadAll());
      return;
    }

    try {
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      final InitializationStatus status = await MobileAds.instance.initialize();
      _logAdapterStatus(status);
      metrics.log(
        'init_ok',
        fields: <String, Object?>{
          'test_ads': AdConfig.useTestAds,
          'adapters': status.adapterStatuses.length,
        },
      );
    } catch (e) {
      metrics.log('init_fail', fields: <String, Object?>{'err': e.toString()});
      return;
    }

    unawaited(_gatherConsent());
    // Preload after consent is resolved (or after a short grace period).
    unawaited(_preloadAll());
  }

  /// Mediation only earns impressions if the adapters actually initialize.
  /// A `notReady` Meta adapter means Meta demand never participates and the
  /// fill rate silently collapses — this makes that visible.
  void _logAdapterStatus(InitializationStatus status) {
    final entries = status.adapterStatuses.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final MapEntry<String, AdapterStatus> e in entries) {
      metrics.log(
        'adapter_status',
        fields: <String, Object?>{
          'adapter': e.key,
          'state': e.value.state.name,
          'latency_s': e.value.latency,
          'desc': e.value.description,
        },
      );
    }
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
                metrics.log(
                  'consent_form_error',
                  fields: <String, Object?>{'msg': formError.message},
                );
              }
            });
          }
          _consentReady = true;
          if (!completer.isCompleted) completer.complete();
        },
        (FormError error) {
          metrics.log(
            'consent_update_fail',
            fields: <String, Object?>{'msg': error.message},
          );
          _consentReady = true;
          if (!completer.isCompleted) completer.complete();
        },
      );
      await completer.future.timeout(const Duration(seconds: 8), onTimeout: () {
        _consentReady = true;
      });
    } catch (e) {
      metrics.log('consent_flow_fail', fields: <String, Object?>{'err': e.toString()});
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
    // NOTE: deliberately NOT preloading the rewarded format. `showRewarded`
    // has no call sites in this app and `_prodRewarded` is still a
    // `REPLACE_` placeholder (so it would fall back to Google's TEST unit).
    // Preloading it produced a guaranteed request that can never become an
    // impression, plus an ad that was never disposed. It now loads lazily
    // from `showRewarded()` the day a reward surface exists.
  }

  // ── Interstitial ────────────────────────────────────────────────────────

  /// Preload an interstitial if cooldown allows. Safe to call repeatedly.
  Future<void> preloadInterstitial() async {
    if (!AdConfig.adsEnabled || !_initialized) return;
    if (AdConfig.useMetaAds) return _preloadMetaInterstitial();
    if (_interstitialLoading || _interstitial != null) {
      metrics.log(
        'interstitial_load_skip',
        fields: <String, Object?>{
          'reason': _interstitialLoading ? 'in_flight' : 'already_loaded',
        },
      );
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastInterstitialLoad) < AdConfig.loadCooldown) {
      metrics.log(
        'interstitial_load_skip',
        fields: <String, Object?>{'reason': 'load_cooldown'},
      );
      return;
    }
    _lastInterstitialLoad = now;
    _interstitialLoading = true;
    metrics.log(
      'interstitial_load_start',
      fields: <String, Object?>{'unit': AdConfig.interstitialUnitId},
    );
    try {
      await InterstitialAd.load(
        adUnitId: AdConfig.interstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            _interstitial = ad;
            _interstitialLoading = false;
            _interstitialFailures = 0;
            metrics.log('interstitial_load_ok');
          },
          onAdFailedToLoad: (LoadAdError error) {
            _interstitialLoading = false;
            _interstitialFailures++;
            metrics.log(
              'interstitial_load_fail',
              fields: <String, Object?>{
                'code': error.code,
                'reason': AdMetrics.classifyLoadError(error),
                'msg': error.message,
                'attempt': _interstitialFailures,
              },
            );
            _scheduleInterstitialRetry();
          },
        ),
      );
    } catch (e) {
      _interstitialLoading = false;
      _interstitialFailures++;
      metrics.log(
        'interstitial_load_throw',
        fields: <String, Object?>{'err': e.toString()},
      );
      _scheduleInterstitialRetry();
    }
  }

  /// Exponential backoff: 60s → 120s → 240s → 480s → 600s (capped).
  /// A flat 60s retry on a no-filling unit is a steady stream of requests
  /// that can never produce an impression.
  void _scheduleInterstitialRetry() {
    // `_interstitialFailures` was already incremented by the caller, so the
    // first retry is attempt 0.
    final int attempt = _interstitialFailures - 1;
    final int exp = attempt < 0 ? 0 : (attempt > 4 ? 4 : attempt);
    Duration delay = AdConfig.retryBackoff * (1 << exp);
    if (delay > AdConfig.retryBackoffMax) delay = AdConfig.retryBackoffMax;
    metrics.log(
      'interstitial_retry_scheduled',
      fields: <String, Object?>{'delay_s': delay.inSeconds},
    );
    unawaited(Future<void>.delayed(delay, preloadInterstitial));
  }

  // ── Interstitial — Meta direct SDK (AdConfig.useMetaAds) ────────────────

  /// Meta keeps a single static interstitial on the native side, so "loaded"
  /// is a bool rather than an object. The listener stays registered for the
  /// session and drives load/show state for every subsequent cycle.
  Future<void> _preloadMetaInterstitial() async {
    if (_interstitialLoading || _metaInterstitialLoaded ||
        _metaInterstitialShowing) {
      metrics.log(
        'interstitial_load_skip',
        fields: <String, Object?>{
          'reason': _interstitialLoading
              ? 'in_flight'
              : (_metaInterstitialShowing ? 'showing' : 'already_loaded'),
        },
      );
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastInterstitialLoad) < AdConfig.loadCooldown) {
      metrics.log(
        'interstitial_load_skip',
        fields: <String, Object?>{'reason': 'load_cooldown'},
      );
      return;
    }
    _lastInterstitialLoad = now;
    _interstitialLoading = true;
    metrics.log(
      'interstitial_load_start',
      fields: <String, Object?>{
        'unit': AdConfig.metaInterstitialPlacementRef,
        'network': 'meta',
      },
    );
    try {
      final bool? started = await FacebookAudienceNetwork.loadInterstitialAd(
        placementId: AdConfig.metaInterstitialPlacementRef,
        listener: _onMetaInterstitialEvent,
      );
      if (started == false && _interstitialLoading) {
        // Native refused to even start the load (rare — exception path).
        _interstitialLoading = false;
        _interstitialFailures++;
        metrics.log(
          'interstitial_load_fail',
          fields: <String, Object?>{
            'network': 'meta',
            'msg': 'start_refused',
            'attempt': _interstitialFailures,
          },
        );
        _scheduleInterstitialRetry();
      }
      // LOADED / ERROR arrive async through [_onMetaInterstitialEvent].
    } catch (e) {
      _interstitialLoading = false;
      _interstitialFailures++;
      metrics.log('interstitial_load_throw',
          fields: <String, Object?>{'err': e.toString()});
      _scheduleInterstitialRetry();
    }
  }

  /// Single listener for every Meta interstitial event (registered on each
  /// load; the package keeps one static listener — exactly our one-ad model).
  void _onMetaInterstitialEvent(InterstitialAdResult result, dynamic data) {
    switch (result) {
      case InterstitialAdResult.LOADED:
        _interstitialLoading = false;
        _metaInterstitialLoaded = true;
        _interstitialFailures = 0;
        metrics.log('interstitial_load_ok');
      case InterstitialAdResult.ERROR:
        _interstitialLoading = false;
        _metaInterstitialLoaded = false;
        _interstitialFailures++;
        metrics.log(
          'interstitial_load_fail',
          fields: <String, Object?>{
            'network': 'meta',
            'code': data is Map ? data['error_code'] : null,
            'msg': data is Map ? data['error_message'] : '$data',
            'attempt': _interstitialFailures,
          },
        );
        _scheduleInterstitialRetry();
      case InterstitialAdResult.DISPLAYED:
        metrics.log('interstitial_shown');
      case InterstitialAdResult.LOGGING_IMPRESSION:
        metrics.log('interstitial_impression');
      case InterstitialAdResult.CLICKED:
        metrics.log('interstitial_click');
      case InterstitialAdResult.DISMISSED:
        _metaInterstitialShowing = false;
        _metaInterstitialLoaded = false;
        metrics.log('interstitial_dismissed');
        // User is back — warm the next slot.
        unawaited(preloadInterstitial());
    }
  }

  /// Show an interstitial if one is ready, not suppressed, and cooldown has
  /// elapsed. Returns true when the ad was accepted for display.
  ///
  /// [source] names the trigger (`push`, `tab_switch`, `tasbeeh_complete`,
  /// `streak_complete`, `share_done`) and is recorded on every log line so
  /// which placement actually earns can be measured instead of guessed at.
  ///
  /// The cooldown is consumed ONLY once the platform accepted the show.
  /// Previously it was consumed before `ad.show()`, so a failed show burned
  /// the 45s window and the next legitimate trigger was silently skipped.
  Future<bool> showInterstitialIfDue({String source = 'unknown'}) async {
    if (!AdConfig.adsEnabled) return false;
    if (_suppressed) {
      metrics.log('interstitial_show_skip',
          fields: <String, Object?>{'reason': 'suppressed', 'source': source});
      return false;
    }
    final now = DateTime.now();
    if (now.difference(_lastInterstitial) < AdConfig.interstitialCooldown) {
      final int remaining =
          (AdConfig.interstitialCooldown - now.difference(_lastInterstitial)).inSeconds;
      metrics.log(
        'interstitial_show_skip',
        fields: <String, Object?>{
          'reason': 'cooldown',
          'remaining_s': remaining,
          'source': source,
        },
      );
      return false;
    }
    if (_interstitial == null && !AdConfig.useMetaAds) {
      metrics.log('interstitial_show_skip',
          fields: <String, Object?>{'reason': 'not_loaded', 'source': source});
      unawaited(preloadInterstitial());
      return false;
    }

    if (AdConfig.useMetaAds) {
      if (!_metaInterstitialLoaded || _metaInterstitialShowing) {
        metrics.log(
          'interstitial_show_skip',
          fields: <String, Object?>{
            'reason':
                _metaInterstitialShowing ? 'showing' : 'not_loaded',
            'source': source,
          },
        );
        unawaited(preloadInterstitial());
        return false;
      }
      metrics.log('interstitial_show_attempt',
          fields: <String, Object?>{'source': source, 'network': 'meta'});
      try {
        final bool? shown =
            await FacebookAudienceNetwork.showInterstitialAd(delay: 0);
        if (shown == true) {
          _lastInterstitial = DateTime.now();
          _metaInterstitialLoaded = false;
          _metaInterstitialShowing = true;
          metrics.log('interstitial_show_accepted',
              fields: <String, Object?>{'source': source});
          // DISMISSED (via the listener) reloads the next one.
          return true;
        }
        // Native said no (invalidated / never loaded) — do NOT burn cooldown.
        metrics.log('interstitial_show_fail',
            fields: <String, Object?>{'source': source, 'msg': 'refused'});
        _metaInterstitialLoaded = false;
        unawaited(preloadInterstitial());
        return false;
      } catch (e) {
        metrics.log('interstitial_show_error',
            fields: <String, Object?>{'err': e.toString()});
        unawaited(preloadInterstitial());
        return false;
      }
    }

    final InterstitialAd ad = _interstitial!;
    _interstitial = null;

    // `await ad.show()` resolves as soon as the native call is accepted —
    // it does NOT wait for dismissal. Impression / dismissal / show-failure
    // all arrive through this callback, so this is where the ad must be
    // disposed and the next one preloaded.
    bool disposed = false;
    void release() {
      if (disposed) return;
      disposed = true;
      ad.dispose();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (InterstitialAd a) {
        metrics.log('interstitial_shown');
      },
      onAdImpression: (InterstitialAd a) {
        metrics.log('interstitial_impression');
      },
      onAdClicked: (InterstitialAd a) {
        metrics.log('interstitial_click');
      },
      onAdFailedToShowFullScreenContent: (InterstitialAd a, AdError error) {
        metrics.log(
          'interstitial_show_fail',
          fields: <String, Object?>{'code': error.code, 'msg': error.message},
        );
        release();
        unawaited(preloadInterstitial());
      },
      onAdDismissedFullScreenContent: (InterstitialAd a) {
        metrics.log('interstitial_dismissed');
        release();
        // Reload only after the user is back so the next slot is warm
        // without racing the fullscreen ad.
        unawaited(preloadInterstitial());
      },
    );

    metrics
        .log('interstitial_show_attempt', fields: <String, Object?>{'source': source});
    try {
      await ad.show();
      // Accepted — start the cooldown now, not earlier.
      _lastInterstitial = DateTime.now();
      metrics.log('interstitial_show_accepted',
          fields: <String, Object?>{'source': source});
      return true;
    } catch (e) {
      // Never started: do NOT burn the cooldown.
      metrics.log('interstitial_show_error', fields: <String, Object?>{'err': e.toString()});
      release();
      unawaited(preloadInterstitial());
      return false;
    }
  }

  // ── Rewarded ────────────────────────────────────────────────────────────

  Future<void> preloadRewarded() async {
    if (!AdConfig.adsEnabled || !_initialized) return;
    if (AdConfig.useMetaAds) return; // AdMob-only format in this build
    if (_rewardedLoading || _rewarded != null) return;
    final now = DateTime.now();
    if (now.difference(_lastRewardedLoad) < AdConfig.loadCooldown) return;
    _lastRewardedLoad = now;
    _rewardedLoading = true;
    metrics.log(
      'rewarded_load_start',
      fields: <String, Object?>{'unit': AdConfig.rewardedUnitId},
    );
    try {
      await RewardedAd.load(
        adUnitId: AdConfig.rewardedUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _rewarded = ad;
            _rewardedLoading = false;
            metrics.log('rewarded_load_ok');
          },
          onAdFailedToLoad: (LoadAdError error) {
            _rewardedLoading = false;
            metrics.log(
              'rewarded_load_fail',
              fields: <String, Object?>{
                'code': error.code,
                'reason': AdMetrics.classifyLoadError(error),
                'msg': error.message,
              },
            );
            unawaited(
              Future<void>.delayed(AdConfig.retryBackoff, preloadRewarded),
            );
          },
        ),
      );
    } catch (e) {
      _rewardedLoading = false;
      metrics.log('rewarded_load_throw', fields: <String, Object?>{'err': e.toString()});
    }
  }

  /// Show a rewarded ad. [onReward] fires only after the user earns it.
  /// Returns true when an ad was shown.
  Future<bool> showRewarded({
    required void Function(RewardItem reward) onReward,
  }) async {
    if (!AdConfig.adsEnabled || _suppressed) return false;
    if (AdConfig.useMetaAds) return false; // AdMob-only format in this build
    if (_rewarded == null) {
      unawaited(preloadRewarded());
      return false;
    }
    final ad = _rewarded!;
    _rewarded = null;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (RewardedAd a) => metrics.log('rewarded_shown'),
      onAdImpression: (RewardedAd a) => metrics.log('rewarded_impression'),
      onAdFailedToShowFullScreenContent: (RewardedAd a, AdError error) {
        metrics.log(
          'rewarded_show_fail',
          fields: <String, Object?>{'code': error.code, 'msg': error.message},
        );
        a.dispose();
        unawaited(preloadRewarded());
      },
      onAdDismissedFullScreenContent: (RewardedAd a) {
        metrics.log('rewarded_dismissed');
        a.dispose();
        unawaited(preloadRewarded());
      },
    );
    var shown = false;
    try {
      await ad.show(
        onUserEarnedReward: (AdWithoutView _, RewardItem reward) => onReward(reward),
      );
      shown = true;
      metrics.log('rewarded_show_accepted');
    } catch (e) {
      metrics.log('rewarded_show_error', fields: <String, Object?>{'err': e.toString()});
      ad.dispose();
      unawaited(preloadRewarded());
    }
    return shown;
  }

  // ── App Open ────────────────────────────────────────────────────────────

  Future<void> preloadAppOpen() async {
    if (!AdConfig.adsEnabled || !_initialized) return;
    if (AdConfig.useMetaAds) return; // AdMob-only format in this build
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
            metrics.log('appopen_load_ok');
          },
          onAdFailedToLoad: (LoadAdError error) {
            _appOpenLoading = false;
            metrics.log(
              'appopen_load_fail',
              fields: <String, Object?>{
                'code': error.code,
                'reason': AdMetrics.classifyLoadError(error),
                'msg': error.message,
              },
            );
          },
        ),
      );
    } catch (e) {
      _appOpenLoading = false;
      metrics.log('appopen_load_throw', fields: <String, Object?>{'err': e.toString()});
    }
  }

  /// Show an app-open ad on cold start if available and not suppressed.
  Future<bool> showAppOpenIfAvailable() async {
    if (!AdConfig.adsEnabled || _suppressed) return false;
    if (AdConfig.useMetaAds) return false; // AdMob-only format in this build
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
      metrics.log('appopen_show_accepted');
    } catch (e) {
      metrics.log('appopen_show_error', fields: <String, Object?>{'err': e.toString()});
    } finally {
      ad.dispose();
      unawaited(preloadAppOpen());
    }
    return shown;
  }

  // ── Banner ──────────────────────────────────────────────────────────────

  /// Hand out the banner for [slot], starting a load if there isn't one.
  ///
  /// The caller MUST call [releaseBanner] with the same [slot] when it stops
  /// rendering the ad. Ownership never transfers to the caller: AdService
  /// disposes the ad after [AdConfig.bannerReleaseDelay] so an idle banner
  /// cannot sit in the background issuing refresh requests with no
  /// impressions.
  ///
  /// [onLateLoad] fires if a fill arrives after [AdConfig.bannerLoadTimeout]
  /// — the UI has already stopped waiting, but the request was already
  /// counted by AdMob, so it is shown rather than thrown away.
  Future<BannerAd?> acquireBanner({
    required String slot,
    void Function(BannerAd ad)? onLateLoad,
  }) async {
    if (!AdConfig.adsEnabled) {
      metrics.log('banner_skip', fields: <String, Object?>{'slot': slot, 'reason': 'disabled'});
      return null;
    }
    // Ensure the SDK is initialized even if a screen mounts before init()
    // finished — otherwise the banner would silently never load.
    if (!_initialized) await init();
    if (!_initialized) {
      metrics.log('banner_skip', fields: <String, Object?>{'slot': slot, 'reason': 'not_initialized'});
      return null;
    }

    final _BannerSlot entry = _bannerSlots.putIfAbsent(slot, () => _BannerSlot(slot));
    entry.held = true;
    entry.releaseTimer?.cancel();
    entry.releaseTimer = null;

    final BannerAd? existing = entry.ad;
    if (existing != null) {
      final DateTime? at = entry.loadedAt;
      metrics.log(
        'banner_cache_hit',
        fields: <String, Object?>{
          'slot': slot,
          'age_s': at == null ? -1 : DateTime.now().difference(at).inSeconds,
        },
      );
      return existing;
    }

    Future<BannerAd?>? pending = entry.pending;
    if (pending == null) {
      metrics.log(
        'banner_load_start',
        fields: <String, Object?>{'slot': slot, 'unit': AdConfig.bannerUnitId},
      );
      pending = _startBannerLoad(entry);
      entry.pending = pending;
      final Future<BannerAd?> tracked = pending;
      unawaited(tracked.whenComplete(() {
        if (identical(entry.pending, tracked)) entry.pending = null;
      }));
    } else {
      // Two live widgets for one placement should never happen, but if it
      // does we share the in-flight load rather than doubling the request.
      metrics.log('banner_duplicate_request', fields: <String, Object?>{'slot': slot});
    }

    try {
      return await pending.timeout(AdConfig.bannerLoadTimeout);
    } on TimeoutException {
      metrics.log(
        'banner_load_timeout',
        fields: <String, Object?>{
          'slot': slot,
          'timeout_s': AdConfig.bannerLoadTimeout.inSeconds,
        },
      );
      // Do NOT dispose here. The native request is still outstanding; killing
      // it converts a slow fill into a guaranteed zero-impression request.
      final Future<BannerAd?> late = pending;
      unawaited(late.then((BannerAd? ad) {
        if (ad == null) return;
        if (!entry.held) {
          _scheduleBannerRelease(entry);
          return;
        }
        onLateLoad?.call(ad);
      }));
      return null;
    }
  }

  /// Called when a banner widget stops rendering its ad.
  void releaseBanner(String slot) {
    final _BannerSlot? entry = _bannerSlots[slot];
    if (entry == null) return;
    entry.held = false;
    _scheduleBannerRelease(entry);
  }

  void _scheduleBannerRelease(_BannerSlot entry) {
    entry.releaseTimer?.cancel();
    entry.releaseTimer = Timer(AdConfig.bannerReleaseDelay, () {
      entry.releaseTimer = null;
      if (entry.held) return;
      final BannerAd? ad = entry.ad;
      entry.ad = null;
      entry.loadedAt = null;
      if (ad != null) {
        ad.dispose();
        metrics.log('banner_released', fields: <String, Object?>{'slot': entry.id});
      }
    });
  }

  Future<BannerAd?> _startBannerLoad(_BannerSlot entry) {
    final Completer<BannerAd?> completer = Completer<BannerAd?>();
    late final BannerAd banner;
    banner = BannerAd(
      adUnitId: AdConfig.bannerUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          entry.ad = banner;
          entry.loadedAt = DateTime.now();
          metrics.log('banner_load_ok', fields: <String, Object?>{'slot': entry.id});
          // Nobody was waiting for it (the only acquirer already released).
          if (!entry.held) _scheduleBannerRelease(entry);
          if (!completer.isCompleted) completer.complete(banner);
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          banner.dispose();
          metrics.log(
            'banner_load_fail',
            fields: <String, Object?>{
              'slot': entry.id,
              'code': error.code,
              'reason': AdMetrics.classifyLoadError(error),
              'msg': error.message,
            },
          );
          if (!completer.isCompleted) completer.complete(null);
        },
        onAdImpression: (Ad ad) =>
            metrics.log('banner_impression', fields: <String, Object?>{'slot': entry.id}),
        onAdClicked: (Ad ad) =>
            metrics.log('banner_click', fields: <String, Object?>{'slot': entry.id}),
        onAdOpened: (Ad ad) =>
            metrics.log('banner_open', fields: <String, Object?>{'slot': entry.id}),
        onAdClosed: (Ad ad) =>
            metrics.log('banner_close', fields: <String, Object?>{'slot': entry.id}),
      ),
    );
    unawaited(banner.load().catchError((Object e) {
      banner.dispose();
      metrics.log(
        'banner_load_throw',
        fields: <String, Object?>{'slot': entry.id, 'err': e.toString()},
      );
      if (!completer.isCompleted) completer.complete(null);
    }));
    return completer.future;
  }

  // ── Lifecycle ───────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    metrics.log('lifecycle', fields: <String, Object?>{'state': state.name});
    if (state == AppLifecycleState.resumed) {
      // Refresh stock after returning to the app.
      unawaited(preloadInterstitial());
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (AdConfig.useMetaAds) {
      unawaited(FacebookAudienceNetwork.destroyInterstitialAd());
      _metaInterstitialLoaded = false;
      _metaInterstitialShowing = false;
    } else {
      _interstitial?.dispose();
    }
    _rewarded?.dispose();
    _appOpen?.dispose();
    _interstitial = null;
    _rewarded = null;
    _appOpen = null;
    for (final _BannerSlot slot in _bannerSlots.values) {
      slot.releaseTimer?.cancel();
      slot.ad?.dispose();
    }
    _bannerSlots.clear();
    _initialized = false;
    _initFuture = null;
    metrics.log('service_disposed');
  }
}

/// Mutable state for one banner placement.
class _BannerSlot {
  _BannerSlot(this.id);

  final String id;

  /// Currently loaded ad, if any. Null while loading or after a release.
  BannerAd? ad;

  DateTime? loadedAt;

  /// True while a widget is rendering this slot. An unloaded-but-acquired
  /// slot stays held so a late fill is delivered instead of parked.
  bool held = false;

  Timer? releaseTimer;

  /// In-flight load, shared by any concurrent acquirer of this slot.
  Future<BannerAd?>? pending;
}
