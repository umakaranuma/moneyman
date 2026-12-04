import 'package:flutter/foundation.dart';

/// Every ad setting is here, and only here.
class MobileAdsConfig {
  MobileAdsConfig._();

  /// Finzo is published on Android only; other platforms show no ads.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Only release builds use the real ad units. Seeing or tapping real ads
  /// while developing can get the AdMob account suspended, so every other build
  /// uses Google's test units.
  static const useRealAds = kReleaseMode;

  static const bannerAdUnitId = useRealAds
      ? 'ca-app-pub-8425136910231843/9421211590'
      : 'ca-app-pub-3940256099942544/9214589741';
  static const interstitialAdUnitId = useRealAds
      ? 'ca-app-pub-8425136910231843/6543037867'
      : 'ca-app-pub-3940256099942544/1033173712';
  static const rewardedAdUnitId = useRealAds
      ? 'ca-app-pub-8425136910231843/6795048256'
      : 'ca-app-pub-3940256099942544/5224354917';

  /// Phones that get test ads even in a release build.
  static const testDeviceIds = ['AB13D7D0BF33D444802701C880D74ECD'];

  /// A full-screen ad follows at most every this many finished tasks. AdMob
  /// asks for no more than one after every two user actions.
  static const tasksPerInterstitial = 3;

  /// The shortest time between two full-screen ads.
  static const minInterstitialGap = Duration(minutes: 3);

  /// A loaded full-screen ad expires after an hour, so it is replaced sooner.
  static const adLifetime = Duration(minutes: 55);

  /// What watching a video earns.
  static const adFreeReward = Duration(hours: 24);
}
