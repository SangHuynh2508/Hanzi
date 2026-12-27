import '../repositories/card_repository.dart';
import 'srs_scheduler.dart';

/// Order of due cards in today's queue. Spec 9.3 compares the three on an
/// overdue backlog; L13 ships the winner. Until then: [byDue].
enum QueueStrategy { byDue, lowestR, maxGain }

class ReviewQueueBuilder {
  /// Due cards ordered by [strategy], then at most [newLimit] new cards in
  /// the order given, all cut at [dailyLimit].
  static List<CardItem> build({
    required List<CardItem> due,
    required List<CardItem> fresh,
    required int dailyLimit,
    required int newLimit,
    required QueueStrategy strategy,
    required DateTime nowUtc,
    required SrsScheduler scheduler,
  }) {
    final ordered = switch (strategy) {
      QueueStrategy.byDue => [
        ...due,
      ]..sort((a, b) => a.srs.due.compareTo(b.srs.due)),
      QueueStrategy.lowestR ||
      QueueStrategy.maxGain => throw UnimplementedError('Task L13'),
    };
    return [
      ...ordered,
      ...fresh.take(newLimit < 0 ? 0 : newLimit),
    ].take(dailyLimit).toList();
  }
}
