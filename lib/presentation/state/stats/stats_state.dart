part of 'stats_cubit.dart';

class StatsState extends Equatable {
  const StatsState([this.data]);

  /// Null until loaded.
  final StatsSnapshot? data;

  @override
  List<Object?> get props => [data];
}
