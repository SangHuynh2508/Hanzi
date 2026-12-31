import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repository) : super(const AuthState.initial()) {
    _subscription = _repository.watchUid().listen(
      _onUid,
      onError: _onAuthStreamError,
    );
  }

  final AuthRepository _repository;
  late final StreamSubscription<String?> _subscription;

  void _onUid(String? uid) => emit(
    state.copyWith(
      status: uid == null
          ? AuthStatus.unauthenticated
          : AuthStatus.authenticated,
      uid: uid,
      clearUid: uid == null,
      clearError: true,
    ),
  );

  void _onAuthStreamError(Object _) => emit(
    state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUid: true,
      errorMessage: 'Không thể kiểm tra phiên đăng nhập. Hãy mở lại ứng dụng.',
    ),
  );

  Future<void> signIn(String email, String password) =>
      _run(() => _repository.signIn(email, password));

  Future<void> register(String email, String password) =>
      _run(() => _repository.register(email, password));

  Future<void> sendReset(String email) => _run(
    () => _repository.sendReset(email),
    successMessage:
        'Nếu email đã đăng ký, bạn sẽ nhận được thư đặt lại mật khẩu.',
  );

  Future<void> signOut() => _run(_repository.signOut);

  Future<void> _run(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    emit(
      state.copyWith(isSubmitting: true, clearError: true, clearNotice: true),
    );
    try {
      await action();
      emit(
        state.copyWith(
          isSubmitting: false,
          noticeMessage: successMessage,
          clearError: true,
          clearNotice: successMessage == null,
        ),
      );
    } on AuthFailure catch (error) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: error.messageVi,
          clearNotice: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: 'Có lỗi xảy ra. Hãy thử lại sau.',
          clearNotice: true,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    await super.close();
  }
}
