import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:doanmonhoc_hanzi/core/utils/clock.dart';
import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/remote/sync_service.dart';
import 'package:doanmonhoc_hanzi/data/services/connectivity_service.dart';
import 'package:doanmonhoc_hanzi/data/srs/replay.dart';
import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:mocktail/mocktail.dart';

class _ConnectivityMock extends Mock implements Connectivity {}

void main() {
  late AppDatabase db;
  late FakeFirebaseFirestore firestore;
  late _ConnectivityMock connectivity;
  late SyncService sync;

  final created = DateTime.utc(2026, 11, 22, 10);
  final later = DateTime.utc(2026, 11, 22, 11);
  const uid = 'user-a';

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.customSelect('SELECT 1').get();
    firestore = FakeFirebaseFirestore();
    connectivity = _ConnectivityMock();
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
    sync = SyncService(
      database: db,
      firestore: firestore,
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid, email: 'ly@example.com'),
      ),
      connectivity: ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => true,
      ),
      clock: Clock(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'pushes dirty deck, card, review log and settings, then clears flags',
    () async {
      await _insertDeck(db, updatedAt: created);
      await _insertCard(db, updatedAt: created);
      await _insertLog(db, id: 'log-1', reviewedAt: created);
      await db
          .update(db.settings)
          .write(
            SettingsCompanion(
              desiredRetention: const Value(0.88),
              updatedAt: Value(created),
              dirty: const Value(true),
            ),
          );

      await sync.syncNow();

      expect(sync.status, SyncStatus.ok);
      expect(await sync.pendingCount(), 0);
      for (final path in [
        'decks/deck-1',
        'cards/card-1',
        'reviewLogs/log-1',
        'meta/settings',
      ]) {
        final data = (await firestore.doc('users/$uid/$path').get()).data();
        expect(data, isNotNull, reason: path);
        expect(data!['serverUpdatedAt'], isA<Timestamp>(), reason: path);
      }
    },
  );

  test('pending count follows local changes and drops after a sync', () async {
    final counts = <int>[];
    final subscription = sync.watchPendingCount().listen(counts.add);
    await pumpEventQueue();
    await _insertDeck(db, updatedAt: created);
    await pumpEventQueue();
    await _insertCard(db, updatedAt: created);
    await pumpEventQueue();
    await _insertLog(db, id: 'log-1', reviewedAt: created);
    await pumpEventQueue();
    expect(counts, [0, 1, 2, 3]);

    await sync.syncNow();
    await pumpEventQueue();

    expect(counts.last, 0);
    await subscription.cancel();
  });

  test(
    'pulls newer remote records and settings, preserving newer local rows',
    () async {
      await _insertDeck(db, name: 'local newer', updatedAt: later);
      await (db.update(db.decks)..where((row) => row.id.equals('deck-1')))
          .write(const DecksCompanion(dirty: Value(false)));
      await _insertCard(db, updatedAt: created);
      await _insertLog(db, id: 'same-log', reviewedAt: created);

      await _remoteDeck(firestore, updatedAt: created, name: 'remote older');
      await firestore.doc('users/$uid/cards/card-1').set({
        'id': 'card-1',
        'deckId': 'deck-1',
        'dictEntryId': null,
        'hanzi': '学生',
        'pinyin': 'xuésheng',
        'hanViet': 'HỌC SINH',
        'meaning': 'sinh viên',
        'example': '',
        'srsState': 1,
        'srsStep': null,
        'stability': null,
        'difficulty': null,
        'due': Timestamp.fromDate(later),
        'lastReview': null,
        'createdAt': Timestamp.fromDate(created),
        'updatedAt': Timestamp.fromDate(later),
        'deletedAt': Timestamp.fromDate(later),
        'serverUpdatedAt': Timestamp.fromDate(later),
      });
      await firestore
          .doc('users/$uid/reviewLogs/same-log')
          .set(_logData(created));
      await firestore.doc('users/$uid/reviewLogs/log-remote').set({
        ..._logData(later),
        'id': 'log-remote',
      });
      await firestore.doc('users/$uid/meta/settings').set({
        'desiredRetention': 0.91,
        'newPerDay': 21,
        'reminderMinutes': 420,
        'themeMode': 'dark',
        'updatedAt': Timestamp.fromDate(later),
        'serverUpdatedAt': Timestamp.fromDate(later),
      });

      await sync.syncNow();

      final deck = await db.select(db.decks).getSingle();
      expect(deck.name, 'local newer');
      expect(deck.dirty, isFalse);
      final card = await db.select(db.cards).getSingle();
      expect(card.deletedAt, later);
      expect(card.dirty, isFalse); // Replay and its follow-up push both worked.
      expect((await db.select(db.reviewLogs).get()).length, 2);
      final settings = await db.select(db.settings).getSingle();
      expect(settings.newPerDay, 21);
      expect(settings.reminderMinutes, 420);
      expect(settings.dirty, isFalse);
    },
  );

  test('offline reports offline and keeps dirty flags', () async {
    await _insertDeck(db, updatedAt: created);
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);

    await sync.syncNow();

    expect(sync.status, SyncStatus.offline);
    expect(await sync.pendingCount(), 1);
    expect((await db.select(db.decks).getSingle()).dirty, isTrue);
  });

  test('Firestore failures report error and preserve pending data', () async {
    await _insertDeck(db, updatedAt: created);
    final failed = SyncService(
      database: db,
      firestore: firestore,
      auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: uid)),
      connectivity: ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => true,
      ),
      requestExecutor: <T>(request, timeout) async =>
          throw StateError('Firestore failed'),
    );

    await failed.syncNow();

    expect(failed.status, SyncStatus.error);
    expect(await failed.pendingCount(), 1);
  });

  test('Firestore timeout reports offline and preserves dirty flags', () async {
    await _insertDeck(db, updatedAt: created);
    final timedOut = SyncService(
      database: db,
      firestore: firestore,
      auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: uid)),
      connectivity: ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => true,
      ),
      requestExecutor: <T>(request, timeout) async =>
          throw TimeoutException('Firestore timed out', timeout),
    );

    await timedOut.syncNow();

    expect(timedOut.status, SyncStatus.offline);
    expect(await timedOut.pendingCount(), 1);
  });

  test('push splits writes into Firestore batches of at most 500', () async {
    await db.batch((batch) {
      batch.insertAll(
        db.decks,
        List.generate(
          501,
          (i) => DecksCompanion.insert(
            id: 'deck-$i',
            name: 'Deck $i',
            createdAt: created,
            updatedAt: created,
          ),
        ),
      );
    });

    await sync.syncNow();

    expect(await sync.pendingCount(), 0);
    final docs = await firestore.collection('users/$uid/decks').get();
    expect(docs.docs, hasLength(501));
  });

  test('pulling a deck tombstone keeps its cards deleted', () async {
    await _insertDeck(db, updatedAt: created);
    await _insertCard(db, updatedAt: created);
    await (db.update(db.decks)..where((row) => row.id.equals('deck-1'))).write(
      const DecksCompanion(dirty: Value(false)),
    );
    await (db.update(db.cards)..where((row) => row.id.equals('card-1'))).write(
      const CardsCompanion(dirty: Value(false)),
    );
    await firestore.doc('users/$uid/decks/deck-1').set({
      'id': 'deck-1',
      'name': 'Deck',
      'description': '',
      'hskLevel': null,
      'createdAt': Timestamp.fromDate(created),
      'updatedAt': Timestamp.fromDate(later),
      'deletedAt': Timestamp.fromDate(later),
      'serverUpdatedAt': Timestamp.fromDate(later),
    });

    await sync.syncNow();

    final deck = await db.select(db.decks).getSingle();
    final card = await db.select(db.cards).getSingle();
    expect(deck.deletedAt, later);
    expect(card.deletedAt, later);
    expect(deck.dirty, isFalse);
    expect(card.dirty, isFalse);
  });

  test('Firestore rules deny anonymous and cross-user access', () async {
    const rules = '''
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{uid} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
      match /{document=**} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }
    }
    match /{document=**} { allow read, write: if false; }
  }
}
''';
    final auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: uid));
    final secured = FakeFirebaseFirestore(
      securityRules: rules,
      authObject: auth.authForFakeFirestore,
    );

    await secured.doc('users/$uid/decks/deck-1').set({'name': 'owned'});
    await expectLater(
      secured.doc('users/user-b/decks/deck-1').get(),
      throwsA(anything),
    );
    await expectLater(secured.doc('public/doc').get(), throwsA(anything));
  });

  test(
    'pulling new review logs replays the card from all local logs',
    () async {
      final scheduler = SrsScheduler(desiredRetention: 0.9);
      await _insertDeck(db, updatedAt: created);
      await _insertCard(db, updatedAt: created);
      await _insertLog(db, id: 'local-log', reviewedAt: created);
      await firestore.doc('users/$uid/reviewLogs/remote-log').set({
        'id': 'remote-log',
        'cardId': 'card-1',
        'rating': 4,
        'reviewedAt': Timestamp.fromDate(later),
        'durationMs': 850,
        'mode': 'choice',
        'retrievabilityBefore': 0.88,
        'serverUpdatedAt': Timestamp.fromDate(later),
      });
      final replaying = SyncService(
        database: db,
        firestore: firestore,
        auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: uid)),
        connectivity: ConnectivityService(
          connectivity: connectivity,
          internetProbe: () async => true,
        ),
      );

      await replaying.syncNow();

      final card = await db.select(db.cards).getSingle();
      final expected = replayLogs(scheduler, created, [
        (rating: 3, reviewedAt: created),
        (rating: 4, reviewedAt: later),
      ]);
      expect(card.srsState, expected.state);
      expect(card.srsStep, expected.step);
      expect(card.stability, expected.stability);
      expect(card.difficulty, expected.difficulty);
      expect(card.due, expected.due);
      expect(card.lastReview, expected.lastReview);
      expect(card.dirty, isFalse);
      expect((await db.select(db.reviewLogs).get()).length, 2);
      final remoteCard = (await firestore.doc('users/$uid/cards/card-1').get())
          .data()!;
      expect(remoteCard['srsState'], expected.state);
      expect(remoteCard['due'], Timestamp.fromDate(expected.due));
    },
  );

  test(
    'a local edit during a pending commit is preserved and uploaded',
    () async {
      await _insertDeck(db, updatedAt: created);
      final gate = Completer<void>();
      var paused = false;
      final blocked = SyncService(
        database: db,
        firestore: firestore,
        auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: uid)),
        connectivity: ConnectivityService(
          connectivity: connectivity,
          internetProbe: () async => true,
        ),
        requestExecutor: <T>(request, timeout) async {
          if (!paused) {
            paused = true;
            await gate.future;
          }
          return request().timeout(timeout);
        },
      );

      final running = blocked.syncNow();
      await Future<void>.delayed(Duration.zero);
      await (db.update(db.decks)..where((d) => d.id.equals('deck-1'))).write(
        DecksCompanion(
          name: const Value('edited while syncing'),
          updatedAt: Value(later),
          dirty: const Value(true),
        ),
      );
      gate.complete();
      await running;

      final deck = await db.select(db.decks).getSingle();
      expect(deck.name, 'edited while syncing');
      expect(deck.dirty, isFalse);
      final remote = (await firestore.doc('users/$uid/decks/deck-1').get())
          .data()!;
      expect(remote['name'], 'edited while syncing');
    },
  );

  test(
    'an auth change during sync never writes data under the next account',
    () async {
      await _insertDeck(db, updatedAt: created);
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid),
      );
      final gate = Completer<void>();
      final changing = SyncService(
        database: db,
        firestore: firestore,
        auth: auth,
        connectivity: ConnectivityService(
          connectivity: connectivity,
          internetProbe: () async => true,
        ),
        requestExecutor: <T>(request, timeout) async {
          await gate.future;
          return request().timeout(timeout);
        },
      );
      final running = changing.syncNow();
      await Future<void>.delayed(Duration.zero);
      await auth.signOut();
      gate.complete();
      await running;

      expect(changing.status, SyncStatus.error);
      expect(await changing.pendingCount(), 1);
      expect(
        (await firestore.collection('users/user-b/decks').get()).docs,
        isEmpty,
      );
    },
  );

  test('overlapping syncNow calls share one operation', () async {
    final gate = Completer<void>();
    var calls = 0;
    final blocked = SyncService(
      database: db,
      firestore: firestore,
      auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: uid)),
      connectivity: ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => true,
      ),
      requestExecutor: <T>(request, timeout) async {
        calls++;
        await gate.future;
        return request().timeout(timeout);
      },
    );
    final first = blocked.syncNow();
    final second = blocked.syncNow();
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await Future.wait<void>([first, second]);

    expect(calls, 4); // Three collection reads plus settings, one run only.
    expect(blocked.status, SyncStatus.ok);
  });
}

Future<void> _insertDeck(
  AppDatabase db, {
  String name = 'Deck',
  required DateTime updatedAt,
}) async {
  await db
      .into(db.decks)
      .insert(
        DecksCompanion.insert(
          id: 'deck-1',
          name: name,
          createdAt: updatedAt,
          updatedAt: updatedAt,
        ),
      );
}

Future<void> _insertCard(AppDatabase db, {required DateTime updatedAt}) async {
  await db
      .into(db.cards)
      .insert(
        CardsCompanion.insert(
          id: 'card-1',
          deckId: 'deck-1',
          hanzi: '学生',
          pinyin: 'xuésheng',
          hanViet: 'HỌC SINH',
          meaning: 'học sinh',
          srsState: 1,
          srsStep: const Value(null),
          stability: const Value(null),
          difficulty: const Value(null),
          due: updatedAt,
          lastReview: const Value(null),
          createdAt: updatedAt,
          updatedAt: updatedAt,
        ),
      );
}

Future<void> _insertLog(
  AppDatabase db, {
  required String id,
  required DateTime reviewedAt,
}) => db
    .into(db.reviewLogs)
    .insert(
      ReviewLogsCompanion.insert(
        id: id,
        cardId: 'card-1',
        rating: 3,
        reviewedAt: reviewedAt,
        durationMs: 1200,
        mode: 'flip',
        retrievabilityBefore: 0.9,
      ),
    );

Future<void> _remoteDeck(
  FakeFirebaseFirestore firestore, {
  required DateTime updatedAt,
  required String name,
}) => firestore.doc('users/user-a/decks/deck-1').set({
  'id': 'deck-1',
  'name': name,
  'description': '',
  'hskLevel': null,
  'createdAt': Timestamp.fromDate(updatedAt),
  'updatedAt': Timestamp.fromDate(updatedAt),
  'deletedAt': null,
  'serverUpdatedAt': Timestamp.fromDate(updatedAt),
});

Map<String, Object?> _logData(DateTime reviewedAt) => {
  'id': 'same-log',
  'cardId': 'card-1',
  'rating': 3,
  'reviewedAt': Timestamp.fromDate(reviewedAt),
  'durationMs': 1200,
  'mode': 'flip',
  'retrievabilityBefore': 0.9,
  'serverUpdatedAt': Timestamp.fromDate(reviewedAt),
};
