import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/repositories/auth_repository.dart';
import 'package:doanmonhoc_hanzi/data/models/sync_status.dart';
import 'package:doanmonhoc_hanzi/data/repositories/sync_repository.dart';
import 'package:doanmonhoc_hanzi/data/services/connectivity_service.dart';
import 'package:doanmonhoc_hanzi/presentation/state/sync/sync_cubit.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _SyncRepositoryMock extends Mock implements SyncRepository {}

class _AuthRepositoryMock extends Mock implements AuthRepository {}

class _ConnectivityMock extends Mock implements Connectivity {}

void main() {
  late AppDatabase db;
  late _SyncRepositoryMock repository;
  late _AuthRepositoryMock auth;
  late _ConnectivityMock connectivity;
  late StreamController<String?> uids;
  late StreamController<List<ConnectivityResult>> connections;
  late StreamController<SyncStatus> statuses;
  late StreamController<int> pending;
  late SyncCubit cubit;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.customSelect('SELECT 1').get();
    repository = _SyncRepositoryMock();
    auth = _AuthRepositoryMock();
    connectivity = _ConnectivityMock();
    uids = StreamController<String?>.broadcast();
    connections = StreamController<List<ConnectivityResult>>.broadcast();
    statuses = StreamController<SyncStatus>.broadcast();
    pending = StreamController<int>.broadcast();
    when(() => auth.watchUid()).thenAnswer((_) => uids.stream);
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);
    when(() => connectivity.onConnectivityChanged)
        .thenAnswer((_) => connections.stream);
    when(() => repository.watchStatus()).thenAnswer((_) => statuses.stream);
    when(() => repository.watchPendingCount())
        .thenAnswer((_) => pending.stream);
    when(() => repository.syncNow()).thenAnswer((_) async {});
    when(() => repository.waitUntilIdle()).thenAnswer((_) async {});
    when(() => repository.pendingCount()).thenAnswer((_) async => 0);
    when(() => repository.clearLocalUserData())
        .thenAnswer((_) => db.clearUserData());
    when(() => auth.signOut()).thenAnswer((_) async {});
    cubit = SyncCubit(
      repository: repository,
      authRepository: auth,
      connectivity: ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => true,
      ),
    );
  });

  tearDown(() async {
    await cubit.close();
    await statuses.close();
    await pending.close();
    await uids.close();
    await connections.close();
    await db.close();
  });

  Future<void> signIn() async {
    uids.add('user-a');
    await Future<void>.delayed(Duration.zero);
  }

  test('opens sync after a signed-in user is restored', () async {
    await signIn();

    verify(() => repository.syncNow()).called(1);
  });

  test(
    'resume, restored Internet, review completion and manual sync trigger',
    () async {
      await signIn();
      await cubit.onResume();
      connections.add([ConnectivityResult.wifi]);
      await Future<void>.delayed(Duration.zero);
      await cubit.onReviewCompleted();
      await cubit.syncNow();

      verify(() => repository.syncNow()).called(5);
    },
  );

  test('service status updates the visible sync state', () async {
    await signIn();
    statuses.add(SyncStatus.offline);
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.status, SyncStatus.offline);
    expect(cubit.state.statusLabel, 'Không có kết nối mạng');
  });

  test('a change after a finished sync is shown as not synced', () async {
    await signIn();
    statuses.add(SyncStatus.ok);
    pending.add(0);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.statusLabel, 'Đã đồng bộ');

    // One answered card, session left before the summary: no sync ran.
    pending.add(2);
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.pendingCount, 2);
    expect(cubit.state.isSynced, isFalse);
    expect(cubit.state.statusLabel, 'Chưa đồng bộ');
  });

  test(
    'logout with no pending data clears local user rows and signs out',
    () async {
      await _insertDeck(db);
      await (db.update(db.settings)..where((row) => row.id.equals(1))).write(
        const SettingsCompanion(
          desiredRetention: Value(0.94),
          newPerDay: Value(33),
          reminderMinutes: Value(480),
          themeMode: Value('dark'),
          dirty: Value(true),
        ),
      );
      await signIn();
      expect(await cubit.prepareSignOut(), 0);

      expect(await cubit.confirmSignOut(), isTrue);

      expect(await db.select(db.decks).get(), isEmpty);
      final settings = await db.select(db.settings).getSingle();
      expect(settings.desiredRetention, 0.9);
      expect(settings.newPerDay, 10);
      expect(settings.reminderMinutes, isNull);
      expect(settings.themeMode, 'system');
      expect(settings.dirty, isFalse);
      verify(() => auth.signOut()).called(1);
    },
  );

  test(
    'tries online sync before deciding whether logout has pending data',
    () async {
      var synced = false;
      when(() => repository.syncNow()).thenAnswer((_) async {
        synced = true;
      });
      when(() => repository.pendingCount())
          .thenAnswer((_) async => synced ? 0 : 1);
      await signIn();
      synced = false;
      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);

      expect(await cubit.prepareSignOut(), 0);

      verify(() => repository.syncNow()).called(2);
      expect(await cubit.confirmSignOut(), isTrue);
    },
  );

  test(
    'pending offline logout can be cancelled without deleting data',
    () async {
      await _insertDeck(db);
      when(() => repository.pendingCount()).thenAnswer((_) async => 1);
      await signIn();
      expect(await cubit.prepareSignOut(), 1);

      cubit.cancelSignOut();

      expect(await db.select(db.decks).get(), hasLength(1));
      verifyNever(() => auth.signOut());
    },
  );

  test(
    'pending offline data is discarded only after explicit confirmation',
    () async {
      await _insertDeck(db);
      when(() => repository.pendingCount()).thenAnswer((_) async => 1);
      await signIn();
      await cubit.prepareSignOut();

      expect(await cubit.confirmSignOut(discardPending: false), isFalse);
      expect(await db.select(db.decks).get(), hasLength(1));
      expect(await cubit.confirmSignOut(discardPending: true), isTrue);

      expect(await db.select(db.decks).get(), isEmpty);
      verify(() => auth.signOut()).called(1);
    },
  );

  test(
    'switching accounts waits and clears the old local account data',
    () async {
      await _insertDeck(db);
      await signIn();
      uids.add('user-b');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(await db.select(db.decks).get(), isEmpty);
      verify(() => repository.waitUntilIdle()).called(1);
    },
  );

  test('sync works again after signing out and back in', () async {
    await signIn();
    await cubit.prepareSignOut();
    // Firebase may report the sign-out only after signOut() has returned.
    expect(await cubit.confirmSignOut(), isTrue);
    uids.add(null);
    await Future<void>.delayed(Duration.zero);
    clearInteractions(repository);

    await signIn();

    verify(() => repository.syncNow()).called(1);
  });

  test('close cancels authentication and connectivity listeners', () async {
    await signIn();
    await cubit.close();

    expect(uids.hasListener, isFalse);
    expect(connections.hasListener, isFalse);
  });
}

Future<void> _insertDeck(AppDatabase db) => db
    .into(db.decks)
    .insert(
      DecksCompanion.insert(
        id: 'deck-1',
        name: 'Deck',
        createdAt: DateTime.utc(2026, 11, 22),
        updatedAt: DateTime.utc(2026, 11, 22),
        dirty: const Value(false),
      ),
    );
