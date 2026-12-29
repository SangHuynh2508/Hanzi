import 'package:doanmonhoc_hanzi/app.dart';
import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/db/dictionary_database.dart';
import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/deck_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/dictionary_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/review/modes/choice_view.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fixed_clock.dart';
import '../helpers/sample_dictionary.dart';
import '../helpers/test_app.dart';

const _sizes = [Size(320, 640), Size(411, 891), Size(800, 1280)];
const _word = '马马虎虎';
const _deck = 'Từ vựng chuyên ngành công nghệ thông tin học kỳ hai';

/// Every screen on every size, light and dark, with awkward content: a four
/// character word, meanings of several lines, a long deck name. The test font
/// is about twice as wide as a real one, so this is stricter than a phone.
void main() {
  late DictionaryDatabase dict;
  setUp(() async {
    dict = await openSampleDictionary();
    await dict.customStatement(
      "UPDATE dict_entries SET meaning_vi = meaning_vi || "
      "'; qua loa, đại khái, tàm tạm, không kỹ lưỡng, làm cho xong chuyện'",
    );
    await dict.customStatement(
      "UPDATE dict_entries SET simplified = '$_word', "
      "han_viet = 'mã mã hổ hổ', pinyin = 'mǎ mǎ hū hū' WHERE id = 1",
    );
    // A phone without a Chinese voice, the listening screen with most text.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (_) async => 0,
        );
  });
  tearDown(() => dict.close());

  /// The app with one learned card, due now, in a deck with a long name.
  Future<void> open(WidgetTester tester, Size size, Brightness b) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = b;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // Not closed: see testApp() in helpers/test_app.dart.
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      final past = FixedClock(
        DateTime.now().toUtc().subtract(const Duration(days: 30)),
      );
      final scheduler = SrsScheduler(desiredRetention: 0.9);
      final dictionary = DictionaryRepository(dict);
      final cards = CardRepository(db, scheduler: scheduler, clock: past);
      final deck = await DeckRepository(
        db,
        cards: cards,
        dictionary: dictionary,
        clock: past,
      ).create(_deck, '');
      final id = await cards.create(
        deck,
        CardDraft.fromEntry((await dictionary.byId(1))!),
      );
      await ReviewRepository(
        db,
        scheduler: scheduler,
        clock: past,
      ).answer(id, 3, ReviewMode.flip, Duration.zero);
    });
    await tester.pumpWidget(
      HanziApp(
        openDictionary: (_) async => dict,
        openAppDatabase: () => db,
        authRepository: AuthRepository(
          MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'test-user', email: 'ly@example.com'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openAuth(
    WidgetTester tester,
    Size size,
    Brightness brightness,
    String route,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      HanziApp(
        openDictionary: (_) async => dict,
        openAppDatabase: () => AppDatabase(NativeDatabase.memory()),
        authRepository: AuthRepository(MockFirebaseAuth()),
        initialLocation: route,
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in _sizes) {
    for (final b in Brightness.values) {
      final on = '${size.width.toInt()}x${size.height.toInt()} ${b.name}';

      void fits(WidgetTester tester, String screen) {
        final e = tester.takeException();
        expect(e, isNull, reason: '$screen, $on');
      }

      Future<void> tap(WidgetTester tester, Finder f, String screen) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
        fits(tester, screen);
      }

      Future<void> review(WidgetTester tester, String mode) async {
        await open(tester, size, b);
        await tap(tester, find.text('Ôn ngay'), 'Kiểu ôn');
        await tap(tester, find.text(mode), 'Kiểu ôn');
        await tap(tester, find.text('Bắt đầu'), mode);
      }

      testAppWidgets('tabs and their screens, $on', (tester) async {
        await open(tester, size, b);
        fits(tester, 'Trang chủ');
        expect(Theme.of(tester.element(find.text('Hôm nay'))).brightness, b);

        await tap(tester, find.text('Bộ từ'), 'Bộ từ');
        await tap(tester, find.text('Tạo bộ'), 'Tạo bộ');
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tap(tester, find.text(_deck), 'Chi tiết bộ');
        await tap(tester, find.text(_word), 'Sửa thẻ');

        await tap(tester, find.text('Tra từ'), 'Tra từ');
        await tester.enterText(find.byType(TextField), 'xuesheng');
        await tester.pump(const Duration(milliseconds: 350)); // debounce
        await tester.pumpAndSettle();
        fits(tester, 'Kết quả tra');
        await tap(tester, find.text(_word), 'Chi tiết từ');

        await tap(tester, find.text('Thống kê'), 'Thống kê');
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
        fits(tester, 'Thống kê, cuối trang');

        await tap(tester, find.text('Trang chủ'), 'Trang chủ');
        await tap(tester, find.byTooltip('Cài đặt'), 'Cài đặt');
        await tester.scrollUntilVisible(
          find.text('Nguồn dữ liệu và giấy phép'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        fits(tester, 'Cài đặt, cuối trang');
        await tap(tester, find.text('Nguồn dữ liệu và giấy phép'), 'Giấy phép');
      });

      testAppWidgets('Lật thẻ, $on', (tester) async {
        await review(tester, 'Lật thẻ');
        final card = tester.getRect(find.text(_word));
        expect(card.left, greaterThanOrEqualTo(0));
        expect(card.right, lessThanOrEqualTo(size.width));
        await tap(tester, find.text('Hiện đáp án'), 'Lật thẻ, mặt sau');
        await tap(tester, find.text('Được'), 'Tổng kết');
      });

      for (final mode in ['Trắc nghiệm', 'Nghe']) {
        testAppWidgets('$mode, $on', (tester) async {
          await review(tester, mode);
          await tester.ensureVisible(find.byType(AnswerOption).last);
          await tap(tester, find.byType(AnswerOption).last, '$mode, đã chọn');
          await tap(tester, find.text('Tiếp'), 'Tổng kết');
        });
      }

      testAppWidgets('Gõ pinyin, $on', (tester) async {
        await review(tester, 'Gõ pinyin');
        // The keyboard takes about two fifths of a small phone.
        tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
        await tester.pumpAndSettle();
        fits(tester, 'Gõ pinyin, có bàn phím');
        await tester.enterText(find.byType(EditableText), 'sai');
        await tap(tester, find.text('Kiểm tra'), 'Gõ pinyin, đã chấm');
      });

      testAppWidgets('Đăng nhập responsive, $on', (tester) async {
        await openAuth(tester, size, b, '/login');
        expect(find.byKey(const Key('login-email')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testAppWidgets('Đăng ký responsive, $on', (tester) async {
        await openAuth(tester, size, b, '/register');
        expect(find.text('Tạo tài khoản'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testAppWidgets('Quên mật khẩu responsive, $on', (tester) async {
        await openAuth(tester, size, b, '/forgot-password');
        expect(find.text('Đặt lại mật khẩu'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
