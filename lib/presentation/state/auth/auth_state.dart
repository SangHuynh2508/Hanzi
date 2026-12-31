import 'package:equatable/equatable.dart';

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.uid,
    this.isSubmitting = false,
    this.errorMessage,
    this.noticeMessage,
  });

  const AuthState.initial() : this();

  final AuthStatus status;
  final String? uid;
  final bool isSubmitting;
  final String? errorMessage;
  final String? noticeMessage;

  bool get isResolved => status != AuthStatus.unknown;
  bool get isSignedIn => status == AuthStatus.authenticated;

  AuthState copyWith({
    AuthStatus? status,
    String? uid,
    bool? isSubmitting,
    String? errorMessage,
    String? noticeMessage,
    bool clearUid = false,
    bool clearError = false,
    bool clearNotice = false,
  }) => AuthState(
    status: status ?? this.status,
    uid: clearUid ? null : uid ?? this.uid,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    noticeMessage: clearNotice ? null : noticeMessage ?? this.noticeMessage,
  );

  @override
  List<Object?> get props => [
    status,
    uid,
    isSubmitting,
    errorMessage,
    noticeMessage,
  ];
}
