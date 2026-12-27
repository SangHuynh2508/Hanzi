import 'package:doanmonhoc_hanzi/data/db/dictionary_database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/sample_dictionary.dart';
import '../../helpers/test_app.dart';

void main() {
  late DictionaryDatabase db;
  setUp(() async => db = await openSampleDictionary());
  tearDown(() => db.close());

  testAppWidgets('no decks: Trang chủ points to adding one', (tester) async {
    await tester.pumpWidget(testApp(db));
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.textContaining('Chưa có bộ từ nào'), findsOneWidget);

    await tester.tap(find.text('Thêm bộ từ'));
    await tester.pumpAndSettle();
    expect(find.text('Lọc bộ từ'), findsOneWidget); // on the Bộ từ tab
  });

  testAppWidgets('Trang chủ counts today\'s cards and lists decks', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bộ từ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo bộ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HSK 1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Trang chủ'));
    await tester.pumpAndSettle();
    expect(
      // 20 new cards, capped at newPerDay = 10.
      find.textContaining('10 từ mới hôm nay', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('20 đến hạn'), findsOneWidget); // mục lục

    await tester.tap(find.text('HSK 1'));
    await tester.pumpAndSettle();
    expect(find.text('20 thẻ · 20 đến hạn'), findsOneWidget); // chi tiết bộ
  });
}
