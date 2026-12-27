import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/deck_repository.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../data/repositories/stats_repository.dart';

part 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._decks, this._reviews, this._stats) : super(const HomeState());

  final DeckRepository _decks;
  final ReviewRepository _reviews;
  final StatsRepository _stats;
  StreamSubscription<List<Deck>>? _sub;
  int _loads = 0;

  /// Call each time Trang chủ is shown: what is due depends on the time, and
  /// watchDecks() fixes "now" when it is opened.
  Future<void> load() async {
    final load = ++_loads;
    final counts = await _reviews.todayCounts();
    final streak = await _stats.streak();
    if (isClosed || load != _loads) return;
    emit(
      HomeState(
        decks: state.decks,
        due: counts.due,
        fresh: counts.fresh,
        streak: streak,
      ),
    );
    unawaited(_sub?.cancel());
    _sub = _decks.watchDecks().listen(
      (decks) => emit(
        HomeState(
          decks: decks,
          due: state.due,
          fresh: state.fresh,
          streak: state.streak,
        ),
      ),
    );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
