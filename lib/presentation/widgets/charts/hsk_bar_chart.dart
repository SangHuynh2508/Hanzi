import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import 'chart_frame.dart';

/// Words in the learner's decks per HSK level.
class HskBarChart extends StatelessWidget {
  const HskBarChart(this.words, {super.key});

  /// Key null = outside HSK.
  final Map<int?, int> words;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final levels = <int?>[1, 2, 3, 4, 5, 6, if (words[null] != null) null];
    String name(int? level) => level == null ? 'Khác' : 'HSK $level';
    int count(int? level) => words[level] ?? 0;
    final most = levels.map(count).reduce(max);

    return ChartFrame(
      title: 'Số từ theo HSK',
      note: levels.contains(null)
          ? 'Từ có trong các bộ của bạn. "Khác" là từ ngoài HSK.'
          : 'Từ có trong các bộ của bạn.',
      empty: words.isEmpty ? 'Chưa có từ nào. Thêm bộ từ để bắt đầu.' : null,
      summary: [for (final l in levels) '${name(l)}: ${count(l)} từ']
          .join(', '),
      chart: BarChart(
        BarChartData(
          minY: 0,
          // Room above the tallest bar for its number.
          maxY: max(1, most) * 1.2,
          alignment: BarChartAlignment.spaceAround,
          gridData: const FlGridData(show: false),
          borderData: chartBaseline(context),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: chartAxis(
              context,
              size: 28,
              label: (x) => levels[x.toInt()]?.toString() ?? 'Khác',
            ),
          ),
          // The "tooltips" are always on: they print the number on each bar.
          barTouchData: BarTouchData(
            enabled: false,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => Colors.transparent,
              tooltipPadding: EdgeInsets.zero,
              tooltipMargin: 4,
              getTooltipItem: (_, _, rod, _) => BarTooltipItem(
                '${rod.toY.toInt()}',
                theme.textTheme.labelLarge!.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          barGroups: [
            for (final (i, l) in levels.indexed)
              BarChartGroupData(
                x: i,
                showingTooltipIndicators: const [0],
                barRods: [
                  BarChartRodData(
                    toY: count(l).toDouble(),
                    width: 20,
                    color: AppTheme.chartActual(theme.brightness),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
