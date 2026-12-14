import 'dart:async';

import 'package:flutter/material.dart';

import '../config/ad_config.dart';
import 'ad_service.dart';

/// Entry-based interstitial trigger: shows an ad whenever a new full-screen
/// route is pushed, covering every `Navigator.push` in the app from one
/// place instead of sprinkling call sites across ~58 screens.
///
/// Deliberately skips:
///
///  * non-[PageRoute] routes — dialogs and bottom sheets are not screen
///    changes (settings pickers, confirm dialogs, the "more features" grid).
///  * the initial route (`previousRoute == null`) and anything pushed within
///    [AdConfig.interstitialColdStartGrace] of process start — Google wants
///    the App Open format at launch, not an interstitial.
///  * the MainShell session entry ([AdConfig.mainShellRouteName]) — a
///    first-time user must not hit an ad right after onboarding.
///
/// Frequency is governed centrally by `showInterstitialIfDue` (45s cooldown,
/// audio suppression, load state), so a burst of rapid pushes still yields at
/// most one impression per cooldown window.
class AdNavObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute<dynamic>) return;
    if (previousRoute == null) return;
    if (route.settings.name == AdConfig.mainShellRouteName) return;
    if (DateTime.now().difference(AdService.instance.sessionStart) <
        AdConfig.interstitialColdStartGrace) {
      return;
    }
    unawaited(AdService.instance.showInterstitialIfDue(source: 'push'));
  }
}
