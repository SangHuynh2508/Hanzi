import 'package:doanmonhoc_hanzi/core/theme/app_theme.dart';
import 'package:doanmonhoc_hanzi/data/models/stats_snapshot.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/stats/stats_screen.dart';
import 'package:doanmonhoc_hanzi/presentation/widgets/charts/forecast_chart.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  testAppWidgets('new user: each chart says what is missing', (tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thống kê'));
    await tester.pumpAndSettle();
    expect(find.text('0 ngày liên tiếp'), findsOneWidget);
    expect(find.textContaining('Chưa có từ nào'), findsOneWidget);
    expect(find.textContaining('Chưa có thẻ nào đến hạn'), findsOneWidget);
    expect(find.textContaining('lần thứ hai'), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
  });

  final data = StatsSnapshot(
    wordsByHsk: const {1: 150, 4: 599, 6: 2500, null: 3},
    streak: 12,
    forecast: List.generate(30, (i) => i.isEven ? 137 - i : 0),
    forgettingCurve: const [
      (bucketDays: 0, actual: 1, predicted: 0.98, n: 40),
      (bucketDays: 3, actual: 0.8, predicted: 0.9, n: 10),
      (bucketDays: 31, actual: 0, predicted: 0.85, n: 1),
    ],
  );

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('charts fit a 320 wide screen, ${theme.brightness}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(320, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: StatsView(data)),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BarChart), findsNWidgets(2));
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('12 ngày liên tiếp'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('HSK 4: 599 từ')), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('3–4 ngày: thực tế 80%, dự đoán 90%')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  }

  test('axis steps are whole and at most 4', () {
    expect([0, 1, 4, 5, 9, 20, 21, 137, 2500].map(niceStep), [
      1,
      1,
      1,
      2,
      5,
      5,
      10,
      50,
      1000,
    ]);
  });
}
