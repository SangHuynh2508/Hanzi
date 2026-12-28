import 'package:doanmonhoc_hanzi/presentation/screens/settings/settings_screen.dart';
import 'package:doanmonhoc_hanzi/presentation/widgets/skeleton_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// The flip card has its own test in widgets/flip_card_test.dart.
void main() {
  double opacityOver(WidgetTester tester, Type screen) => tester
      .widget<FadeTransition>(
        find
            .ancestor(
              of: find.byType(screen),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  void noAnimations(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  testAppWidgets('a pushed screen fades in', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(opacityOver(tester, SettingsScreen), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacityOver(tester, SettingsScreen), 1);
  });

  testAppWidgets('no animations: the screen is there at once', (tester) async {
    noAnimations(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pump();
    await tester.pump();
    expect(opacityOver(tester, SettingsScreen), 1);
  });

  testWidgets('skeleton pulses, unless animations are off', (tester) async {
    Future<bool> moves() async {
      await tester.pumpWidget(const MaterialApp(home: SkeletonList()));
      await tester.pump(const Duration(milliseconds: 100));
      final before = opacityOver(tester, ListView);
      await tester.pump(const Duration(milliseconds: 300));
      return opacityOver(tester, ListView) != before;
    }

    expect(await moves(), isTrue);
    await tester.pumpWidget(const SizedBox());
    noAnimations(tester);
    expect(await moves(), isFalse);
  });
}
