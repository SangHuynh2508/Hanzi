import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/models/stats_snapshot.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../state/stats/stats_cubit.dart';
import '../../widgets/charts/forecast_chart.dart';
import '../../widgets/charts/forgetting_curve_chart.dart';
import '../../widgets/charts/hsk_bar_chart.dart';
import '../../widgets/charts/streak_card.dart';
import '../../widgets/skeleton_list.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (c) => StatsCubit(c.read<StatsRepository>()),
    child: const _StatsLoader(),
  );
}

class _StatsLoader extends StatefulWidget {
  const _StatsLoader();

  @override
  State<_StatsLoader> createState() => _StatsLoaderState();
}

class _StatsLoaderState extends State<_StatsLoader> {
  bool? _shown;

  /// Tab ẩn vẫn sống và có TickerMode tắt; tải lại mỗi lần mở tab.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && _shown != true) context.read<StatsCubit>().load();
    _shown = shown;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Thống kê')),
    body: BlocBuilder<StatsCubit, StatsState>(
      builder: (_, s) =>
          s.data == null ? const SkeletonList() : StatsView(s.data!),
    ),
  );
}

class StatsView extends StatelessWidget {
  const StatsView(this.data, {super.key});

  final StatsSnapshot data;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StreakCard(data.streak),
        const Divider(),
        HskBarChart(data.wordsByHsk),
        const Divider(),
        ForecastChart(data.forecast, today: DateTime.now()),
        const Divider(),
        ForgettingCurveChart(data.forgettingCurve),
      ],
    ),
  );
}
