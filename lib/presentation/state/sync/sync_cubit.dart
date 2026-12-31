import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/sync_repository.dart';
import '../../../data/services/connectivity_service.dart';
import 'sync_state.dart';

/// Coordinates automatic triggers and the user-visible sync state.
class SyncCubit extends Cubit<SyncState> {
  SyncCubit({
    required this.repository,
    required this.authRepository,
    required this.connectivity,
  }) : super(const SyncState()) {
    final syncRepository = repository;
    if (syncRepository != null) {
      _statusSubscription = syncRepository.watchStatus().listen(_onStatus);
    } else {
      _statusSubscription = const Stream<SyncStatus>.empty().listen((_) {});
    }
    _authSubscription = authRepository.watchUid().listen(
      (uid) => unawaited(_onUid(uid)),
      onError: (_) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: SyncStatus.error,
              errorMessage: 'Không thể kiểm tra phiên đồng bộ.',
            ),
          );
        }
      },
    );
    _connectivitySubscription = connectivity.watchOnline().listen((online) {
      if (online && _uid != null) unawaited(syncNow());
    });
  }

  final SyncRepository? repository;
  final AuthRepository authRepository;
  final ConnectivityService connectivity;
  late final StreamSubscription<SyncStatus> _statusSubscription;
  late final StreamSubscription<String?> _authSubscription;
  late final StreamSubscription<bool> _connectivitySubscription;

  String? _uid;
  Future<void>? _syncTask;
  bool _logoutPromptOpen = false;
  bool _signingOut = false;

  void _onStatus(SyncStatus status) {
    if (isClosed) return;
    emit(state.copyWith(status: status, clearError: true));
    unawaited(_refreshPending());
  }

  Future<void> _refreshPending() async {
    final count = await repository?.pendingCount() ?? 0;
    if (!isClosed) emit(state.copyWith(pendingCount: count));
  }

  Future<void> _onUid(String? uid) async {
    final previous = _uid;
    if (previous == uid) return;
    if (previous != null) {
      _signingOut = true;
      await repository?.waitUntilIdle();
      await repository?.clearLocalUserData();
      _signingOut = false;
    }
    _uid = uid;
    if (!isClosed && uid != null && !_logoutPromptOpen) {
      await syncNow();
    }
  }

  /// Used by WidgetsBindingObserver when the app returns to the foreground.
  Future<void> onResume() => syncNow();

  /// Triggered when a review session reaches its summary screen.
  Future<void> onReviewCompleted() => syncNow();

  Future<void> syncNow() async {
    if (_uid == null ||
        _logoutPromptOpen ||
        _signingOut ||
        repository == null) {
      return;
    }
    final running = _syncTask;
    if (running != null) return running;
    final operation = _runSync();
    _syncTask = operation;
    await operation;
    if (identical(_syncTask, operation)) _syncTask = null;
  }

  Future<void> _runSync() async {
    try {
      await repository!.syncNow();
      await _refreshPending();
    } on Object catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: SyncStatus.error,
            errorMessage: 'Đồng bộ thất bại: $error',
          ),
        );
      }
    }
  }

  /// Attempts an online sync before sign-out and returns remaining dirty rows.
  Future<int> prepareSignOut() async {
    if (_uid != null && repository != null && await connectivity.isOnline()) {
      await syncNow();
    }
    _logoutPromptOpen = true;
    final pending = await repository?.pendingCount() ?? 0;
    if (!isClosed) emit(state.copyWith(pendingCount: pending));
    return pending;
  }

  void cancelSignOut() {
    _logoutPromptOpen = false;
  }

  /// Clears only account-owned local data, then signs out. Pending data is
  /// discarded only when the user explicitly passed [discardPending].
  Future<bool> confirmSignOut({bool discardPending = false}) async {
    _signingOut = true;
    if (!isClosed) emit(state.copyWith(isSigningOut: true));
    try {
      await repository?.waitUntilIdle();
      final pending = await repository?.pendingCount() ?? 0;
      if (pending > 0 && !discardPending) {
        _signingOut = false;
        _logoutPromptOpen = false;
        if (!isClosed) emit(state.copyWith(pendingCount: pending));
        return false;
      }
      await repository?.clearLocalUserData();
      await authRepository.signOut();
      _uid = null;
      _signingOut = false;
      _logoutPromptOpen = false;
      if (!isClosed) {
        emit(
          state.copyWith(
            pendingCount: 0,
            isSigningOut: false,
            clearError: true,
          ),
        );
      }
      return true;
    } on Object {
      _signingOut = false;
      _logoutPromptOpen = false;
      if (!isClosed) {
        emit(
          state.copyWith(
            isSigningOut: false,
            errorMessage: 'Không thể đăng xuất lúc này. Hãy thử lại.',
          ),
        );
      }
      return false;
    }
  }

  @override
  Future<void> close() async {
    await _statusSubscription.cancel();
    await _authSubscription.cancel();
    await _connectivitySubscription.cancel();
    await super.close();
  }
}
