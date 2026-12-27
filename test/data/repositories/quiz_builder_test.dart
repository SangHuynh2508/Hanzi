import 'dart:math';

import 'package:doanmonhoc_hanzi/core/utils/pinyin.dart';
import 'package:doanmonhoc_hanzi/data/repositories/card_repository.dart';
import 'package:doanmonhoc_hanzi/data/repositories/quiz_builder.dart';
import 'package:doanmonhoc_hanzi/data/repositories/review_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repos.dart';

void main() {
  late TestRepos r;
  late QuizBuilder quiz;
  late List<CardItem> pool;

  setUp(() async {
    r = await TestRepos.open();
    quiz = QuizBuilder(r.dictionary, random: Random(1));
    final deck = await r.decks.create('A', '');
    for (final id in [1, 3]) {
      await r.cards.create(
        deck,
        CardDraft.fromEntry((await r.dictionary.byId(id))!),
      );
    }
    pool = await r.cards.watchCards(deck).first; // 学生, 老师
  });
  tearDown(() => r.close());

  void expectFourWithOneAnswer(QuizQuestion q, String answer) {
    expect(q.options, hasLength(4));
    expect(q.options.toSet(), hasLength(4), reason: 'options are distinct');
    expect(q.options[q.correctIndex], answer);
    expect(q.options.where((o) => o == answer), hasLength(1));
  }

  test('a 2-card pool still gives 4 distinct meanings, one correct', () async {
    final q = await quiz.meaningChoice(pool.first, pool);
    expect(q.card, pool.first);
    expectFourWithOneAnswer(q, 'học sinh');
  });

  test('hanziChoice gives 4 distinct words, one correct', () async {
    final q = await quiz.hanziChoice(pool[1], pool);
    expectFourWithOneAnswer(q, '老师');
  });

  test('the correct answer is not always in the same place', () async {
    final places = {
      for (var i = 0; i < 12; i++)
        (await quiz.meaningChoice(pool.first, pool)).correctIndex,
    };
    expect(places.length, greaterThan(1));
  });

  test('ratingFor maps answers to FSRS ratings', () {
    expect(ratingFor(ReviewMode.choice, correct: true), 3);
    expect(ratingFor(ReviewMode.choice, correct: false), 1);
    expect(ratingFor(ReviewMode.listening, correct: false), 1);
    expect(ratingFor(ReviewMode.typing, match: PinyinMatch.exact), 3);
    expect(ratingFor(ReviewMode.typing, match: PinyinMatch.wrongTone), 2);
    expect(ratingFor(ReviewMode.typing, match: PinyinMatch.wrong), 1);
  });
}
