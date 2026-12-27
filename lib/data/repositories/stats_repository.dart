import 'package:drift/drift.dart';

import '../../core/utils/clock.dart';
import '../db/app_database.dart';
import '../models/stats_snapshot.dart';
import 'dictionary_repository.dart';

/// Learning statistics, computed from cards and review logs (spec §6).
class StatsRepository {
  StatsRepository(
    this._db, {
    required this._dictionary,
    this._clock = const Clock(),
  });

  final AppDatabase _db;
  final DictionaryRepository _dictionary;
  final Clock _clock;

  /// First day of each [forgettingCurve] bucket: 0, 1, 2, 3–4, 5–7, 8–14,
  /// 15–30, over 30.
  static const _buckets = [0, 1, 2, 3, 5, 8, 15, 31];

  Future<StatsSnapshot> snapshot() async => StatsSnapshot(
    wordsByHsk: await wordsByHsk(),
    streak: await streak(),
    forecast: await forecast(),
    forgettingCurve: await forgettingCurve(),
  );

  /// Live cards per HSK level; null = outside HSK. The level comes from the
  /// card's dictionary entry, else from its deck.
  Future<Map<int?, int>> wordsByHsk() async {
    final cards = _db.cards;
    final rows =
        await (_db.selectOnly(cards).join([
                innerJoin(_db.decks, _db.decks.id.equalsExp(cards.deckId)),
              ])
              ..addColumns([cards.dictEntryId, cards.hanzi, _db.decks.hskLevel])
              ..where(_live))
            .get();
    final entries = {
      for (final e in await _dictionary.byIds({
        for (final r in rows) ?r.read(cards.dictEntryId),
      }))
        e.id: e,
    };
    final counts = <int?, int>{};
    for (final r in rows) {
      // Entry ids can change when the dictionary is rebuilt.
      final e = entries[r.read(cards.dictEntryId)];
      final same = e != null && e.simplified == r.read(cards.hanzi);
      final level = same ? e.hskLevel : r.read(_db.decks.hskLevel);
      counts[level] = (counts[level] ?? 0) + 1;
    }
    return counts;
  }

  /// Reviews coming up: element i = cards due i local days from today.
  /// Overdue cards count today; cards never learned have no date yet and are
  /// left out.
  Future<List<int>> forecast({int days = 30}) async {
    final due = _db.cards.due;
    final rows =
        await (_db.selectOnly(_db.cards).join([
                innerJoin(_db.decks, _db.decks.id.equalsExp(_db.cards.deckId)),
              ])
              ..addColumns([due])
              ..where(_live & _db.cards.lastReview.isNotNull()))
            .get();
    final today = _dayNumber(_clock.nowUtc());
    final counts = List.filled(days, 0);
    for (final r in rows) {
      final i = _dayNumber(r.read(due)!) - today;
      if (i < days) counts[i < 0 ? 0 : i]++;
    }
    return counts;
  }

  /// Share remembered (rating above 1) and mean predicted recall, by whole
  /// days since the card's previous review. Empty buckets are left out.
  // ponytail: reads every log; aggregate in SQL if it gets slow.
  Future<List<ForgettingBucket>> forgettingCurve() async {
    final logs = _db.reviewLogs;
    final rows =
        await (_db.select(logs).join([
                innerJoin(_db.cards, _db.cards.id.equalsExp(logs.cardId)),
                innerJoin(_db.decks, _db.decks.id.equalsExp(_db.cards.deckId)),
              ])
              ..where(_live)
              ..orderBy([
                OrderingTerm.asc(logs.cardId),
                OrderingTerm.asc(logs.reviewedAt),
              ]))
            .get();
    final n = List.filled(_buckets.length, 0);
    final remembered = List.filled(_buckets.length, 0);
    final predicted = List.filled(_buckets.length, 0.0);
    ReviewLog? prev;
    for (final row in rows) {
      final log = row.readTable(logs);
      if (prev != null && prev.cardId == log.cardId) {
        final days = log.reviewedAt.difference(prev.reviewedAt).inDays;
        final b = _buckets.lastIndexWhere((first) => first <= days);
        n[b]++;
        if (log.rating > 1) remembered[b]++;
        predicted[b] += log.retrievabilityBefore;
      }
      prev = log;
    }
    return [
      for (final (b, first) in _buckets.indexed)
        if (n[b] > 0)
          (
            bucketDays: first,
            actual: remembered[b] / n[b],
            predicted: predicted[b] / n[b],
            n: n[b],
          ),
    ];
  }

  Expression<bool> get _live =>
      _db.cards.deletedAt.isNull() & _db.decks.deletedAt.isNull();

  /// Consecutive local days with at least one review, counted back from
  /// today, or from yesterday while today has none yet.
  // ponytail: reads every log's date; limit to recent rows if it gets slow.
  Future<int> streak() async {
    final reviewedAt = _db.reviewLogs.reviewedAt;
    final rows = await (_db.selectOnly(
      _db.reviewLogs,
    )..addColumns([reviewedAt])).get();
    final days = {for (final r in rows) _day(r.read(reviewedAt)!)};

    var day = _day(_clock.nowUtc());
    if (!days.contains(day)) day = _before(day);
    var n = 0;
    for (; days.contains(day); day = _before(day)) {
      n++;
    }
    return n;
  }

  static DateTime _day(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  /// Local calendar day as a running number, for differences in days.
  static int _dayNumber(DateTime t) {
    final l = t.toLocal();
    return DateTime.utc(l.year, l.month, l.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }

  // Not subtract(1 day): a day is not always 24 hours long.
  static DateTime _before(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);
}
