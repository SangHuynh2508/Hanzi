import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/remote/sync_service.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:doanmonhoc_hanzi/data/services/connectivity_service.dart';
import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fixed_clock.dart';

class _ConnectivityMock extends Mock implements Connectivity {}

final _t0 = DateTime.utc(2026, 11, 1, 10);
DateTime _day(int n) => _t0.add(Duration(days: n));

/// One phone: its own database, the same account and the same Firestore.
class _Device {
  _Device(FakeFirebaseFirestore firestore) {
    final connectivity = _ConnectivityMock();
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
    sync = SyncService(
      database: db,
      firestore: firestore,
      auth: MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'u')),
      connectivity: ConnectivityService(
        connectivity: connectivity,
        internetProbe: () async => true,
      ),
      requestExecutor: <T>(request, _) async {
        final result = await request();
        if (result is QuerySnapshot) docsRead += result.docs.length;
        return result;
      },
    );
    addTearDown(db.close);
  }

  final db = AppDatabase(NativeDatabase.memory());
  late final SyncService sync;
  int docsRead = 0;

  Future<void> syncOk() async {
    await sync.syncNow();
    expect(sync.status, SyncStatus.ok);
    expect(await sync.pendingCount(), 0);
  }

  Future<void> addCards(int count) async {
    await db
        .into(db.decks)
        .insert(
          DecksCompanion.insert(
            id: 'd',
            name: 'Deck',
            createdAt: _t0,
            updatedAt: _t0,
          ),
        );
    await db.batch(
      (b) => b.insertAll(db.cards, [
        for (var i = 0; i < count; i++)
          CardsCompanion.insert(
            id: 'c$i',
            deckId: 'd',
            hanzi: '学生',
            pinyin: 'xuésheng',
            hanViet: 'HỌC SINH',
            meaning: 'học sinh',
            srsState: 1,
            srsStep: const Value(0),
            due: _t0,
            createdAt: _t0,
            updatedAt: _t0,
          ),
      ]),
    );
  }

  Future<void> setRetention(double value, DateTime at) => db
      .update(db.settings)
      .write(
        SettingsCompanion(
          desiredRetention: Value(value),
          updatedAt: Value(at),
          dirty: const Value(true),
        ),
      );

  Future<void> review(DateTime at, {double retention = 0.9}) =>
      ReviewRepository(
        db,
        scheduler: SrsScheduler(desiredRetention: retention),
        clock: FixedClock(at),
      ).answer('c0', 4, ReviewMode.flip, Duration.zero);

  Future<Card> card() =>
      (db.select(db.cards)..where((c) => c.id.equals('c0'))).getSingle();
}

void main() {
  late FakeFirebaseFirestore firestore;
  late _Device a, b;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    firestore = FakeFirebaseFirestore();
    a = _Device(firestore);
    b = _Device(firestore);
  });

  test('signing in on a new phone keeps every due date', () async {
    await a.addCards(1);
    await a.setRetention(0.8, _t0);
    await a.review(_t0, retention: 0.8);
    await a.review(_day(10), retention: 0.8);
    final due = (await a.card()).due;
    await a.syncOk();

    await b.syncOk();
    expect((await b.card()).due, due);
    await a.syncOk();
    expect((await a.card()).due, due);
  });

  test('a retention changed after the review does not move old dues', () async {
    await a.addCards(1);
    await a.review(_t0);
    await a.review(_day(10));
    final due = (await a.card()).due;
    await a.setRetention(0.8, _day(11));
    await a.syncOk();

    await b.syncOk();
    expect((await b.card()).due, due);
  });

  test('replay uses the retention that was just pulled', () async {
    await a.addCards(1);
    await a.setRetention(0.8, _t0);
    await a.syncOk();
    await b.syncOk();
    await a.review(_t0, retention: 0.8);
    await b.review(_day(10), retention: 0.8);
    await a.syncOk();
    await b.syncOk();
    await a.syncOk();

    final onA = await a.card(), onB = await b.card();
    expect(await a.db.select(a.db.reviewLogs).get(), hasLength(2));
    expect(onA.lastReview, _day(10));
    expect((onA.due, onA.stability), (onB.due, onB.stability));
    final s = SrsScheduler(desiredRetention: 0.8);
    final first = s.review(s.newCard(_t0), 4, _t0).next;
    expect(onB.due, s.review(first, 4, _day(10)).next.due);
  });

  test('a later edit on another phone does not undo a review', () async {
    await a.addCards(1);
    await a.syncOk();
    await b.syncOk();
    await a.review(_day(1));
    final reviewed = await a.card();
    await b.db
        .update(b.db.cards)
        .write(
          CardsCompanion(
            meaning: const Value('sinh viên'),
            updatedAt: Value(_day(2)),
            dirty: const Value(true),
          ),
        );
    await b.syncOk();

    await a.syncOk();
    final onA = await a.card();
    expect(onA.meaning, 'sinh viên');
    expect((onA.lastReview, onA.due), (reviewed.lastReview, reviewed.due));
    await b.syncOk();
    expect((await b.card()).lastReview, reviewed.lastReview);
  });

  test('syncing one review does not download the whole collection', () async {
    await a.addCards(300);
    await a.syncOk();
    await a.syncOk();
    await a.review(DateTime.now().toUtc());
    a.docsRead = 0;
    await a.syncOk();
    expect(a.docsRead, lessThan(10));
  });
}
