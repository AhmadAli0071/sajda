import 'dart:async';

import 'package:flutter/widgets.dart';

import '../config/ads_config.dart';
import 'meta_interstitial_service.dart';

class AdService with WidgetsBindingObserver {
  AdService._();
  static final AdService instance = AdService._();

  bool _initialized = false;
  DateTime _lastInterstitial = DateTime.fromMillisecondsSinceEpoch(0);

  bool Function()? suppressChecker;
  bool get _suppressed => suppressChecker?.call() ?? false;

  Future<void> init() async {
    if (!AdsConfig.adsEnabled) return;
    if (_initialized) return;
    _initialized = true;
    unawaited(MetaInterstitialService.instance.load(AdsConfig.metaInterstitialPlacementId));
  }

  Future<void> showInterstitialIfDue() async {
    if (!AdsConfig.adsEnabled) return;
    if (_suppressed) return;
    final now = DateTime.now();
    if (now.difference(_lastInterstitial) < AdsConfig.interstitialCooldown) {
      return;
    }
    final meta = MetaInterstitialService.instance;
    if (!meta.isLoaded) {
      unawaited(meta.load(AdsConfig.metaInterstitialPlacementId));
      return;
    }
    _lastInterstitial = now;
    final shown = await meta.show();
    if (!shown) {
      unawaited(meta.load(AdsConfig.metaInterstitialPlacementId));
    }
  }

  void dispose() {
    _initialized = false;
  }
}