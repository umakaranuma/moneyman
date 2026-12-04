import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/ad_service.dart';
import '../services/mobile_ads_config.dart';

/// A full-width banner above the navigation bar. Its space is held while it
/// loads, and a plain strip keeps it apart from anything tappable, so that
/// nobody taps it by accident.
class AdaptiveBannerAdSlot extends StatefulWidget {
  const AdaptiveBannerAdSlot({super.key});

  @override
  State<AdaptiveBannerAdSlot> createState() => _AdaptiveBannerAdSlotState();
}

class _AdaptiveBannerAdSlotState extends State<AdaptiveBannerAdSlot> {
  final _ads = AdService.instance;
  BannerAd? _ad;
  AdSize? _size;
  bool _loaded = false;
  bool _preparing = false;
  int _width = 0;
  int _failures = 0;
  Timer? _retry;

  @override
  void initState() {
    super.initState();
    _ads.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width != _width) {
      _width = width;
      _clear();
    }
    _sync();
  }

  @override
  void dispose() {
    _ads.removeListener(_sync);
    _retry?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  void _clear() {
    _retry?.cancel();
    _retry = null;
    _ad?.dispose();
    _ad = null;
    _size = null;
    _loaded = false;
  }

  /// Loads, keeps or removes the banner to match what ads are allowed now.
  void _sync() {
    if (!mounted) return;
    if (!_ads.showAds) {
      if (_ad != null || _size != null) setState(_clear);
    } else if (_ad == null && !_preparing && _retry == null) {
      _load();
    }
  }

  Future<void> _load() async {
    _preparing = true;
    final width = _width;
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
      width,
    );
    _preparing = false;
    if (!mounted || size == null || !_ads.showAds) return;
    if (width != _width) return _sync();

    final ad = BannerAd(
      adUnitId: MobileAdsConfig.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || ad != _ad) return;
          _failures = 0;
          setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          // A failed refresh leaves the banner on screen; the library retries.
          if (ad == _ad && _loaded) return;
          ad.dispose();
          if (!mounted || ad != _ad) return;
          debugPrint('Banner did not load: ${error.message}');
          setState(_clear);
          _tryLater();
        },
      ),
    );
    setState(() {
      _ad = ad;
      _size = size;
    });
    await ad.load();
  }

  /// Waits longer after each failure: 30 seconds, then 1, 2, 4 and 5 minutes.
  void _tryLater() {
    final seconds = min(30 * (1 << min(_failures, 4)), 300);
    _failures++;
    _retry = Timer(Duration(seconds: seconds), () {
      _retry = null;
      _sync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = _size;
    if (size == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          const SizedBox(height: 10),
          SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: _loaded ? AdWidget(ad: _ad!) : null,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
