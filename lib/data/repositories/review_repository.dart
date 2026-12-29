import 'package:drift/drift.dart';

import '../../core/utils/clock.dart';
import '../../core/utils/ids.dart';
import '../db/app_database.dart';
import '../srs/review_queue_builder.dart';
import '../srs/srs_scheduler.dart';
import 'card_repository.dart';

/// How a card was asked. Stored as its name in review_logs.mode.
enum ReviewMode { flip, choice, typing, listening }

/// Most cards one day's queue may hold.
const int kDailyLimit = 200;

class ReviewRepository {
  ReviewRepository(
    this._db, {
    required this._scheduler,
    this._clock = const Clock(),
  });

  final AppDatabase _db;
  final SrsScheduler _scheduler;
  final Clock _clock;

  /// Due cards (reviewed before, due now; most likely forgotten first when over
  /// [kDailyLimit]) then today's new cards, from live
  /// cards of live decks. [deckId] limits it to one deck.
  Future<List<CardItem>> todayQueue({String? deckId}) async {
    final now = _clock.nowUtc();
    final cards = await _liveCards(deckId);
    return ReviewQueueBuilder.build(
      due: [
        for (final c in cards)
          if (c.srs.lastReview != null && !c.srs.due.isAfter(now)) c,
      ],
      fresh: [
        for (final c in cards)
          if (c.srs.lastReview == null) c,
      ],
      dailyLimit: kDailyLimit,
      newLimit: await _newLeftToday(now),
      strategy: QueueStrategy.lowestR,
      nowUtc: now,
      scheduler: _scheduler,
    );
  }

  Future<({int due, int fresh})> todayCounts() async {
    final now = _clock.nowUtc();
    final cards = await _liveCards(null);
    final due = cards
        .where((c) => c.srs.lastReview != null && !c.srs.due.isAfter(now))
        .length;
    final fresh = cards.where((c) => c.srs.lastReview == null).length;
    final left = await _newLeftToday(now);
    return (due: due, fresh: fresh < left ? fresh : left);
  }

  /// Applies FSRS to the card and appends a review log, both or neither.
  Future<void> answer(
    String cardId,
    int rating,
    ReviewMode mode,
    Duration took,
  ) => _db.transaction(() async {
    final now = _clock.nowUtc();
    final row = await (_db.select(
      _db.cards,
    )..where((c) => c.id.equals(cardId))).getSingle();
    final r = _scheduler.review(CardRepository.srsOf(row), rating, now);
    final s = r.next;
    await (_db.update(_db.cards)..where((c) => c.id.equals(cardId))).write(
      CardsCompanion(
        srsState: Value(s.state),
        srsStep: Value(s.step),
        stability: Value(s.stability),
        difficulty: Value(s.difficulty),
        due: Value(s.due),
        lastReview: Value(s.lastReview),
        updatedAt: Value(now),
        dirty: const Value(true),
      ),
    );
    await _db
        .into(_db.reviewLogs)
        .insert(
          ReviewLogsCompanion.insert(
            id: newId(),
            cardId: cardId,
            rating: rating,
            reviewedAt: now,
            durationMs: took.inMilliseconds,
            mode: mode.name,
            retrievabilityBefore: r.retrievabilityBefore,
          ),
        );
  });

  Future<List<CardItem>> _liveCards(String? deckId) async {
    final q = _db.select(_db.cards).join([
      innerJoin(_db.decks, _db.decks.id.equalsExp(_db.cards.deckId)),
    ])..where(_db.cards.deletedAt.isNull() & _db.decks.deletedAt.isNull());
    if (deckId != null) q.where(_db.cards.deckId.equals(deckId));
    q.orderBy([OrderingTerm.asc(_db.cards.createdAt)]);
    final rows = await q.get();
    return [
      for (final r in rows) CardRepository.itemOf(r.readTable(_db.cards)),
    ];
  }

  /// newPerDay minus cards whose first ever review was today (local day).
  Future<int> _newLeftToday(DateTime nowUtc) async {
    final local = nowUtc.toLocal();
    final dayStart = DateTime(local.year, local.month, local.day).toUtc();
    final settings = await _db.select(_db.settings).getSingle();
    final learned = await _db
        .customSelect(
          'SELECT COUNT(*) AS n FROM review_logs l '
          'WHERE l.reviewed_at >= ?1 AND NOT EXISTS ('
          'SELECT 1 FROM review_logs p WHERE p.card_id = l.card_id '
          'AND p.reviewed_at < l.reviewed_at)',
          variables: [Variable<DateTime>(dayStart)],
          readsFrom: {_db.reviewLogs},
        )
        .getSingle();
    final left = settings.newPerDay - learned.read<int>('n');
    return left < 0 ? 0 : left;
  }
}
