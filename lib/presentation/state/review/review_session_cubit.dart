import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/clock.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../data/srs/srs_scheduler.dart';
import 'review_session_state.dart';

/// One flip-card session over today's queue. Every answer is written at
/// once, so closing the app mid-session loses nothing.
class ReviewSessionCubit extends Cubit<ReviewSessionState> {
  ReviewSessionCubit(
    this._reviews,
    this._scheduler, {
    this.deckId,
    this._clock = const Clock(),
  }) : super(const ReviewSessionState());

  final ReviewRepository _reviews;
  final SrsScheduler _scheduler;
  final Clock _clock;
  final String? deckId;
  DateTime? _shownAt;

  Future<void> start() async {
    final queue = await _reviews.todayQueue(deckId: deckId);
    if (isClosed) return;
    _shownAt = _clock.nowUtc();
    emit(
      ReviewSessionState(
        status: queue.isEmpty ? ReviewStatus.empty : ReviewStatus.front,
        queue: queue,
      ),
    );
  }

  void flip() {
    final card = state.card;
    if (state.status != ReviewStatus.front || card == null) return;
    final now = _clock.nowUtc();
    emit(
      state.copyWith(
        status: ReviewStatus.back,
        intervals: [
          for (var rating = 1; rating <= 4; rating++)
            _scheduler.previewInterval(card.srs, rating, now),
        ],
      ),
    );
  }

  /// [rating]: 1 = Quên, 2 = Khó, 3 = Được, 4 = Dễ.
  Future<void> rate(int rating) async {
    final card = state.card;
    if (state.status != ReviewStatus.back || card == null) return;
    final now = _clock.nowUtc();
    await _reviews.answer(
      card.id,
      rating,
      ReviewMode.flip,
      now.difference(_shownAt ?? now),
    );
    if (isClosed) return;
    _shownAt = _clock.nowUtc();
    final ratings = [...state.ratings, rating];
    emit(
      state.copyWith(
        status: ratings.length == state.total
            ? ReviewStatus.finished
            : ReviewStatus.front,
        ratings: ratings,
        intervals: const [],
      ),
    );
  }
}
