import 'dart:async';

import 'package:facebook_audience_network/facebook_audience_network.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../config/ad_config.dart';
import '../../services/ad_metrics.dart';
import '../../services/ad_service.dart';

/// A self-contained banner-ad tile.
///
/// AdMob path: acquires a banner from [AdService] for its [slot] and renders
/// it inside an [AdWidget]. Handles loading / empty / error states
/// gracefully. When ads are disabled or no ad fills, it renders nothing
/// (zero footprint) so the UI is never broken.
///
/// Meta path ([AdConfig.useMetaAds]): renders [FacebookBannerAd] directly —
/// the Meta widget loads itself on mount, so there is no acquire/release
/// cycle; the same visibility gate still prevents hidden tabs from paying
/// for a request.
///
/// Two things make the AdMob path cheap instead of wasteful:
///
///  * **It only loads while visible.** [MainShell] is an `IndexedStack`, so
///    every tab is built and laid out at startup. Depending on
///    [Visibility] means a request is issued only for a screen the user
///    actually opened — previously all three banner screens fired a request
///    on cold start that could never become an impression.
///  * **It never disposes the ad.** The ad is owned by [AdService]'s slot
///    cache, so a ListView recycling past this tile, a filter change, or a
///    tab flip re-attaches the ad already paid for instead of requesting a
///    new one.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({
    super.key,
    this.slot = 'default',
    this.margin = const EdgeInsets.symmetric(vertical: 8),
  });

  /// Stable identity of this placement. Every screen must pass its own id
  /// (`'radio'`, `'settings'`, `'tasbeeh'`) so a recycled tile re-uses the
  /// already-loaded ad rather than firing a second request.
  final String slot;

  /// Optional outer margin. Set to `EdgeInsets.zero` to embed flush in a list.
  final EdgeInsetsGeometry margin;

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _banner;
  bool _loading = false;
  bool _failed = false;
  bool _requested = false;

  // Meta path state: the FacebookBannerAd widget loads on mount and reports
  // through its listener; there is no AdService slot to own.
  bool _metaLoaded = false;
  bool _metaFailed = false;

  @override
  void dispose() {
    // Deliberately NOT disposing the ad — see the class docs. AdService
    // releases it after a short grace period so a re-mount can still reuse
    // it, and destroys it for good if nobody comes back.
    if (_requested && !AdConfig.useMetaAds) {
      AdService.instance.releaseBanner(widget.slot);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `Visibility.of` registers an inherited dependency, so this rebuilds the
    // moment IndexedStack selects/deselects our tab. It must be read during
    // build for the dependency to register.
    final bool visible = Visibility.of(context);

    if (AdConfig.useMetaAds) {
      return _buildMeta(visible);
    }

    if (visible && !_requested && AdConfig.adsEnabled) {
      _requested = true;
      _loading = true;
      // Only ever awaited later: `acquireBanner` yields before any setState,
      // so this never mutates state mid-build.
      unawaited(_acquire());
    }

    if (_loading) {
      // Reserve the banner's height while loading to avoid layout jumps.
      return Padding(
        padding: widget.margin,
        child: const SizedBox(
          height: 50,
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }
    if (_failed || _banner == null) {
      // No ad available — render nothing (safe, no broken UI).
      return const SizedBox.shrink();
    }
    return Padding(
      padding: widget.margin,
      child: Align(
        alignment: Alignment.center,
        child: SizedBox(
          width: _banner!.size.width.toDouble(),
          height: _banner!.size.height.toDouble(),
          child: AdWidget(ad: _banner!),
        ),
      ),
    );
  }

  // ── Meta direct-SDK path (AdConfig.useMetaAds) ──────────────────────────

  Widget _buildMeta(bool visible) {
    if (visible && !_requested && AdConfig.adsEnabled) {
      _requested = true;
    }
    if (!_requested) {
      // Hidden tab: render nothing so IndexedStack pre-building never pays.
      return const SizedBox.shrink();
    }
    if (_metaFailed) {
      return const SizedBox.shrink();
    }

    // Reserve height up front (the Meta view grows in at 0.5px internally
    // until LOADED — the fixed box keeps the layout stable).
    return Padding(
      padding: widget.margin,
      child: Center(
        child: SizedBox(
          width: BannerSize.STANDARD.width.toDouble(),
          height: BannerSize.STANDARD.height.toDouble(),
          child: Stack(
            alignment: Alignment.center,
            children: [
              FacebookBannerAd(
                placementId: AdConfig.metaBannerPlacementRef,
                bannerSize: BannerSize.STANDARD,
                listener: _onMetaBannerEvent,
              ),
              if (!_metaLoaded)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _onMetaBannerEvent(BannerAdResult result, dynamic data) {
    if (!mounted) return;
    switch (result) {
      case BannerAdResult.LOADED:
        AdMetrics.instance.log(
          'banner_load_ok',
          fields: <String, Object?>{'slot': widget.slot, 'network': 'meta'},
        );
        setState(() {
          _metaLoaded = true;
          _metaFailed = false;
        });
      case BannerAdResult.ERROR:
        AdMetrics.instance.log(
          'banner_load_fail',
          fields: <String, Object?>{
            'slot': widget.slot,
            'network': 'meta',
            'msg': '$data',
          },
        );
        setState(() {
          _metaFailed = true;
          _metaLoaded = false;
        });
      case BannerAdResult.LOGGING_IMPRESSION:
        AdMetrics.instance.log(
          'banner_impression',
          fields: <String, Object?>{'slot': widget.slot, 'network': 'meta'},
        );
      case BannerAdResult.CLICKED:
        AdMetrics.instance.log(
          'banner_click',
          fields: <String, Object?>{'slot': widget.slot, 'network': 'meta'},
        );
    }
  }

  // ── AdMob path ──────────────────────────────────────────────────────────

  Future<void> _acquire() async {
    final BannerAd? banner = await AdService.instance.acquireBanner(
      slot: widget.slot,
      onLateLoad: (BannerAd ad) {
        // The 12s spinner timed out but the fill arrived anyway. Show it —
        // AdMob already counted the request.
        if (!mounted) return;
        AdMetrics.instance.log(
          'banner_late_fill',
          fields: <String, Object?>{'slot': widget.slot},
        );
        setState(() {
          _banner = ad;
          _loading = false;
          _failed = false;
        });
      },
    );
    if (!mounted) {
      // The ad stays owned by AdService's slot cache; releasing it here would
      // hand back an ad another widget may be about to re-attach.
      return;
    }
    setState(() {
      _banner = banner;
      _loading = false;
      _failed = banner == null;
    });
  }
}
