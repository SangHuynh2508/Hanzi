import 'package:equatable/equatable.dart';

import '../../../core/utils/pinyin.dart';
import '../../../data/repositories/card_repository.dart';
import '../../../data/repositories/quiz_builder.dart';
import '../../../data/repositories/review_repository.dart';

/// front = asking; back = answer shown (flip: rate it; other modes: the
/// answer was already graded and saved, waiting for "Tiếp").
enum ReviewStatus { loading, empty, front, back, finished }

class ReviewSessionState extends Equatable {
  const ReviewSessionState({
    this.status = ReviewStatus.loading,
    this.queue = const [],
    this.index = 0,
    this.ratings = const [],
    this.mode = ReviewMode.flip,
    this.intervals = const [],
    this.question,
    this.chosen,
    this.typed,
  });

  final ReviewStatus status;
  final List<CardItem> queue;

  /// Position of the current card in [queue].
  final int index;

  /// Rating given to each answered card, in order (1 = Quên .. 4 = Dễ).
  final List<int> ratings;

  /// How the current card is asked.
  final ReviewMode mode;

  /// Flip, back side: time until the next review for rating 1..4.
  final List<Duration> intervals;

  /// Choice / listening: the question, and the option picked.
  final QuizQuestion? question;
  final int? chosen;

  /// Typing: how the typed pinyin compared.
  final PinyinMatch? typed;

  int get total => queue.length;
  CardItem? get card => index < queue.length ? queue[index] : null;

  /// Cards answered so far.
  int get done => ratings.length;

  /// Answers rated Hard or better / rated Again.
  int get correct => ratings.where((r) => r > 1).length;
  int get wrong => ratings.where((r) => r == 1).length;

  @override
  List<Object?> get props => [
    status,
    queue,
    index,
    ratings,
    mode,
    intervals,
    question,
    chosen,
    typed,
  ];
}
