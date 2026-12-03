import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../config/ad_config.dart';
import '../../services/ad_service.dart';

/// A self-contained banner-ad tile.
///
/// Loads a banner via [AdService] and renders it inside an [AdWidget].
/// Handles loading / empty / error states gracefully and disposes the ad
/// when removed from the tree (no leaks). When ads are disabled or no ad
/// fills, it renders nothing (zero footprint) so the UI is never broken.
class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key, this.margin = const EdgeInsets.symmetric(vertical: 8)});

  /// Optional outer margin. Set to `EdgeInsets.zero` to embed flush in a list.
  final EdgeInsetsGeometry margin;

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _banner;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!AdConfig.adsEnabled) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final banner = await AdService.instance.loadBanner();
    if (!mounted) {
      banner?.dispose();
      return;
    }
    setState(() {
      _banner = banner;
      _loading = false;
      _failed = banner == null;
    });
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
}