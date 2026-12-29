import 'package:doanmonhoc_hanzi/app.dart';
import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/db/dictionary_database.dart';
import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/deck_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/dictionary_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:drift/native.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/review/modes/choice_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fixed_clock.dart';
import '../../helpers/sample_dictionary.dart';
import '../../helpers/test_app.dart';

void main() {
  late DictionaryDatabase dict;
  setUp(() async => dict = await openSampleDictionary());
  tearDown(() => dict.close());

  /// App whose only card is 学生, learned a month ago and due now.
  Future<HanziApp> appWithLearnedCard(WidgetTester tester) async {
    // Not closed: see testApp() in helpers/test_app.dart.
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      final past = FixedClock(
        DateTime.now().toUtc().subtract(const Duration(days: 30)),
      );
      final scheduler = SrsScheduler(desiredRetention: 0.9);
      final cards = CardRepository(db, scheduler: scheduler, clock: past);
      final decks = DeckRepository(
        db,
        cards: cards,
        dictionary: DictionaryRepository(dict),
        clock: past,
      );
      final deck = await decks.create('A', '');
      final entry = (await DictionaryRepository(dict).byId(1))!;
      final id = await cards.create(deck, CardDraft.fromEntry(entry));
      await ReviewRepository(
        db,
        scheduler: scheduler,
        clock: past,
      ).answer(id, 3, ReviewMode.flip, Duration.zero);
    });
    return HanziApp(
      openDictionary: (_) async => dict,
      openAppDatabase: () => db,
      authRepository: AuthRepository(
        MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'test-user', email: 'ly@example.com'),
        ),
      ),
    );
  }

  Future<void> startIn(WidgetTester tester, String mode) async {
    await tester.pumpWidget(await appWithLearnedCard(tester));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ôn ngay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(mode));
    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();
  }

  testAppWidgets('Gõ pinyin: xue2sheng1 is right', (tester) async {
    await startIn(tester, 'Gõ pinyin');
    expect(find.text('学生'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'xue2sheng1');
    await tester.tap(find.text('Kiểm tra'));
    await tester.pumpAndSettle();
    expect(find.text('Đúng'), findsOneWidget);
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();
    expect(find.textContaining('nhớ 1', findRichText: true), findsOneWidget);
  });

  testAppWidgets('Trắc nghiệm: picking the right meaning', (tester) async {
    await startIn(tester, 'Trắc nghiệm');
    expect(find.text('học sinh'), findsOneWidget); // one of 4 options
    await tester.tap(find.text('học sinh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();
    expect(find.textContaining('nhớ 1', findRichText: true), findsOneWidget);
  });

  testAppWidgets('Nghe: no voice shows pinyin; a wrong pick is forgotten', (
    tester,
  ) async {
    // A phone without a Chinese voice: setLanguage answers 0.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async => 0,
    );
    await startIn(tester, 'Nghe');
    expect(find.text('xué shēng'), findsOneWidget);
    final options = find.descendant(
      of: find.byType(AnswerOption),
      matching: find.byType(Text),
    );
    expect(options, findsNWidgets(4));
    final wrong = options.evaluate().firstWhere(
      (e) => (e.widget as Text).data != '学生',
    );
    await tester.tap(find.text((wrong.widget as Text).data!));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();
    expect(find.textContaining('quên 1', findRichText: true), findsOneWidget);
  });
}
