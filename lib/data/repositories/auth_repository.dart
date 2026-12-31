import 'package:firebase_auth/firebase_auth.dart';

/// User-facing authentication error with a safe Vietnamese message.
class AuthFailure implements Exception {
  const AuthFailure(this.messageVi);

  final String messageVi;

  @override
  String toString() => messageVi;
}

/// Firebase email/password authentication boundary.
class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;

  /// Exposed for the app's uid-scoped Firestore service construction.
  FirebaseAuth get firebaseAuth => _auth;

  Stream<String?> watchUid() async* {
    yield _auth.currentUser?.uid;
    yield* _auth.authStateChanges().map((user) => user?.uid).distinct();
  }

  Future<void> signIn(String email, String password) async {
    final normalizedEmail = _validatedEmail(email);
    _validatedPassword(password);
    try {
      await _auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(
        _messageFor(error.code, firstSignIn: _auth.currentUser == null),
      );
    } catch (_) {
      throw const AuthFailure('Không thể đăng nhập lúc này. Hãy thử lại.');
    }
  }

  Future<void> register(String email, String password) async {
    final normalizedEmail = _validatedEmail(email);
    _validatedPassword(password);
    try {
      await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error.code));
    } catch (_) {
      throw const AuthFailure('Không thể tạo tài khoản lúc này. Hãy thử lại.');
    }
  }

  Future<void> sendReset(String email) async {
    final normalizedEmail = _validatedEmail(email);
    try {
      await _auth.sendPasswordResetEmail(email: normalizedEmail);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error.code, passwordReset: true));
    } catch (_) {
      throw const AuthFailure(
        'Không gửi được email đặt lại mật khẩu. Hãy thử lại.',
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error.code));
    } catch (_) {
      throw const AuthFailure('Không thể đăng xuất lúc này. Hãy thử lại.');
    }
  }

  static String _validatedEmail(String value) {
    final email = value.trim();
    final valid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
    if (!valid) throw const AuthFailure('Email không hợp lệ.');
    return email;
  }

  static void _validatedPassword(String password) {
    if (password.length < 6) {
      throw const AuthFailure('Mật khẩu cần có ít nhất 6 ký tự.');
    }
  }

  static String _messageFor(
    String code, {
    bool firstSignIn = false,
    bool passwordReset = false,
  }) => switch (code) {
    'invalid-email' => 'Email không hợp lệ.',
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'Email hoặc mật khẩu không chính xác.',
    'email-already-in-use' => 'Email này đã được đăng ký.',
    'weak-password' => 'Mật khẩu cần có ít nhất 6 ký tự.',
    'too-many-requests' => 'Bạn đã thử quá nhiều lần. Hãy thử lại sau.',
    'network-request-failed' when firstSignIn =>
      'Cần kết nối mạng để đăng nhập lần đầu',
    'network-request-failed' when passwordReset =>
      'Không gửi được email đặt lại mật khẩu. Kiểm tra kết nối rồi thử lại.',
    'network-request-failed' => 'Không có mạng. Kiểm tra kết nối rồi thử lại.',
    'operation-not-allowed' =>
      'Đăng nhập bằng email chưa được bật cho ứng dụng này.',
    _ => 'Có lỗi xác thực. Hãy thử lại sau.',
  };
}
