import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' hide Query;
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/utils/clock.dart';
import '../models/sync_status.dart';
import '../db/app_database.dart';
import '../services/connectivity_service.dart';
import '../srs/replay.dart';
import '../srs/srs_scheduler.dart';

export '../models/sync_status.dart' show SyncStatus;

typedef FirestoreRequestExecutor = Future<T> Function<T>(
  Future<T> Function() request,
  Duration timeout,
);

/// Offline-first synchronization for one authenticated Firebase account.
///
/// All Firestore paths are scoped under the uid captured at the beginning of
/// a run. Dirty flags are cleared only after the corresponding batch commits
/// and the matching local row still has the same updatedAt value.
class SyncService {
  SyncService({
    required this.database,
    required this.firestore,
    required this.auth,
    required this.connectivity,
    this.clock = const Clock(),
    SrsScheduler? scheduler,
    FirestoreRequestExecutor? requestExecutor,
  }) : _scheduler = scheduler ?? SrsScheduler(desiredRetention: 0.9),
       _requestExecutor = requestExecutor ?? _executeRequest;

  static const requestTimeout = Duration(seconds: 10);
  static const _maxBatchOperations = 500;

  final AppDatabase database;
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final ConnectivityService connectivity;
  final Clock clock;
  final SrsScheduler _scheduler;
  final FirestoreRequestExecutor _requestExecutor;
  final StreamController<SyncStatus> _statuses =
      StreamController<SyncStatus>.broadcast();

  SyncStatus _status = SyncStatus.idle;
  Future<void>? _running;

  SyncStatus get status => _status;

  Stream<SyncStatus> watchStatus() async* {
    yield _status;
    yield* _statuses.stream;
  }

  Future<int> pendingCount() async {
    final decks = await database
        .customSelect(
          'SELECT COUNT(*) AS n FROM decks WHERE dirty = 1',
          readsFrom: {database.decks},
        )
        .getSingle();
    final cards = await database
        .customSelect(
          'SELECT COUNT(*) AS n FROM cards WHERE dirty = 1',
          readsFrom: {database.cards},
        )
        .getSingle();
    final logs = await database
        .customSelect(
          'SELECT COUNT(*) AS n FROM review_logs WHERE dirty = 1',
          readsFrom: {database.reviewLogs},
        )
        .getSingle();
    final settings = await (database.select(
      database.settings,
    )..where((row) => row.dirty.equals(true))).get();
    return decks.read<int>('n') +
        cards.read<int>('n') +
        logs.read<int>('n') +
        settings.length;
  }

  /// Pushes local changes, then pulls remote changes. Errors are represented
  /// through [watchStatus] and never escape to the caller.
  Future<void> syncNow() {
    final running = _running;
    if (running != null) return running;
    final operation = _sync();
    _running = operation;
    return operation.whenComplete(() {
      if (identical(_running, operation)) _running = null;
    });
  }

  /// Waits for an active run without starting another one. Used before the
  /// local database is cleared or ownership moves to another account.
  Future<void> waitUntilIdle() async {
    await _running;
  }

  Future<void> _sync() async {
    final uid = auth.currentUser?.uid;
    if (uid == null) {
      _setStatus(SyncStatus.error);
      return;
    }
    _setStatus(SyncStatus.syncing);
    try {
      if (!await connectivity.isOnline()) {
        _setStatus(SyncStatus.offline);
        return;
      }
      await _push(uid);
      _ensureSameUser(uid);
      await _pull(uid);
      // Pull can create a dirty replayed Card state, or a user can edit a row
      // while the first push is in flight. Give those newer local snapshots a
      // chance to reach Firestore in the same trigger.
      if (await pendingCount() > 0) {
        _ensureSameUser(uid);
        await _push(uid);
      }
      _ensureSameUser(uid);
      _setStatus(SyncStatus.ok);
    } on TimeoutException {
      _setStatus(SyncStatus.offline);
    } on FirebaseException catch (error) {
      _setStatus(
        _isNetworkError(error) ? SyncStatus.offline : SyncStatus.error,
      );
    } on Object {
      _setStatus(SyncStatus.error);
    }
  }

  Future<void> _push(String uid) async {
    final writes = <_PendingWrite>[];
    final decks = await database.select(database.decks).get();
    for (final row in decks.where((row) => row.dirty)) {
      writes.add(
        _PendingWrite(
          collection: 'decks',
          id: row.id,
          updatedAt: row.updatedAt,
          data: {
            'id': row.id,
            'name': row.name,
            'description': row.description,
            'hskLevel': row.hskLevel,
            'createdAt': row.createdAt,
            'updatedAt': row.updatedAt,
            'deletedAt': row.deletedAt,
          },
        ),
      );
    }

    final cards = await database.select(database.cards).get();
    for (final row in cards.where((row) => row.dirty)) {
      writes.add(
        _PendingWrite(
          collection: 'cards',
          id: row.id,
          updatedAt: row.updatedAt,
          data: {
            'id': row.id,
            'deckId': row.deckId,
            'dictEntryId': row.dictEntryId,
            'hanzi': row.hanzi,
            'pinyin': row.pinyin,
            'hanViet': row.hanViet,
            'meaning': row.meaning,
            'example': row.example,
            'srsState': row.srsState,
            'srsStep': row.srsStep,
            'stability': row.stability,
            'difficulty': row.difficulty,
            'due': row.due,
            'lastReview': row.lastReview,
            'createdAt': row.createdAt,
            'updatedAt': row.updatedAt,
            'deletedAt': row.deletedAt,
          },
        ),
      );
    }

    final logs = await database.select(database.reviewLogs).get();
    for (final row in logs.where((row) => row.dirty)) {
      writes.add(
        _PendingWrite(
          collection: 'reviewLogs',
          id: row.id,
          data: {
            'id': row.id,
            'cardId': row.cardId,
            'rating': row.rating,
            'reviewedAt': row.reviewedAt,
            'durationMs': row.durationMs,
            'mode': row.mode,
            'retrievabilityBefore': row.retrievabilityBefore,
          },
        ),
      );
    }

    final settingRows = await (database.select(
      database.settings,
    )..where((row) => row.dirty.equals(true))).get();
    for (final row in settingRows) {
      final updatedAt = row.updatedAt ?? clock.nowUtc();
      writes.add(
        _PendingWrite(
          collection: 'meta',
          id: 'settings',
          updatedAt: updatedAt,
          data: {
            'desiredRetention': row.desiredRetention,
            'newPerDay': row.newPerDay,
            'reminderMinutes': row.reminderMinutes,
            'themeMode': row.themeMode,
            'updatedAt': updatedAt,
          },
        ),
      );
    }

    final remoteVersions = writes.isEmpty
        ? const <String, DateTime>{}
        : await _readRemoteVersions(uid, writes);
    final acceptedWrites = writes.where((write) {
      if (write.collection == 'reviewLogs') return true;
      final localUpdatedAt = write.updatedAt;
      if (localUpdatedAt == null) return false;
      final remoteUpdatedAt = remoteVersions['${write.collection}/${write.id}'];
      return remoteUpdatedAt == null ||
          !remoteUpdatedAt.isAfter(localUpdatedAt);
    }).toList();

    for (
      var start = 0;
      start < acceptedWrites.length;
      start += _maxBatchOperations
    ) {
      _ensureSameUser(uid);
      final end = (start + _maxBatchOperations).clamp(0, acceptedWrites.length);
      final chunk = acceptedWrites.sublist(start, end);
      final batch = firestore.batch();
      for (final write in chunk) {
        final reference = write.collection == 'meta'
            ? firestore.doc('users/$uid/meta/${write.id}')
            : firestore.doc('users/$uid/${write.collection}/${write.id}');
        batch.set(reference, {
          ...write.data,
          'serverUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      await _requestExecutor(batch.commit, requestTimeout);
      _ensureSameUser(uid);
      await _clearCommittedFlags(chunk);
    }
  }

  /// Captures server update versions once per touched collection, so a dirty
  /// but older local row cannot overwrite a newer remote edit before pull.
  Future<Map<String, DateTime>> _readRemoteVersions(
    String uid,
    List<_PendingWrite> writes,
  ) async {
    final versions = <String, DateTime>{};
    final collections = writes.map((write) => write.collection).toSet();
    for (final collection in collections) {
      if (collection == 'meta') {
        final snapshot = await _requestExecutor(
          () => firestore.doc('users/$uid/meta/settings').get(),
          requestTimeout,
        );
        final updatedAt = _date(snapshot.data()?['updatedAt']);
        if (updatedAt != null) versions['meta/settings'] = updatedAt;
        continue;
      }
      final snapshot = await _requestExecutor(
        () => firestore.collection('users/$uid/$collection').get(),
        requestTimeout,
      );
      for (final document in snapshot.docs) {
        final updatedAt = _date(document.data()['updatedAt']);
        if (updatedAt != null) {
          versions['$collection/${document.id}'] = updatedAt;
        }
      }
    }
    return versions;
  }

  Future<void> _clearCommittedFlags(List<_PendingWrite> writes) async {
    await database.transaction(() async {
      for (final write in writes) {
        switch (write.collection) {
          case 'decks':
            if (write.updatedAt != null) {
              await (database.update(database.decks)..where(
                    (row) =>
                        row.id.equals(write.id) &
                        row.updatedAt.equals(write.updatedAt!) &
                        row.dirty.equals(true),
                  ))
                  .write(const DecksCompanion(dirty: Value(false)));
            }
          case 'cards':
            if (write.updatedAt != null) {
              await (database.update(database.cards)..where(
                    (row) =>
                        row.id.equals(write.id) &
                        row.updatedAt.equals(write.updatedAt!) &
                        row.dirty.equals(true),
                  ))
                  .write(const CardsCompanion(dirty: Value(false)));
            }
          case 'reviewLogs':
            await (database.update(database.reviewLogs)
                  ..where((row) => row.id.equals(write.id)))
                .write(const ReviewLogsCompanion(dirty: Value(false)));
          case 'meta':
            final updatedAt = write.updatedAt;
            if (updatedAt == null) continue;
            await (database.update(database.settings)..where(
                  (row) =>
                      row.id.equals(1) &
                      (row.updatedAt.equals(updatedAt) |
                          row.updatedAt.isNull()) &
                      row.dirty.equals(true),
                ))
                .write(
                  SettingsCompanion(
                    updatedAt: Value(updatedAt),
                    dirty: const Value(false),
                  ),
                );
        }
      }
    });
  }

  Future<void> _pull(String uid) async {
    final lastPulled = await database.select(database.syncState).getSingle();
    final lowerBound = lastPulled.lastPulledAt;
    final decks = await _getCollection(uid, 'decks', lowerBound);
    final cards = await _getCollection(uid, 'cards', lowerBound);
    final logs = await _getCollection(uid, 'reviewLogs', lowerBound);
    final settings = await _requestExecutor(
      () => firestore.doc('users/$uid/meta/settings').get(),
      requestTimeout,
    );
    _ensureSameUser(uid);

    var latestServerUpdate = lowerBound;
    for (final snapshot in [...decks.docs, ...cards.docs, ...logs.docs]) {
      final updatedAt = _date(snapshot.data()['serverUpdatedAt']);
      if (updatedAt != null &&
          (latestServerUpdate == null ||
              updatedAt.isAfter(latestServerUpdate))) {
        latestServerUpdate = updatedAt;
      }
    }
    final settingServerUpdate = settings.data()?['serverUpdatedAt'];
    final settingUpdatedAt = _date(settingServerUpdate);
    if (settingUpdatedAt != null &&
        (latestServerUpdate == null ||
            settingUpdatedAt.isAfter(latestServerUpdate))) {
      latestServerUpdate = settingUpdatedAt;
    }

    await database.transaction(() async {
      for (final document in decks.docs) {
        _ensureSameUser(uid);
        await _pullDeck(document.id, document.data());
      }
      for (final document in cards.docs) {
        _ensureSameUser(uid);
        await _pullCard(document.id, document.data());
      }
      final changedCardIds = <String>{};
      for (final document in logs.docs) {
        _ensureSameUser(uid);
        final cardId = await _pullLog(document.id, document.data());
        if (cardId != null) changedCardIds.add(cardId);
      }
      for (final cardId in changedCardIds) {
        _ensureSameUser(uid);
        await _replayCard(cardId);
      }
      final data = settings.data();
      if (settings.exists && data != null) {
        _ensureSameUser(uid);
        await _pullSettings(data);
      }
      if (latestServerUpdate != null) {
        await (database.update(database.syncState)
              ..where((row) => row.id.equals(1)))
            .write(SyncStateCompanion(lastPulledAt: Value(latestServerUpdate)));
      }
    });
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _getCollection(
    String uid,
    String collection,
    DateTime? lowerBound,
  ) {
    Query<Map<String, dynamic>> query = firestore.collection(
      'users/$uid/$collection',
    );
    if (lowerBound != null) {
      query = query.where(
        'serverUpdatedAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(lowerBound),
      );
    }
    return _requestExecutor(() => query.get(), requestTimeout);
  }

  Future<void> _pullDeck(String id, Map<String, dynamic> data) async {
    final remoteUpdated = _date(data['updatedAt']);
    if (remoteUpdated == null) return;
    final local = await (database.select(
      database.decks,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (local != null && local.updatedAt.isAfter(remoteUpdated)) return;
    final deletedAt = _date(data['deletedAt']);
    await database
        .into(database.decks)
        .insertOnConflictUpdate(
          DecksCompanion.insert(
            id: id,
            name: _string(data['name']),
            description: Value(_string(data['description'])),
            hskLevel: Value(_intOrNull(data['hskLevel'])),
            createdAt: _date(data['createdAt']) ?? remoteUpdated,
            updatedAt: remoteUpdated,
            deletedAt: Value(deletedAt),
            dirty: const Value(false),
          ),
        );
    if (deletedAt != null) {
      await (database.update(database.cards)..where(
            (row) =>
                row.deckId.equals(id) &
                row.deletedAt.isNull() &
                row.updatedAt.isSmallerOrEqualValue(remoteUpdated),
          ))
          .write(
            CardsCompanion(
              deletedAt: Value(deletedAt),
              updatedAt: Value(remoteUpdated),
              dirty: const Value(false),
            ),
          );
    }
  }

  Future<void> _pullCard(String id, Map<String, dynamic> data) async {
    final remoteUpdated = _date(data['updatedAt']);
    if (remoteUpdated == null) return;
    final local = await (database.select(
      database.cards,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (local != null && local.updatedAt.isAfter(remoteUpdated)) return;
    final createdAt = _date(data['createdAt']) ?? remoteUpdated;
    await database
        .into(database.cards)
        .insertOnConflictUpdate(
          CardsCompanion.insert(
            id: id,
            deckId: _string(data['deckId']),
            dictEntryId: Value(_intOrNull(data['dictEntryId'])),
            hanzi: _string(data['hanzi']),
            pinyin: _string(data['pinyin']),
            hanViet: _string(data['hanViet']),
            meaning: _string(data['meaning']),
            example: Value(_string(data['example'])),
            srsState: _int(data['srsState']),
            srsStep: Value(_intOrNull(data['srsStep'])),
            stability: Value(_doubleOrNull(data['stability'])),
            difficulty: Value(_doubleOrNull(data['difficulty'])),
            due: _date(data['due']) ?? createdAt,
            lastReview: Value(_date(data['lastReview'])),
            createdAt: createdAt,
            updatedAt: remoteUpdated,
            deletedAt: Value(_date(data['deletedAt'])),
            dirty: const Value(false),
          ),
        );
  }

  Future<String?> _pullLog(String id, Map<String, dynamic> data) async {
    final exists = await (database.select(
      database.reviewLogs,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    if (exists != null) return null;
    final reviewedAt = _date(data['reviewedAt']);
    if (reviewedAt == null) return null;
    await database
        .into(database.reviewLogs)
        .insert(
          ReviewLogsCompanion.insert(
            id: id,
            cardId: _string(data['cardId']),
            rating: _int(data['rating']),
            reviewedAt: reviewedAt,
            durationMs: _int(data['durationMs']),
            mode: _string(data['mode']),
            retrievabilityBefore: _double(data['retrievabilityBefore']),
            dirty: const Value(false),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    return _string(data['cardId']);
  }

  Future<void> _replayCard(String cardId) async {
    final card = await (database.select(
      database.cards,
    )..where((row) => row.id.equals(cardId))).getSingleOrNull();
    if (card == null) return;
    final logs = await (database.select(
      database.reviewLogs,
    )..where((row) => row.cardId.equals(cardId))).get();
    final entries = [
      for (final log in logs)
        (rating: log.rating, reviewedAt: log.reviewedAt.toUtc()),
    ];
    if (entries.isEmpty) return;
    final srs = replayLogs(_scheduler, card.createdAt.toUtc(), entries);
    final latestReview = entries
        .map((entry) => entry.reviewedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final updatedAt = card.updatedAt.isAfter(latestReview)
        ? card.updatedAt
        : latestReview;
    await (database.update(
      database.cards,
    )..where((row) => row.id.equals(cardId))).write(
      CardsCompanion(
        srsState: Value(srs.state),
        srsStep: Value(srs.step),
        stability: Value(srs.stability),
        difficulty: Value(srs.difficulty),
        due: Value(srs.due.toUtc()),
        lastReview: Value(srs.lastReview?.toUtc()),
        updatedAt: Value(updatedAt.toUtc()),
        dirty: const Value(true),
      ),
    );
  }

  Future<void> _pullSettings(Map<String, dynamic> data) async {
    final remoteUpdated = _date(data['updatedAt']);
    if (remoteUpdated == null) return;
    final local = await (database.select(
      database.settings,
    )..where((row) => row.id.equals(1))).getSingle();
    if (local.updatedAt != null && local.updatedAt!.isAfter(remoteUpdated)) {
      return;
    }
    await (database.update(
      database.settings,
    )..where((row) => row.id.equals(1))).write(
      SettingsCompanion(
        desiredRetention: Value(_double(data['desiredRetention'])),
        newPerDay: Value(_int(data['newPerDay'])),
        reminderMinutes: Value(_intOrNull(data['reminderMinutes'])),
        themeMode: Value(_string(data['themeMode'], fallback: 'system')),
        updatedAt: Value(remoteUpdated),
        dirty: const Value(false),
      ),
    );
  }

  void _ensureSameUser(String uid) {
    if (auth.currentUser?.uid != uid) {
      throw StateError('Authentication changed during sync.');
    }
  }

  void _setStatus(SyncStatus status) {
    if (_status == status || _statuses.isClosed) return;
    _status = status;
    _statuses.add(status);
  }

  Future<void> dispose() => _statuses.close();

  static Future<T> _executeRequest<T>(
    Future<T> Function() request,
    Duration timeout,
  ) => request().timeout(timeout);

  static bool _isNetworkError(FirebaseException error) =>
      error.code == 'unavailable' ||
      error.code == 'deadline-exceeded' ||
      error.code == 'cancelled';

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp timestamp => timestamp.toDate().toUtc(),
    DateTime date => date.toUtc(),
    _ => null,
  };

  static String _string(Object? value, {String fallback = ''}) =>
      value is String ? value : fallback;

  static int _int(Object? value) => value is num ? value.toInt() : 0;
  static int? _intOrNull(Object? value) => value is num ? value.toInt() : null;
  static double _double(Object? value) => value is num ? value.toDouble() : 0;
  static double? _doubleOrNull(Object? value) =>
      value is num ? value.toDouble() : null;
}

class _PendingWrite {
  const _PendingWrite({
    required this.collection,
    required this.id,
    required this.data,
    this.updatedAt,
  });

  final String collection;
  final String id;
  final DateTime? updatedAt;
  final Map<String, Object?> data;
}
