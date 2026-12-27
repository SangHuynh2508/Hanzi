import 'package:equatable/equatable.dart';

/// Reviews made [bucketDays] or more days after the card's previous review,
/// up to the next bucket.
typedef ForgettingBucket = ({
  int bucketDays,
  double actual,
  double predicted,
  int n,
});

/// Everything the statistics screen shows, read at one moment.
class StatsSnapshot extends Equatable {
  const StatsSnapshot({
    required this.wordsByHsk,
    required this.streak,
    required this.forecast,
    required this.forgettingCurve,
  });

  /// Key null = outside HSK.
  final Map<int?, int> wordsByHsk;
  final int streak;

  /// Element i = cards due i days from today.
  final List<int> forecast;
  final List<ForgettingBucket> forgettingCurve;

  @override
  List<Object?> get props => [wordsByHsk, streak, forecast, forgettingCurve];
}
