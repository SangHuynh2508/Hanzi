import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:doanmonhoc_hanzi/data/srs/replay.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  late String deck;

  setUp(() async {
    r = await TestRepos.open();
    deck = await r.decks.create('A', '');
  });
  tearDown(() => r.close());

  Future<String> newCard(String hanzi, [String? deckId]) =>
      r.cards.create(deckId ?? deck, CardDraft(hanzi: hanzi, meaning: hanzi));

  Future<List<String>> queue([String? deckId]) async => [
    for (final c in await r.reviews.todayQueue(deckId: deckId)) c.hanzi,
  ];

  /// Reviews a card once (Good) and moves the clock past its due date, so it
  /// is a "due" card rather than a new one.
  Future<void> makeDue(String id) async {
    await r.reviews.answer(id, 3, ReviewMode.flip, const Duration(seconds: 1));
    r.clock.now = r.clock.now.add(const Duration(days: 30));
  }

  test(
    'answer moves the card to the FSRS due date and logs one review',
    () async {
      final id = await newCard('学');
      final before = (await r.cards.watchCards(deck).first).single;
      final expected = r.scheduler.review(before.srs, 3, r.clock.now);

      await r.reviews.answer(
        id,
        3,
        ReviewMode.flip,
        const Duration(seconds: 5),
      );

      final card = await (r.app.select(
        r.app.cards,
      )..where((c) => c.id.equals(id))).getSingle();
      expect(card.due, expected.next.due);
      expect(card.lastReview, r.clock.now);
      expect(card.dirty, isTrue);

      final log = await r.app.select(r.app.reviewLogs).getSingle();
      expect(log.cardId, id);
      expect(log.rating, 3);
      expect(log.mode, 'flip');
      expect(log.durationMs, 5000);
      expect(log.reviewedAt, r.clock.now);
      expect(log.retrievabilityBefore, expected.retrievabilityBefore);
      expect(log.dirty, isTrue);
    },
  );

  test('a failed log write leaves the card unchanged', () async {
    final id = await newCard('学');
    final before = (await r.cards.watchCards(deck).first).single;
    await r.app.customStatement('DROP TABLE review_logs');

    await expectLater(
      r.reviews.answer(id, 3, ReviewMode.flip, Duration.zero),
      throwsA(anything),
    );
    final after = (await r.cards.watchCards(deck).first).single;
    expect(after.srs.due, before.srs.due);
    expect(after.srs.lastReview, isNull);
  });

  test(
    'queue skips deleted cards, cards of deleted decks and future cards',
    () async {
      final kept = await newCard('留');
      final deleted = await newCard('删');
      final notYet = await newCard('未');
      final other = await r.decks.create('B', '');
      final inDeletedDeck = await newCard('丢', other);
      for (final id in [kept, deleted, notYet, inDeletedDeck]) {
        await r.reviews.answer(id, 3, ReviewMode.flip, Duration.zero);
      }
      r.clock.now = r.clock.now.add(const Duration(days: 30));
      // Reviewed again today: due again only weeks from now.
      await r.reviews.answer(notYet, 4, ReviewMode.flip, Duration.zero);
      await r.cards.delete(deleted);
      await r.decks.delete(other);

      expect(await queue(), ['留']);
    },
  );

  test('deckId limits the queue to one deck', () async {
    final other = await r.decks.create('B', '');
    await newCard('甲');
    await newCard('乙', other);
    expect(await queue(other), ['乙']);
  });

  test(
    'new cards are capped by newPerDay minus new cards learned today',
    () async {
      await (r.app.update(r.app.settings))
          .write(const SettingsCompanion(newPerDay: Value(2)));
      final first = await newCard('一');
      await newCard('二');
      await newCard('三');
      await r.reviews.answer(first, 3, ReviewMode.flip, Duration.zero);

      expect(await queue(), hasLength(1));
      expect(await r.reviews.todayCounts(), (due: 0, fresh: 1));
    },
  );

  test('todayCounts separates due cards from new ones', () async {
    final a = await newCard('一');
    await makeDue(a);
    await newCard('二');
    await newCard('三');
    expect(await r.reviews.todayCounts(), (due: 1, fresh: 2));
  });

  test('replaying the stored logs gives the stored card state', () async {
    final id = await newCard('学');
    for (final (rating, days) in [(3, 0), (3, 1), (1, 6), (3, 0), (4, 20)]) {
      r.clock.now = r.clock.now.add(Duration(days: days, minutes: 11));
      await r.reviews.answer(id, rating, ReviewMode.flip, Duration.zero);
    }
    final card = await r.app.select(r.app.cards).getSingle();
    final logs = await r.app.select(r.app.reviewLogs).get();

    final s = replayLogs(r.scheduler, card.createdAt, [
      for (final l in logs) (rating: l.rating, reviewedAt: l.reviewedAt),
    ]);
    expect(
      [s.state, s.step, s.stability, s.difficulty, s.due, s.lastReview],
      [
        card.srsState,
        card.srsStep,
        card.stability,
        card.difficulty,
        card.due,
        card.lastReview,
      ],
    );
  });

  test('a backlog above the daily limit puts the lowest R first', () async {
    final now = r.clock.now;
    Future<void> insert(String id, double stability, int overdue) => r.app
        .into(r.app.cards)
        .insert(
          CardsCompanion.insert(
            id: id,
            deckId: deck,
            hanzi: id,
            pinyin: '',
            hanViet: '',
            meaning: '',
            srsState: 2,
            stability: Value(stability),
            difficulty: const Value(5),
            due: now.subtract(Duration(days: overdue)),
            lastReview: Value(now.subtract(const Duration(days: 20))),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await insert('fading', 0.5, 1);
    for (var i = 1; i < kDailyLimit; i++) {
      await insert('c$i', 15, 5);
    }
    expect((await queue()).last, 'fading', reason: 'at the limit: by due');

    await insert('extra', 15, 5);
    final q = await queue();
    expect(q.first, 'fading');
    expect(q, hasLength(kDailyLimit));
  });
}
