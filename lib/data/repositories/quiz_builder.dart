import 'dart:math';

import '../../core/utils/pinyin.dart';
import '../models/quiz_question.dart';
import 'card_repository.dart';
import 'dictionary_repository.dart';
import 'review_repository.dart';

export '../models/quiz_question.dart';

/// Builds 4-option questions. Wrong options come first from the other cards
/// of the session, then from dictionary words of the same HSK level, so even
/// a 2-card deck gets 4 distinct options (Review Focus 4).
class QuizBuilder {
  QuizBuilder(this._dictionary, {Random? random})
    : _random = random ?? Random();

  final DictionaryRepository _dictionary;
  final Random _random;

  /// "学生" -> 4 Vietnamese meanings.
  Future<QuizQuestion> meaningChoice(CardItem card, List<CardItem> pool) =>
      _build(card, pool, (c) => c.meaning, (e) => e.meaningVi);

  /// Heard "学生" -> 4 words in hanzi.
  Future<QuizQuestion> hanziChoice(CardItem card, List<CardItem> pool) =>
      _build(card, pool, (c) => c.hanzi, (e) => e.simplified);

  Future<QuizQuestion> _build(
    CardItem card,
    List<CardItem> pool,
    String Function(CardItem) ofCard,
    String Function(DictEntry) ofEntry,
  ) async {
    final answer = ofCard(card);
    final wrong = <String>{};
    void add(String o) {
      if (wrong.length < 3 && o.trim().isNotEmpty && o != answer) wrong.add(o);
    }

    for (final c in [...pool]..shuffle(_random)) {
      if (c.id != card.id) add(ofCard(c));
    }
    if (wrong.length < 3) {
      final level = card.dictEntryId == null
          ? null
          : (await _dictionary.byId(card.dictEntryId!))?.hskLevel;
      final words = await _dictionary.randomSameLevel(
        level,
        count: 12,
        excludeIds: {
          for (final c in [card, ...pool])
            if (c.dictEntryId != null) c.dictEntryId!,
        },
      );
      words.map(ofEntry).forEach(add);
    }
    if (wrong.length < 3) {
      throw StateError('Not enough distinct options for ${card.hanzi}');
    }
    final options = [...wrong, answer]..shuffle(_random);
    return QuizQuestion(
      card: card,
      options: options,
      correctIndex: options.indexOf(answer),
    );
  }
}

/// FSRS rating for an answer: choice/listening right 3, wrong 1; typing
/// exact 3, wrong tone 2, wrong 1. Flip cards are rated by the learner.
int ratingFor(ReviewMode mode, {bool? correct, PinyinMatch? match}) =>
    switch (mode) {
      ReviewMode.typing => switch (match) {
        PinyinMatch.exact => 3,
        PinyinMatch.wrongTone => 2,
        _ => 1,
      },
      ReviewMode.choice || ReviewMode.listening => correct == true ? 3 : 1,
      ReviewMode.flip => throw ArgumentError('flip cards are rated by hand'),
    };
