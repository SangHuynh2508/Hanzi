import 'package:equatable/equatable.dart';

import '../../../data/repositories/card_repository.dart';

enum ReviewStatus { loading, empty, front, back, finished }

class ReviewSessionState extends Equatable {
  const ReviewSessionState({
    this.status = ReviewStatus.loading,
    this.queue = const [],
    this.ratings = const [],
    this.intervals = const [],
  });

  final ReviewStatus status;
  final List<CardItem> queue;

  /// Rating given to each answered card, in order (1 = Quên .. 4 = Dễ).
  final List<int> ratings;

  /// Time until the next review for rating 1..4, shown under the buttons.
  final List<Duration> intervals;

  /// Cards answered so far; also the index of the current card.
  int get done => ratings.length;

  /// Answers rated Hard or better / rated Again.
  int get correct => ratings.where((r) => r > 1).length;
  int get wrong => ratings.where((r) => r == 1).length;

  int get total => queue.length;
  CardItem? get card => done < queue.length ? queue[done] : null;

  ReviewSessionState copyWith({
    ReviewStatus? status,
    List<CardItem>? queue,
    List<int>? ratings,
    List<Duration>? intervals,
  }) => ReviewSessionState(
    status: status ?? this.status,
    queue: queue ?? this.queue,
    ratings: ratings ?? this.ratings,
    intervals: intervals ?? this.intervals,
  );

  @override
  List<Object?> get props => [status, queue, ratings, intervals];
}
