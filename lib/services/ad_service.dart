import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'interstitial_pacer.dart';
import 'mobile_ads_config.dart';
import 'storage_service.dart';

enum RewardOutcome {
  /// The video was watched and the ad-free day has started.
  earned,

  /// The user closed the video early.
  closedEarly,

  /// No video could be shown.
  unavailable,
}

/// Finzo's ads: consent, the full-screen ad between tasks and the video a user
/// can choose to watch. Nothing here ever delays or blocks what the user was
/// doing. The banner is drawn by `AdaptiveBannerAdSlot`.
class AdService extends ChangeNotifier {
  AdService._();
  static final instance = AdService._();

  bool _started = false;
  bool _sdkReady = false;
  bool _privacyOptionsRequired = false;
  bool _showingAd = false;
  Future<void> _sdkQueue = Future.value();
  Timer? _adFreeEnd;

  InterstitialAd? _interstitial;
  DateTime? _interstitialLoadedAt;
  bool _loadingInterstitial = false;

  RewardedAd? _rewarded;
  DateTime? _rewardedLoadedAt;
  Future<RewardedAd?>? _loadingRewarded;

  late final _pacer = InterstitialPacer(
    tasksPerAd: MobileAdsConfig.tasksPerInterstitial,
    minGap: MobileAdsConfig.minInterstitialGap,
    tasks: StorageService.getAdTaskCount(),
  );

  /// True once consent allows ads and the ad library has started.
  bool get isReady => _sdkReady;

  /// True when ads may be on screen now.
  bool get showAds => _sdkReady && adFreeUntil == null;

  /// When the ad-free time ends, or null if there is none.
  DateTime? get adFreeUntil => StorageService.adFreeUntil();

  /// True where the law requires a way to change the consent choice.
  bool get privacyOptionsRequired => _privacyOptionsRequired;

  /// Asks for consent where the law needs it, then starts the ad library. Call
  /// once the app is on screen. Without internet nothing is shown.
  Future<void> start() async {
    if (!MobileAdsConfig.isSupported || _started) return;
    _started = true;
    _watchAdFreeEnd();
    _requestConsent();
    // Consent from an earlier session lets ads load without waiting.
    await _initialiseSdk();
  }

  /// Call when the app comes back to the front.
  void resume() {
    if (!_started) return;
    if (!_sdkReady) _requestConsent();
    _watchAdFreeEnd();
    notifyListeners();
    // Replaces an expired ad, or one that failed to load without internet.
    _preload();
  }

  /// Google requires the consent state to be refreshed on every launch.
  void _requestConsent() {
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) debugPrint('Ad consent form: ${error.message}');
        });
        await _afterConsent();
      },
      (error) async {
        debugPrint('Ad consent: ${error.message}');
        await _afterConsent();
      },
    );
  }

  Future<void> _afterConsent() async {
    final status = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus();
    _privacyOptionsRequired = status == PrivacyOptionsRequirementStatus.required;
    notifyListeners();
    await _initialiseSdk();
  }

  /// Calls are queued, so an early "not yet allowed" cannot swallow a later
  /// attempt made after the user has answered.
  Future<void> _initialiseSdk() =>
      _sdkQueue = _sdkQueue.then((_) => _tryInitialiseSdk());

  Future<void> _tryInitialiseSdk() async {
    if (_sdkReady) return;
    try {
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(testDeviceIds: MobileAdsConfig.testDeviceIds),
      );
      await MobileAds.instance.initialize();
      _sdkReady = true;
      notifyListeners();
      _preload();
    } catch (error) {
      debugPrint('Ads could not start: $error');
    }
  }

  Future<void> showPrivacyOptions() async {
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) debugPrint('Ad privacy options: ${error.message}');
    });
    await _afterConsent();
  }

  void _preload() {
    _preloadInterstitial();
    if (showAds) _loadRewarded();
  }

  bool _isFresh(DateTime? loadedAt) =>
      loadedAt != null &&
      DateTime.now().difference(loadedAt) < MobileAdsConfig.adLifetime;

  void _preloadInterstitial() {
    if (!showAds || _loadingInterstitial) return;
    if (_interstitial != null) {
      if (_isFresh(_interstitialLoadedAt)) return;
      _interstitial!.dispose();
      _interstitial = null;
    }
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: MobileAdsConfig.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          _interstitial = ad;
          _interstitialLoadedAt = DateTime.now();
        },
        onAdFailedToLoad: (error) {
          _loadingInterstitial = false;
          debugPrint('Full-screen ad did not load: ${error.message}');
        },
      ),
    );
  }

  /// Call when the user has finished a task and is moving on. Now and then a
  /// full-screen ad follows after [delay]. If none is ready, nothing happens.
  void taskFinished({
    bool major = false,
    Duration delay = const Duration(milliseconds: 300),
  }) {
    if (!MobileAdsConfig.isSupported) return;
    _pacer.completed(major: major);
    StorageService.setAdTaskCount(_pacer.tasks);
    Future<void>.delayed(delay, _showInterstitialIfDue);
  }

  void _showInterstitialIfDue() {
    final state = WidgetsBinding.instance.lifecycleState;
    // Never over another app.
    if (state != null && state != AppLifecycleState.resumed) return;
    final ad = _interstitial;
    if (!showAds ||
        _showingAd ||
        !_pacer.isDue ||
        ad == null ||
        !_isFresh(_interstitialLoadedAt)) {
      _preloadInterstitial();
      return;
    }
    _interstitial = null;
    _showingAd = true;
    void close(InterstitialAd ad) {
      ad.dispose();
      _showingAd = false;
      _preloadInterstitial();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) {
        _pacer.shown();
        StorageService.setAdTaskCount(_pacer.tasks);
      },
      onAdDismissedFullScreenContent: close,
      onAdFailedToShowFullScreenContent: (ad, _) => close(ad),
    );
    ad.show();
  }

  /// A video ready to show, loading one if needed. Gives up after 15 seconds.
  Future<RewardedAd?> _loadRewarded() {
    final ready = _rewarded;
    if (ready != null) {
      if (_isFresh(_rewardedLoadedAt)) return Future.value(ready);
      ready.dispose();
      _rewarded = null;
    }
    return _loadingRewarded ??= _requestRewarded()
        .timeout(const Duration(seconds: 15), onTimeout: () => null)
        .whenComplete(() => _loadingRewarded = null);
  }

  Future<RewardedAd?> _requestRewarded() {
    final result = Completer<RewardedAd?>();
    RewardedAd.load(
      adUnitId: MobileAdsConfig.rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          // Kept even if it arrives late, for the next time it is asked for.
          _rewarded = ad;
          _rewardedLoadedAt = DateTime.now();
          result.complete(ad);
        },
        onAdFailedToLoad: (error) {
          debugPrint('Video ad did not load: ${error.message}');
          result.complete(null);
        },
      ),
    );
    return result.future;
  }

  /// Shows the video the user asked to watch for an ad-free day.
  Future<RewardOutcome> watchForAdFreeDay() async {
    if (!_sdkReady || _showingAd) return RewardOutcome.unavailable;
    final ad = await _loadRewarded();
    if (ad == null) return RewardOutcome.unavailable;
    _rewarded = null;
    _showingAd = true;

    final outcome = Completer<RewardOutcome>();
    Future<void>? granted;
    void close(RewardedAd ad, RewardOutcome ifNotEarned) async {
      ad.dispose();
      _showingAd = false;
      await granted;
      outcome.complete(granted == null ? ifNotEarned : RewardOutcome.earned);
      _preload();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) =>
          close(ad, RewardOutcome.closedEarly),
      onAdFailedToShowFullScreenContent: (ad, _) =>
          close(ad, RewardOutcome.unavailable),
    );
    await ad.show(
      onUserEarnedReward: (_, _) => granted = _grantAdFreeDay(),
    );
    return outcome.future;
  }

  Future<void> _grantAdFreeDay() async {
    await StorageService.extendAdFreePeriod(MobileAdsConfig.adFreeReward);
    _interstitial?.dispose();
    _interstitial = null;
    _watchAdFreeEnd();
    notifyListeners();
  }

  /// Brings the ads back when the ad-free time runs out.
  void _watchAdFreeEnd() {
    _adFreeEnd?.cancel();
    final until = adFreeUntil;
    if (until == null) return;
    _adFreeEnd = Timer(until.difference(DateTime.now()), () {
      notifyListeners();
      _preload();
    });
  }
}
