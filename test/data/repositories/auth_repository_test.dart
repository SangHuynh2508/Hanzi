import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestFirebaseAuth extends MockFirebaseAuth {
  _TestFirebaseAuth({
    this.signInError,
    this.registerError,
    this.resetError,
    super.signedIn = false,
    super.mockUser,
  });

  final FirebaseAuthException? signInError;
  final FirebaseAuthException? registerError;
  final FirebaseAuthException? resetError;
  int signInCalls = 0;
  int registerCalls = 0;
  int resetCalls = 0;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (signInError case final error?) throw error;
    return super.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    registerCalls++;
    if (registerError case final error?) throw error;
    return super.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    resetCalls++;
    if (resetError case final error?) throw error;
  }
}

void main() {
  group('AuthRepository validation', () {
    test('rejects an invalid email before calling Firebase', () async {
      final auth = _TestFirebaseAuth();
      final repository = AuthRepository(auth);

      await expectLater(
        repository.signIn('not-an-email', 'secret1'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.messageVi,
            'messageVi',
            'Email không hợp lệ.',
          ),
        ),
      );
      expect(auth.signInCalls, 0);
    });

    test(
      'rejects a password shorter than six characters before Firebase',
      () async {
        final auth = _TestFirebaseAuth();
        final repository = AuthRepository(auth);

        await expectLater(
          repository.register('ly@example.com', '12345'),
          throwsA(isA<AuthFailure>()),
        );
        expect(auth.registerCalls, 0);
      },
    );

    test('trims email and exposes the Firebase UID stream', () async {
      final auth = _TestFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'user-1', email: 'ly@example.com'),
      );
      final repository = AuthRepository(auth);

      await repository.signIn(' ly@example.com ', 'secret1');
      expect(auth.currentUser?.email, 'ly@example.com');
      expect(await repository.watchUid().first, auth.currentUser?.uid);
    });
  });

  group('AuthRepository Firebase errors', () {
    final cases = <String, String>{
      'invalid-email': 'Email không hợp lệ.',
      'invalid-credential': 'Email hoặc mật khẩu không chính xác.',
      'wrong-password': 'Email hoặc mật khẩu không chính xác.',
      'user-not-found': 'Email hoặc mật khẩu không chính xác.',
      'email-already-in-use': 'Email này đã được đăng ký.',
      'weak-password': 'Mật khẩu cần có ít nhất 6 ký tự.',
      'too-many-requests': 'Bạn đã thử quá nhiều lần. Hãy thử lại sau.',
    };

    for (final entry in cases.entries) {
      test('maps ${entry.key} to Vietnamese', () async {
        final auth = _TestFirebaseAuth(
          signInError: FirebaseAuthException(code: entry.key),
        );
        final repository = AuthRepository(auth);

        await expectLater(
          repository.signIn('ly@example.com', 'secret1'),
          throwsA(
            isA<AuthFailure>().having(
              (failure) => failure.messageVi,
              'messageVi',
              entry.value,
            ),
          ),
        );
      });
    }

    test('maps registration conflicts and weak passwords', () async {
      for (final entry in {
        'email-already-in-use': 'Email này đã được đăng ký.',
        'weak-password': 'Mật khẩu cần có ít nhất 6 ký tự.',
      }.entries) {
        final auth = _TestFirebaseAuth(
          registerError: FirebaseAuthException(code: entry.key),
        );

        await expectLater(
          AuthRepository(auth).register('ly@example.com', 'secret1'),
          throwsA(
            isA<AuthFailure>().having(
              (failure) => failure.messageVi,
              'messageVi',
              entry.value,
            ),
          ),
        );
      }
    });

    test('explains first-login network requirement', () async {
      final auth = _TestFirebaseAuth(
        signInError: FirebaseAuthException(code: 'network-request-failed'),
      );

      await expectLater(
        AuthRepository(auth).signIn('ly@example.com', 'secret1'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.messageVi,
            'messageVi',
            'Cần kết nối mạng để đăng nhập lần đầu',
          ),
        ),
      );
    });

    test(
      'maps reset-email failures without showing credentials wording',
      () async {
        final auth = _TestFirebaseAuth(
          resetError: FirebaseAuthException(code: 'network-request-failed'),
        );

        await expectLater(
          AuthRepository(auth).sendReset('ly@example.com'),
          throwsA(
            isA<AuthFailure>().having(
              (failure) => failure.messageVi,
              'messageVi',
              'Không gửi được email đặt lại mật khẩu. Kiểm tra kết nối rồi thử lại.',
            ),
          ),
        );
      },
    );
  });
}
