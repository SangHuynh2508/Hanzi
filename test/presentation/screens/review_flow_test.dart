import 'package:doanmonhoc_hanzi/data/db/dictionary_database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/sample_dictionary.dart';
import '../../helpers/test_app.dart';

void main() {
  late DictionaryDatabase db;
  setUp(() async => db = await openSampleDictionary());
  tearDown(() => db.close());

  testAppWidgets('Ôn ngay: flip, rate every card, summary, back home', (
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

    await tester.tap(find.text('Ôn ngay'));
    await tester.pumpAndSettle();
    expect(find.text('Kiểu ôn'), findsOneWidget);
    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();
    expect(find.text('còn 10'), findsOneWidget);

    for (var i = 0; i < 10; i++) {
      await tester.tap(find.text('Hiện đáp án'));
      await tester.pumpAndSettle();
      expect(find.text('Được'), findsOneWidget);
      await tester.tap(find.text(i == 0 ? 'Quên' : 'Được'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Xong phiên ôn'), findsOneWidget);
    expect(find.textContaining('nhớ 9', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Về Trang chủ'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Hôm nay đã ôn xong', findRichText: true),
      findsOneWidget,
    );
  });
}
