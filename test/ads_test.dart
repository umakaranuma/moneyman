import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/services/interstitial_pacer.dart';
import 'package:money_man/services/mobile_ads_config.dart';

void main() {
  group('Full-screen ad pacing', () {
    late DateTime time;
    InterstitialPacer pacer({int tasks = 0}) => InterstitialPacer(
      tasksPerAd: 3,
      minGap: const Duration(minutes: 3),
      tasks: tasks,
      now: () => time,
    );

    setUp(() => time = DateTime(2026, 12, 4, 10));

    test('is due only after the third finished task', () {
      final p = pacer();
      p.completed();
      p.completed();
      expect(p.isDue, isFalse);
      p.completed();
      expect(p.isDue, isTrue);
    });

    test('a major task counts as a whole round', () {
      final p = pacer()..completed(major: true);
      expect(p.isDue, isTrue);
    });

    test('waits for the minimum gap after an ad', () {
      final p = pacer()..completed(major: true);
      p.shown();
      expect(p.tasks, 0);

      p.completed(major: true);
      time = time.add(const Duration(minutes: 2, seconds: 59));
      expect(p.isDue, isFalse);
      time = time.add(const Duration(seconds: 1));
      expect(p.isDue, isTrue);
    });

    test('stays due, without piling up, while no ad could be shown', () {
      final p = pacer(tasks: 2);
      for (var i = 0; i < 10; i++) {
        p.completed();
      }
      expect(p.tasks, 3);
      expect(p.isDue, isTrue);
    });
  });

  test('builds that are not released use only Google test ad units', () {
    for (final id in [
      MobileAdsConfig.bannerAdUnitId,
      MobileAdsConfig.interstitialAdUnitId,
      MobileAdsConfig.rewardedAdUnitId,
    ]) {
      expect(id, startsWith('ca-app-pub-3940256099942544/'));
    }
  });
}
