import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/settings/settings_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
  }

  testAppWidgets('picking Tối switches the whole app to dark', (tester) async {
    await openSettings(tester);
    ThemeMode? mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;
    expect(mode(), ThemeMode.system);
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    expect(mode(), ThemeMode.dark);
  });

  testAppWidgets('higher retention shortens the review intervals', (
    tester,
  ) async {
    await openSettings(tester);
    final scheduler = tester
        .element(find.byType(SettingsScreen))
        .read<SrsScheduler>();
    final now = DateTime.utc(2026, 11, 22);
    Duration easy() =>
        scheduler.previewInterval(scheduler.newCard(now), 4, now);
    final before = easy();
    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('95%'), findsOneWidget);
    expect(easy(), lessThan(before));
  });

  testAppWidgets('stepper changes new words per day', (tester) async {
    await openSettings(tester);
    expect(find.text('10'), findsOneWidget);
    await tester.tap(find.byTooltip('Thêm từ mới'));
    await tester.pumpAndSettle();
    expect(find.text('11'), findsOneWidget);
    await tester.tap(find.byTooltip('Bớt từ mới'));
    await tester.tap(find.byTooltip('Bớt từ mới'));
    await tester.pumpAndSettle();
    expect(find.text('9'), findsOneWidget);
  });

  testAppWidgets('sync action and status are shown in settings', (
    tester,
  ) async {
    await openSettings(tester);
    expect(find.text('Đồng bộ ngay'), findsOneWidget);
    expect(find.text('Sẵn sàng'), findsOneWidget);
  });

  testAppWidgets('reminder: pick a time, then turn it off', (tester) async {
    await openSettings(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(find.text('Mỗi ngày lúc 20:00'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Đang tắt'), findsOneWidget);
  });

  testAppWidgets('licenses screen names the five data sources', (tester) async {
    await openSettings(tester);
    await tester.scrollUntilVisible(
      find.text('Nguồn dữ liệu và giấy phép'),
      200,
    );
    await tester.tap(find.text('Nguồn dữ liệu và giấy phép'));
    await tester.pumpAndSettle();
    for (final name in [
      'CVDICT',
      'CC-CEDICT',
      'Unihan',
      'Make Me a Hanzi',
      'complete-hsk-vocabulary',
    ]) {
      await tester.scrollUntilVisible(
        find.text(name),
        100,
        scrollable: find.byType(Scrollable).last,
      );
    }
  });
}
