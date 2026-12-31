export '../../../data/models/sync_status.dart' show SyncStatus;

import 'package:equatable/equatable.dart';

import '../../../data/models/sync_status.dart';

class SyncState extends Equatable {
  const SyncState({
    this.status = SyncStatus.idle,
    this.pendingCount = 0,
    this.isSigningOut = false,
    this.errorMessage,
  });

  final SyncStatus status;
  final int pendingCount;
  final bool isSigningOut;
  final String? errorMessage;

  /// The last sync succeeded and nothing has changed since.
  bool get isSynced => status == SyncStatus.ok && pendingCount == 0;

  String get statusLabel => switch (status) {
    SyncStatus.idle => 'Sẵn sàng',
    SyncStatus.syncing => 'Đang đồng bộ',
    SyncStatus.ok => isSynced ? 'Đã đồng bộ' : 'Chưa đồng bộ',
    SyncStatus.offline => 'Không có kết nối mạng',
    SyncStatus.error => 'Đồng bộ thất bại',
  };

  SyncState copyWith({
    SyncStatus? status,
    int? pendingCount,
    bool? isSigningOut,
    String? errorMessage,
    bool clearError = false,
  }) => SyncState(
    status: status ?? this.status,
    pendingCount: pendingCount ?? this.pendingCount,
    isSigningOut: isSigningOut ?? this.isSigningOut,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );

  @override
  List<Object?> get props => [status, pendingCount, isSigningOut, errorMessage];
}
