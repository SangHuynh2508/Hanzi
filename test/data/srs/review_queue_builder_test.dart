import 'dart:convert';
import 'dart:io';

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
    QueueStrategy strategy = QueueStrategy.byDue,
  }) => ReviewQueueBuilder.build(
    due: due,
    fresh: fresh,
    dailyLimit: dailyLimit,
    newLimit: newLimit,
    strategy: strategy,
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

  test('cards due at the same time keep the order given', () {
    final same = [for (final id in 'zebra'.split('')) card(id, due: now)];
    expect(ids(build(due: same)), 'zebra'.split(''));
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

  // Due yesterday but short-lived: far more likely forgotten than `tenDays`,
  // which byDue would pick first.
  final fading = CardItem(
    id: 'fading',
    deckId: 'd',
    hanzi: '',
    pinyin: '',
    hanViet: '',
    meaning: '',
    example: '',
    dictEntryId: null,
    srs: SrsState(
      state: 2,
      step: null,
      stability: 0.1,
      difficulty: 5,
      due: now.subtract(const Duration(days: 1)),
      lastReview: now.subtract(const Duration(days: 14)),
    ),
  );

  test('the backlog strategy applies only above dailyLimit', () {
    List<String> order(int limit) => ids(
      build(
        due: [tenDays, fading, threeDays],
        dailyLimit: limit,
        strategy: QueueStrategy.lowestR,
      ),
    );
    expect(order(3), ['10d', '3d', 'fading']);
    expect(order(2), ['fading', '10d']);
  });

  group('same order as research/sim/strategies.py', () {
    final data = jsonDecode(
      File('test/fixtures/strategy_vectors.json').readAsStringSync(),
    );
    final at = DateTime.parse(data['now'] as String);
    final cards = [
      // Python breaks ties by id, the app by the order given.
      for (final c in [
        ...data['cards'] as List,
      ]..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int)))
        CardItem(
          id: '${c['id']}',
          deckId: 'd',
          hanzi: '',
          pinyin: '',
          hanViet: '',
          meaning: '',
          example: '',
          dictEntryId: null,
          srs: SrsState(
            state: c['state'] as int,
            step: c['step'] as int?,
            stability: (c['stability'] as num).toDouble(),
            difficulty: (c['difficulty'] as num).toDouble(),
            due: DateTime.parse(c['due'] as String),
            lastReview: DateTime.parse(c['last_review'] as String),
          ),
        ),
    ];

    for (final (name, strategy) in [
      ('due', QueueStrategy.byDue),
      ('lowest_r', QueueStrategy.lowestR),
      ('max_gain', QueueStrategy.maxGain),
    ]) {
      test(name, () {
        final expected = data['orders'][name] as List;
        // One less than the cards, so there is a backlog.
        final got = ReviewQueueBuilder.build(
          due: cards,
          fresh: const [],
          dailyLimit: cards.length - 1,
          newLimit: 0,
          strategy: strategy,
          nowUtc: at,
          scheduler: scheduler,
        );
        expect([
          for (final c in got) int.parse(c.id),
        ], expected.take(cards.length - 1));
      });
    }
  });
}
