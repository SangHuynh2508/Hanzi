import 'dart:async';

import 'package:doanmonhoc_hanzi/app.dart';
import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/db/dictionary_database.dart';
import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:drift/native.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:doanmonhoc_hanzi/presentation/screens/auth/login_screen.dart';
import 'helpers/test_app.dart';

void main() {
  testAppWidgets('splash shows copy progress, then opens Trang chủ', (
    tester,
  ) async {
    final release = Completer<void>();
    late void Function(double) report;
    final db = DictionaryDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    // Not closed: see testApp() in helpers/test_app.dart.
    final app = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      HanziApp(
        openAppDatabase: () => app,
        authRepository: AuthRepository(
          MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'test-user', email: 'ly@example.com'),
          ),
        ),
        openDictionary: (onProgress) async {
          report = onProgress;
          await release.future;
          return db;
        },
      ),
    );

    report(0.5);
    await tester.pump();
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.5);
    expect(find.text('Trang chủ'), findsNothing);

    report(1.0);
    release.complete();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Hanzi'), findsOneWidget);
  });

  testAppWidgets('a failed dictionary copy can be retried', (tester) async {
    final db = DictionaryDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    var tries = 0;
    await tester.pumpWidget(
      HanziApp(
        openAppDatabase: () => AppDatabase(NativeDatabase.memory()),
        authRepository: AuthRepository(MockFirebaseAuth()),
        openDictionary: (_) async =>
            ++tries == 1 ? throw Exception('disk full') : db,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Không mở được từ điển'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
