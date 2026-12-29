import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:doanmonhoc_hanzi/core/router/app_router.dart';
import 'package:doanmonhoc_hanzi/presentation/state/auth/auth_cubit.dart';
import 'package:doanmonhoc_hanzi/presentation/state/auth/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late AuthRepository repository;

  setUp(() {
    repository = _MockAuthRepository();
    when(() => repository.watchUid()).thenAnswer((_) => const Stream.empty());
    when(() => repository.signIn(any(), any())).thenAnswer((_) async {});
    when(() => repository.register(any(), any())).thenAnswer((_) async {});
    when(() => repository.sendReset(any())).thenAnswer((_) async {});
    when(() => repository.signOut()).thenAnswer((_) async {});
  });

  blocTest<AuthCubit, AuthState>(
    'signIn reports loading and completes successfully',
    build: () => AuthCubit(repository),
    act: (cubit) => cubit.signIn('ly@example.com', 'secret1'),
    expect: () => [
      const AuthState.initial().copyWith(isSubmitting: true),
      const AuthState.initial(),
    ],
    verify: (_) =>
        verify(() => repository.signIn('ly@example.com', 'secret1')).called(1),
  );

  blocTest<AuthCubit, AuthState>(
    'register surfaces AuthFailure in Vietnamese',
    setUp: () {
      when(() => repository.register(any(), any()))
          .thenThrow(const AuthFailure('Email này đã được đăng ký.'));
    },
    build: () => AuthCubit(repository),
    act: (cubit) => cubit.register('ly@example.com', 'secret1'),
    expect: () => [
      const AuthState.initial().copyWith(isSubmitting: true),
      const AuthState.initial().copyWith(
        errorMessage: 'Email này đã được đăng ký.',
      ),
    ],
  );

  blocTest<AuthCubit, AuthState>(
    'sendReset exposes a success message',
    build: () => AuthCubit(repository),
    act: (cubit) => cubit.sendReset('ly@example.com'),
    expect: () => [
      const AuthState.initial().copyWith(isSubmitting: true),
      const AuthState.initial().copyWith(
        noticeMessage:
            'Nếu email đã đăng ký, bạn sẽ nhận được thư đặt lại mật khẩu.',
      ),
    ],
  );

  test(
    'auth stream updates the signed-in state and signOut delegates',
    () async {
      final controller = StreamController<String?>.broadcast();
      when(() => repository.watchUid()).thenAnswer((_) => controller.stream);
      final cubit = AuthCubit(repository);
      addTearDown(() async {
        await cubit.close();
        await controller.close();
      });

      controller.add('ly-user');
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.uid, 'ly-user');
      expect(cubit.state.isResolved, isTrue);

      await cubit.signOut();
      verify(() => repository.signOut()).called(1);
    },
  );

  test(
    'router redirect policy protects app routes and returns after login',
    () {
      expect(
        authRedirect(status: AuthStatus.unauthenticated, location: '/home'),
        '/login',
      );
      expect(
        authRedirect(status: AuthStatus.unauthenticated, location: '/login'),
        isNull,
      );
      expect(
        authRedirect(status: AuthStatus.authenticated, location: '/login'),
        '/home',
      );
      expect(
        authRedirect(status: AuthStatus.unknown, location: '/home'),
        '/auth-loading',
      );
    },
  );
}
