import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/stats_snapshot.dart';
import '../../../data/repositories/stats_repository.dart';

part 'stats_state.dart';

class StatsCubit extends Cubit<StatsState> {
  StatsCubit(this._stats) : super(const StatsState());

  final StatsRepository _stats;
  int _loads = 0;

  /// Call each time Thống kê is shown.
  Future<void> load() async {
    final load = ++_loads;
    final data = await _stats.snapshot();
    if (!isClosed && load == _loads) emit(StatsState(data));
  }
}
