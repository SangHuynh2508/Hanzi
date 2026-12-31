import '../db/app_database.dart';
import '../remote/sync_service.dart';

/// Small presentation-facing boundary for sync state and account cleanup.
class SyncRepository {
  const SyncRepository({required this.service, required this.database});

  final SyncService service;
  final AppDatabase database;

  Stream<SyncStatus> watchStatus() => service.watchStatus();
  Future<void> syncNow() => service.syncNow();
  Future<void> waitUntilIdle() => service.waitUntilIdle();
  Future<int> pendingCount() => service.pendingCount();
  Stream<int> watchPendingCount() => service.watchPendingCount();
  Future<void> clearLocalUserData() => database.clearUserData();
}
