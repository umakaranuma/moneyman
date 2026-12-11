import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:money_man/screens/onboarding_screen.dart';

void main() {
  // The theme reads its choice from the settings box; kept in memory here.
  setUp(() => Hive.openBox('settings', bytes: Uint8List(0)));
  tearDown(Hive.close);

  testWidgets('onboarding steps through the features to Get started', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

    expect(find.text('Track your money'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Private by design'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });
}
