import '../repositories/card_repository.dart';
import 'srs_scheduler.dart';

/// Order of due cards when they exceed the daily limit (spec 9.3). Results:
/// docs/algorithms.md, "Mô phỏng dồn bài".
enum QueueStrategy {
  /// Longest overdue first.
  byDue,

  /// Most likely forgotten first.
  lowestR,

  /// Largest expected growth of stability first.
  maxGain,
}

class ReviewQueueBuilder {
  /// Due cards, then at most [newLimit] new cards in the order given, all cut
  /// at [dailyLimit].
  ///
  /// Due cards follow [strategy] only when there are more of them than
  /// [dailyLimit]; otherwise all get reviewed today and [QueueStrategy.byDue]
  /// is used. [due] comes oldest card first.
  static List<CardItem> build({
    required List<CardItem> due,
    required List<CardItem> fresh,
    required int dailyLimit,
    required int newLimit,
    required QueueStrategy strategy,
    required DateTime nowUtc,
    required SrsScheduler scheduler,
  }) {
    // Smallest first.
    double priority(SrsState s) =>
        switch (due.length > dailyLimit ? strategy : QueueStrategy.byDue) {
          QueueStrategy.byDue => 0,
          QueueStrategy.lowestR => scheduler.retrievability(s, nowUtc),
          QueueStrategy.maxGain => -scheduler.expectedStabilityGain(s, nowUtc),
        };
    // Same ties as research/sim/strategies.py: earlier due, then the order
    // given (oldest card first; ids are random here).
    final ordered =
        [
          for (final (i, c) in due.indexed)
            (card: c, key: priority(c.srs), index: i),
        ]..sort((a, b) {
          final byKey = a.key.compareTo(b.key);
          if (byKey != 0) return byKey;
          final byDue = a.card.srs.due.compareTo(b.card.srs.due);
          return byDue != 0 ? byDue : a.index.compareTo(b.index);
        });
    return [
      for (final o in ordered) o.card,
      ...fresh.take(newLimit < 0 ? 0 : newLimit),
    ].take(dailyLimit).toList();
  }
}
