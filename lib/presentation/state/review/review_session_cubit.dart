import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/clock.dart';
import '../../../core/utils/pinyin.dart';
import '../../../data/repositories/quiz_builder.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../data/srs/srs_scheduler.dart';
import 'review_session_state.dart';

/// One review session over today's queue. Every answer is written at once,
/// so closing the app mid-session loses nothing.
class ReviewSessionCubit extends Cubit<ReviewSessionState> {
  ReviewSessionCubit(
    this._reviews,
    this._scheduler, {
    this.deckId,
    this._clock = const Clock(),
    this._quiz,
    Random? random,
  }) : _random = random ?? Random(),
       super(const ReviewSessionState());

  final ReviewRepository _reviews;
  final SrsScheduler _scheduler;
  final Clock _clock;
  final QuizBuilder? _quiz;
  final Random _random;
  final String? deckId;
  ReviewMode _picked = ReviewMode.flip;
  bool _mixed = false;
  DateTime? _shownAt;

  /// [mixed] (Trộn): each learned card gets a random mode. New cards are
  /// always flip cards: there is nothing to test yet.
  Future<void> start({
    ReviewMode mode = ReviewMode.flip,
    bool mixed = false,
  }) async {
    _picked = mode;
    _mixed = mixed;
    final queue = await _reviews.todayQueue(deckId: deckId);
    if (isClosed) return;
    if (queue.isEmpty) {
      emit(const ReviewSessionState(status: ReviewStatus.empty));
      return;
    }
    emit(ReviewSessionState(queue: queue));
    await _present(0);
  }

  void flip() {
    final card = state.card;
    if (state.mode != ReviewMode.flip ||
        state.status != ReviewStatus.front ||
        card == null) {
      return;
    }
    final now = _clock.nowUtc();
    emit(
      _copy(
        status: ReviewStatus.back,
        intervals: [
          for (var rating = 1; rating <= 4; rating++)
            _scheduler.previewInterval(card.srs, rating, now),
        ],
      ),
    );
  }

  /// Flip cards. [rating]: 1 = Quên, 2 = Khó, 3 = Được, 4 = Dễ.
  Future<void> rate(int rating) async {
    if (state.mode != ReviewMode.flip || state.status != ReviewStatus.back) {
      return;
    }
    if (!await _save(rating)) return;
    await _present(state.index + 1);
  }

  /// Choice / listening: picks option [i]; graded and saved at once.
  Future<void> choose(int i) async {
    final q = state.question;
    if (q == null || state.status != ReviewStatus.front) return;
    final rating = ratingFor(state.mode, correct: i == q.correctIndex);
    if (!await _save(rating)) return;
    emit(_copy(status: ReviewStatus.back, chosen: i));
  }

  /// Typing: checks [input] against the card's pinyin; saved at once.
  Future<void> submitTyped(String input) async {
    final card = state.card;
    if (state.mode != ReviewMode.typing ||
        state.status != ReviewStatus.front ||
        card == null) {
      return;
    }
    final match = comparePinyin(input, card.pinyin);
    if (!await _save(ratingFor(ReviewMode.typing, match: match))) return;
    emit(_copy(status: ReviewStatus.back, typed: match));
  }

  /// After a graded answer: on to the next card.
  Future<void> next() async {
    if (state.mode == ReviewMode.flip || state.status != ReviewStatus.back) {
      return;
    }
    await _present(state.index + 1);
  }

  /// Writes the answer for the current card; false if the cubit closed.
  Future<bool> _save(int rating) async {
    final card = state.card!;
    final now = _clock.nowUtc();
    await _reviews.answer(
      card.id,
      rating,
      state.mode,
      now.difference(_shownAt ?? now),
    );
    if (isClosed) return false;
    emit(_copy(ratings: [...state.ratings, rating]));
    return true;
  }

  Future<void> _present(int index) async {
    if (index >= state.total) {
      emit(_copy(status: ReviewStatus.finished, index: index));
      return;
    }
    final card = state.queue[index];
    var mode = card.srs.lastReview == null
        ? ReviewMode.flip
        : _mixed
        ? ReviewMode.values[_random.nextInt(ReviewMode.values.length)]
        : _picked;
    if (mode == ReviewMode.typing && card.pinyin.isEmpty) {
      mode = ReviewMode.flip;
    }
    QuizQuestion? question;
    final quiz = _quiz;
    if (mode == ReviewMode.choice || mode == ReviewMode.listening) {
      try {
        question = await switch (mode) {
          ReviewMode.choice => quiz?.meaningChoice(card, state.queue),
          _ => quiz?.hanziChoice(card, state.queue),
        };
      } on StateError {
        question = null; // too few distinct options: ask it as a flip card
      }
      if (question == null) mode = ReviewMode.flip;
    }
    if (isClosed) return;
    _shownAt = _clock.nowUtc();
    emit(
      ReviewSessionState(
        status: ReviewStatus.front,
        queue: state.queue,
        index: index,
        ratings: state.ratings,
        mode: mode,
        question: question,
      ),
    );
  }

  ReviewSessionState _copy({
    ReviewStatus? status,
    int? index,
    List<int>? ratings,
    List<Duration>? intervals,
    int? chosen,
    PinyinMatch? typed,
  }) => ReviewSessionState(
    status: status ?? state.status,
    queue: state.queue,
    index: index ?? state.index,
    ratings: ratings ?? state.ratings,
    mode: state.mode,
    intervals: intervals ?? state.intervals,
    question: state.question,
    chosen: chosen ?? state.chosen,
    typed: typed ?? state.typed,
  );
}
