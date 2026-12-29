import 'package:doanmonhoc_hanzi/core/router/app_router.dart';
import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/auth/forgot_password_screen.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/auth/login_screen.dart';
import 'package:doanmonhoc_hanzi/presentation/screens/auth/register_screen.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/sample_dictionary.dart';
import '../../helpers/test_app.dart';

void main() {
  testAppWidgets('login validates locally and opens registration', (
    tester,
  ) async {
    final dictionary = await openSampleDictionary();
    addTearDown(dictionary.close);
    await tester.pumpWidget(
      testAppWithAuth(
        dictionary: dictionary,
        authRepository: AuthRepository(MockFirebaseAuth()),
        initialLocation: AppRoutes.login,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Nhập email hợp lệ.'), findsOneWidget);

    await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testAppWidgets('register signs in and router opens home', (tester) async {
    final dictionary = await openSampleDictionary();
    addTearDown(dictionary.close);
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'new-user', email: 'ly@example.com'),
    );
    await tester.pumpWidget(
      testAppWithAuth(
        dictionary: dictionary,
        authRepository: AuthRepository(auth),
        initialLocation: AppRoutes.register,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('register-email')),
      'ly@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'secret1',
    );
    await tester.enterText(
      find.byKey(const Key('register-confirm-password')),
      'secret1',
    );
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.text('Hôm nay'), findsOneWidget);
  });

  testAppWidgets('login signs in and router opens home', (tester) async {
    final dictionary = await openSampleDictionary();
    addTearDown(dictionary.close);
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'known-user', email: 'ly@example.com'),
    );
    await tester.pumpWidget(
      testAppWithAuth(
        dictionary: dictionary,
        authRepository: AuthRepository(auth),
        initialLocation: AppRoutes.login,
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-email')),
      'ly@example.com',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'secret1');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('Hôm nay'), findsOneWidget);
  });

  testAppWidgets('logout redirects to login', (tester) async {
    final dictionary = await openSampleDictionary();
    addTearDown(dictionary.close);
    final auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'known-user', email: 'ly@example.com'),
    );
    await tester.pumpWidget(
      testAppWithAuth(
        dictionary: dictionary,
        authRepository: AuthRepository(auth),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay'), findsOneWidget);

    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    final logoutButton = find.text('Đăng xuất');
    await tester.ensureVisible(logoutButton);
    await tester.pumpAndSettle();
    await tester.tap(logoutButton);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testAppWidgets('forgot password sends reset email and shows confirmation', (
    tester,
  ) async {
    final dictionary = await openSampleDictionary();
    addTearDown(dictionary.close);
    final auth = MockFirebaseAuth();
    await tester.pumpWidget(
      testAppWithAuth(
        dictionary: dictionary,
        authRepository: AuthRepository(auth),
        initialLocation: AppRoutes.forgotPassword,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('reset-email')),
      'ly@example.com',
    );
    await tester.tap(find.text('Gửi email đặt lại mật khẩu'));
    await tester.pumpAndSettle();
    expect(
      find.text('Nếu email đã đăng ký, bạn sẽ nhận được thư đặt lại mật khẩu.'),
      findsOneWidget,
    );
  });
}
