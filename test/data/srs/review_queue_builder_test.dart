import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/data/srs/review_queue_builder.dart';
import 'package:doanmonhoc_hanzi/data/srs/srs_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 11, 22, 10);
  final scheduler = SrsScheduler(desiredRetention: 0.9);

  CardItem card(String id, {required DateTime due, bool reviewed = true}) =>
      CardItem(
        id: id,
        deckId: 'd',
        hanzi: id,
        pinyin: '',
        hanViet: '',
        meaning: '',
        example: '',
        dictEntryId: null,
        srs: SrsState(
          state: reviewed ? 2 : 1,
          step: reviewed ? null : 0,
          stability: reviewed ? 5 : null,
          difficulty: reviewed ? 5 : null,
          due: due,
          lastReview: reviewed ? due.subtract(const Duration(days: 5)) : null,
        ),
      );

  List<String> ids(List<CardItem> q) => [for (final c in q) c.id];

  final yesterday = card(
    'yesterday',
    due: now.subtract(const Duration(days: 1)),
  );
  final tenDays = card('10d', due: now.subtract(const Duration(days: 10)));
  final threeDays = card('3d', due: now.subtract(const Duration(days: 3)));

  List<CardItem> build({
    List<CardItem> due = const [],
    List<CardItem> fresh = const [],
    int dailyLimit = 200,
    int newLimit = 10,
  }) => ReviewQueueBuilder.build(
    due: due,
    fresh: fresh,
    dailyLimit: dailyLimit,
    newLimit: newLimit,
    strategy: QueueStrategy.byDue,
    nowUtc: now,
    scheduler: scheduler,
  );

  test('byDue puts the most overdue card first', () {
    expect(ids(build(due: [yesterday, tenDays, threeDays])), [
      '10d',
      '3d',
      'yesterday',
    ]);
  });

  test('cuts the queue at dailyLimit', () {
    expect(ids(build(due: [yesterday, tenDays, threeDays], dailyLimit: 2)), [
      '10d',
      '3d',
    ]);
  });

  test('new cards come after due ones, at most newLimit of them', () {
    final fresh = [
      for (var i = 0; i < 3; i++) card('new$i', due: now, reviewed: false),
    ];
    expect(ids(build(due: [yesterday], fresh: fresh, newLimit: 2)), [
      'yesterday',
      'new0',
      'new1',
    ]);
    expect(build(fresh: fresh, newLimit: 0), isEmpty);
  });
}
