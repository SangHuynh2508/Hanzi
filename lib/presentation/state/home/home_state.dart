part of 'home_cubit.dart';

class HomeState extends Equatable {
  const HomeState({this.decks, this.due = 0, this.fresh = 0, this.streak = 0});

  /// Null until loaded.
  final List<Deck>? decks;

  /// Cards to review today: seen before and due / never seen.
  final int due, fresh;

  /// Consecutive days with a review.
  final int streak;

  bool get ready => decks != null;
  bool get done => due == 0 && fresh == 0;

  @override
  List<Object?> get props => [decks, due, fresh, streak];
}
