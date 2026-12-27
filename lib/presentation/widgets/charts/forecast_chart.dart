import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import 'chart_frame.dart';

/// Cards coming due per day, from today.
class ForecastChart extends StatelessWidget {
  const ForecastChart(this.forecast, {super.key, required this.today});

  final List<int> forecast;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    String date(int i) {
      final d = DateTime(today.year, today.month, today.day + i);
      return '${d.day}/${d.month}';
    }

    final total = forecast.fold(0, (a, b) => a + b);
    final step = niceStep(forecast.fold(0, max));
    final top = (forecast.fold(0, max) / step).ceil() * step;

    return ChartFrame(
      title: 'Dự báo ${forecast.length} ngày tới',
      note: '$total thẻ sẽ đến hạn. Chạm giữ một cột để xem ngày đó.',
      empty: total == 0
          ? 'Chưa có thẻ nào đến hạn. Học vài từ mới để có dự báo.'
          : null,
      summary: [
        for (final (i, n) in forecast.indexed)
          if (n > 0) '${date(i)}: $n thẻ',
      ].join(', '),
      chart: BarChart(
        BarChartData(
          minY: 0,
          maxY: max(1, top).toDouble(),
          gridData: chartGrid(context, step.toDouble()),
          borderData: chartBaseline(context),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: chartAxis(
              context,
              size: 32,
              interval: step.toDouble(),
              label: (y) => '${y.toInt()}',
            ),
            bottomTitles: chartAxis(
              context,
              size: 28,
              label: (x) => x % 7 == 0 ? date(x.toInt()) : null,
            ),
          ),
          barTouchData: BarTouchData(
            // Bars are thin; let a finger land next to one.
            touchExtraThreshold: const EdgeInsets.symmetric(horizontal: 4),
            allowTouchBarBackDraw: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => s.inverseSurface,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${group.x == 0 ? 'Hôm nay' : date(group.x)}\n'
                '${rod.toY.toInt()} thẻ',
                theme.textTheme.bodySmall!.copyWith(color: s.onInverseSurface),
              ),
            ),
          ),
          barGroups: [
            for (final (i, n) in forecast.indexed)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: n.toDouble(),
                    width: 6,
                    color: AppTheme.chartActual(theme.brightness),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                    // Invisible: makes the whole column touchable.
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: max(1, top).toDouble(),
                      color: Colors.transparent,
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

/// Whole-number axis step (1, 2, 5, 10, 20, 50…) giving at most 4 steps.
int niceStep(int most) {
  for (var power = 1; ; power *= 10) {
    for (final m in [1, 2, 5]) {
      if (most <= 4 * m * power) return m * power;
    }
  }
}
