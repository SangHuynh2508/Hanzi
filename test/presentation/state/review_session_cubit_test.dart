import 'dart:math';

import 'package:doanmonhoc_hanzi/core/utils/pinyin.dart';
import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/quiz_builder.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:doanmonhoc_hanzi/presentation/state/review/review_session_cubit.dart';
import 'package:doanmonhoc_hanzi/presentation/state/review/review_session_state.dart';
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

  Future<void> addCards(int n) async {
    for (var i = 0; i < n; i++) {
      await r.cards.create(deck, CardDraft(hanzi: '字$i', meaning: 'm$i'));
    }
  }

  Future<ReviewSessionCubit> started() async {
    final c = ReviewSessionCubit(r.reviews, r.scheduler, clock: r.clock);
    addTearDown(c.close);
    await c.start();
    return c;
  }

  test('empty queue ends in empty', () async {
    expect((await started()).state.status, ReviewStatus.empty);
  });

  test(
    'front, flip to back with 4 intervals, rate moves on, then finished',
    () async {
      await addCards(2);
      final c = await started();
      expect(c.state.status, ReviewStatus.front);
      expect(c.state.card!.hanzi, '字0');
      expect((c.state.done, c.state.total), (0, 2));

      c.flip();
      expect(c.state.status, ReviewStatus.back);
      expect(c.state.intervals, hasLength(4));
      final iv = c.state.intervals;
      expect(iv[0] <= iv[1] && iv[1] <= iv[2] && iv[2] <= iv[3], isTrue);

      await c.rate(1);
      expect(c.state.status, ReviewStatus.front);
      expect(c.state.card!.hanzi, '字1');

      c.flip();
      await c.rate(3);
      expect(c.state.status, ReviewStatus.finished);
      expect((c.state.correct, c.state.wrong), (1, 1));
    },
  );

  test('answers survive a restart: a new session has only the rest', () async {
    await addCards(5);
    final first = await started();
    for (var i = 0; i < 2; i++) {
      first.flip();
      await first.rate(3);
    }
    await first.close();

    final again = await started();
    expect(again.state.total, 3);
    expect(again.state.card!.hanzi, '字2');
  });

  // --- L8: the other modes -------------------------------------------------

  /// Dictionary words 学生, 老师, 你好 as cards that were learned a month ago
  /// and are due now.
  Future<void> addLearnedCards() async {
    for (final id in [1, 3, 5]) {
      final e = (await r.dictionary.byId(id))!;
      final card = await r.cards.create(deck, CardDraft.fromEntry(e));
      await r.reviews.answer(card, 3, ReviewMode.flip, Duration.zero);
    }
    r.clock.now = r.clock.now.add(const Duration(days: 30));
  }

  Future<ReviewSessionCubit> startedIn(
    ReviewMode mode, {
    bool mixed = false,
  }) async {
    final c = ReviewSessionCubit(
      r.reviews,
      r.scheduler,
      clock: r.clock,
      quiz: QuizBuilder(r.dictionary, random: Random(7)),
      random: Random(7),
    );
    addTearDown(c.close);
    await c.start(mode: mode, mixed: mixed);
    return c;
  }

  /// Ratings logged in this session (the month-old ones are excluded).
  Future<List<int>> loggedRatings() async => [
    for (final l in await r.app.select(r.app.reviewLogs).get())
      if (l.reviewedAt == r.clock.now) l.rating,
  ];

  test('typing: xue2sheng1 for 学生 is right and sends rating 3', () async {
    await addLearnedCards();
    final c = await startedIn(ReviewMode.typing);
    expect((c.state.mode, c.state.card!.hanzi), (ReviewMode.typing, '学生'));

    await c.submitTyped('xue2sheng1');
    expect(c.state.status, ReviewStatus.back);
    expect(c.state.typed, PinyinMatch.exact);
    expect(await loggedRatings(), [3]);

    await c.next();
    expect((c.state.status, c.state.card!.hanzi), (ReviewStatus.front, '老师'));
    await c.submitTyped('lao shi'); // no tones
    expect(c.state.typed, PinyinMatch.wrongTone);
    expect(c.state.correct, 2);
  });

  test('choice: a wrong pick sends rating 1 and counts as forgotten', () async {
    await addLearnedCards();
    final c = await startedIn(ReviewMode.choice);
    final q = c.state.question!;
    expect(q.options[q.correctIndex], 'học sinh');

    await c.choose((q.correctIndex + 1) % 4);
    expect(
      (c.state.status, c.state.chosen),
      (ReviewStatus.back, (q.correctIndex + 1) % 4),
    );
    expect(await loggedRatings(), [1]);
    expect(c.state.wrong, 1);
  });

  test('listening asks for the word among 4 hanzi', () async {
    await addLearnedCards();
    final c = await startedIn(ReviewMode.listening);
    final q = c.state.question!;
    expect(q.options[q.correctIndex], '学生');
    await c.choose(q.correctIndex);
    expect(await loggedRatings(), [3]);
  });

  test('new cards are always shown as flip cards', () async {
    await addCards(1);
    final c = await startedIn(ReviewMode.choice);
    expect(c.state.mode, ReviewMode.flip);
    expect(c.state.question, isNull);
  });

  test('mixed: new cards flip, learned cards get one of the 4 modes', () async {
    await addLearnedCards();
    await addCards(1); // new card, queued after the due ones
    final c = await startedIn(ReviewMode.flip, mixed: true);
    final modes = <ReviewMode>[];
    while (c.state.status != ReviewStatus.finished) {
      modes.add(c.state.mode);
      switch (c.state.mode) {
        case ReviewMode.flip:
          c.flip();
          await c.rate(3);
        case ReviewMode.typing:
          await c.submitTyped('x');
          await c.next();
        case ReviewMode.choice || ReviewMode.listening:
          await c.choose(0);
          await c.next();
      }
    }
    expect(modes, hasLength(4));
    expect(modes.last, ReviewMode.flip); // the new card
    expect(ReviewMode.values, containsAll(modes.take(3)));
  });
}
