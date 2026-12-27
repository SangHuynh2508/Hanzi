import 'package:doanmonhoc_hanzi/data/db/app_database.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  late String cardId;
  setUp(() async {
    r = await TestRepos.open();
    await r.decks.addHskDeck(1);
    cardId = (await r.reviews.todayQueue()).first.id;
  });
  tearDown(() => r.close());

  Future<void> reviewAt(DateTime local) {
    r.clock.now = local.toUtc();
    return r.reviews.answer(
      cardId,
      3,
      ReviewMode.flip,
      const Duration(seconds: 1),
    );
  }

  test('no reviews: 0', () async => expect(await r.stats.streak(), 0));

  test('23:59 and 00:01 local time are two days', () async {
    await reviewAt(DateTime(2026, 11, 21, 23, 59));
    await reviewAt(DateTime(2026, 11, 22, 0, 1));
    expect(await r.stats.streak(), 2);
  });

  test('not reviewed yet today: the streak up to yesterday stands', () async {
    await reviewAt(DateTime(2026, 11, 20, 8));
    await reviewAt(DateTime(2026, 11, 21, 8));
    r.clock.now = DateTime(2026, 11, 22, 9).toUtc();
    expect(await r.stats.streak(), 2);
  });

  test('a missed day resets it', () async {
    await reviewAt(DateTime(2026, 11, 19, 8));
    await reviewAt(DateTime(2026, 11, 21, 8));
    expect(await r.stats.streak(), 1);
    r.clock.now = DateTime(2026, 11, 23, 9).toUtc();
    expect(await r.stats.streak(), 0);
  });

  Future<String> addCard(
    String deckId,
    String id, {
    String hanzi = '自',
    int? entry,
    DateTime? due,
    DateTime? lastReview,
  }) async {
    final now = r.clock.nowUtc();
    await r.app
        .into(r.app.cards)
        .insert(
          CardsCompanion.insert(
            id: id,
            deckId: deckId,
            dictEntryId: Value(entry),
            hanzi: hanzi,
            pinyin: '',
            hanViet: '',
            meaning: '',
            srsState: 2,
            due: (due ?? now).toUtc(),
            lastReview: Value(lastReview?.toUtc()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  group('wordsByHsk', () {
    test('level of the entry, else of the deck, else null', () async {
      final word = (await r.dictionary.byHskLevel(1)).first;
      final mine = await r.decks.create('Của tôi', '');
      await addCard(mine, 'a', entry: word.id, hanzi: word.simplified);
      await addCard(mine, 'b');
      // An id left over from another dictionary build: a different word.
      await addCard(mine, 'c', entry: word.id, hanzi: '别的');
      final hsk3 = await r.decks.create('HSK 3', '', hskLevel: 3);
      await addCard(hsk3, 'd');
      expect(await r.stats.wordsByHsk(), {1: 21, 3: 1, null: 2});
    });

    test('leaves out deleted decks', () async {
      final mine = await r.decks.create('Của tôi', '');
      await addCard(mine, 'a');
      await r.decks.delete(mine);
      expect(await r.stats.wordsByHsk(), {1: 20});
    });
  });

  group('forecast', () {
    final now = DateTime(2026, 11, 22, 17);
    late String deck;
    setUp(() async {
      r.clock.now = now.toUtc();
      deck = await r.decks.create('Của tôi', '');
    });
    Future<void> due(String id, DateTime at) =>
        addCard(deck, id, due: at, lastReview: DateTime(2026, 11, 1));

    test('by local day; overdue counts today', () async {
      await due('overdue', DateTime(2026, 11, 10));
      await due('tonight', DateTime(2026, 11, 22, 23, 59));
      await due('tomorrow', DateTime(2026, 11, 23, 0, 1));
      await due('day 29', DateTime(2026, 12, 21, 12));
      await due('day 30', DateTime(2026, 12, 22, 12));
      final f = await r.stats.forecast();
      expect(f, hasLength(30));
      expect((f[0], f[1], f[29]), (2, 1, 1));
      expect(f.reduce((a, b) => a + b), 4);
    });

    test('leaves out never learned cards and deleted decks', () async {
      expect(await r.stats.forecast(days: 2), [0, 0]);
      await due('x', now);
      await r.decks.delete(deck);
      expect(await r.stats.forecast(days: 2), [0, 0]);
    });
  });

  group('forgettingCurve', () {
    final start = DateTime.utc(2026, 10, 1, 8);
    var n = 0;
    Future<void> log(String card, DateTime at, int rating, double before) => r
        .app
        .into(r.app.reviewLogs)
        .insert(
          ReviewLogsCompanion.insert(
            id: 'log${n++}',
            cardId: card,
            rating: rating,
            reviewedAt: at,
            durationMs: 0,
            mode: 'flip',
            retrievabilityBefore: before,
          ),
        );

    test('no second review yet: empty', () async {
      await log(cardId, start, 3, 0);
      expect(await r.stats.forgettingCurve(), isEmpty);
    });

    test('3 of 4 remembered after a day', () async {
      final deck = await r.decks.create('Của tôi', '');
      for (final (i, (rating, before)) in [
        (3, 0.9),
        (2, 0.8),
        (4, 0.9),
        (1, 0.6),
      ].indexed) {
        final c = await addCard(deck, 'c$i');
        await log(c, start, 3, 0);
        await log(c, start.add(const Duration(days: 1)), rating, before);
      }
      final b = (await r.stats.forgettingCurve()).single;
      expect((b.bucketDays, b.actual, b.n), (1, 0.75, 4));
      expect(b.predicted, closeTo(0.8, 1e-9));
      await r.decks.delete(deck);
      expect(await r.stats.forgettingCurve(), isEmpty);
    });

    test('buckets are named after their first day', () async {
      var at = start;
      await log(cardId, at, 3, 0);
      for (final gap in [0, 1, 2, 3, 4, 5, 7, 8, 14, 15, 30, 31, 90]) {
        at = at.add(Duration(days: gap, hours: 1));
        await log(cardId, at, 3, 0.9);
      }
      expect(
        [for (final b in await r.stats.forgettingCurve()) (b.bucketDays, b.n)],
        [(0, 1), (1, 1), (2, 1), (3, 2), (5, 2), (8, 2), (15, 2), (31, 2)],
      );
    });
  });
}
