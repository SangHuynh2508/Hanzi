import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/stats_snapshot.dart';
import 'chart_frame.dart';

/// Recall by days since the last review: what happened against what FSRS
/// predicted.
class ForgettingCurveChart extends StatelessWidget {
  const ForgettingCurveChart(this.curve, {super.key});

  final List<ForgettingBucket> curve;

  static const _labels = {
    0: '0',
    1: '1',
    2: '2',
    3: '3–4',
    5: '5–7',
    8: '8–14',
    15: '15–30',
    31: '>30',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final actual = AppTheme.chartActual(theme.brightness);
    final predicted = AppTheme.chartPredicted(theme.brightness);
    final days = _labels.keys.toList();
    double x(ForgettingBucket b) => days.indexOf(b.bucketDays).toDouble();
    String percent(double v) => '${(v * 100).round()}%';

    LineChartBarData line(
      double Function(ForgettingBucket) y,
      Color color, {
      bool dashed = false,
    }) => LineChartBarData(
      spots: [for (final b in curve) FlSpot(x(b), y(b))],
      color: color,
      dashArray: dashed ? const [6, 4] : null,
      dotData: FlDotData(
        getDotPainter: (_, _, _, _) => FlDotCirclePainter(
          radius: 4,
          color: color,
          strokeWidth: 2,
          strokeColor: s.surface,
        ),
      ),
    );

    return ChartFrame(
      title: 'Đường cong lãng quên',
      note:
          'Tỉ lệ còn nhớ, theo số ngày kể từ lần ôn trước. '
          'Chạm giữ một điểm để xem số lượt ôn.',
      empty: curve.isEmpty
          ? 'Cần ôn lại ít nhất một thẻ lần thứ hai mới vẽ được.'
          : null,
      summary: [
        for (final b in curve)
          '${_labels[b.bucketDays]} ngày: thực tế ${percent(b.actual)}, '
              'dự đoán ${percent(b.predicted)}, ${b.n} lượt ôn',
      ].join('; '),
      legend: Wrap(
        spacing: 20,
        runSpacing: 4,
        children: [
          _Key(actual, 'Thực tế'),
          _Key(predicted, 'FSRS dự đoán', dashed: true),
        ],
      ),
      chart: LineChart(
        LineChartData(
          minX: 0,
          maxX: days.length - 1,
          minY: 0,
          maxY: 1,
          gridData: chartGrid(context, 0.25),
          borderData: chartBaseline(context),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: chartAxis(
              context,
              size: 40,
              interval: 0.25,
              label: percent,
            ),
            bottomTitles: chartAxis(
              context,
              size: 28,
              label: (v) => _labels[days[v.toInt()]],
            ),
          ),
          lineTouchData: LineTouchData(
            // Half the gap between two points on a wide phone.
            touchSpotThreshold: 32,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => s.inverseSurface,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 180,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    spot.barIndex == 1
                        ? 'Thực tế ${percent(spot.y)} '
                              '(${curve[spot.spotIndex].n} lượt)'
                        : 'Dự đoán ${percent(spot.y)}',
                    theme.textTheme.bodySmall!.copyWith(
                      color: s.onInverseSurface,
                    ),
                  ),
              ],
            ),
          ),
          // Actual last, so it is drawn on top.
          lineBarsData: [
            line((b) => b.predicted, predicted, dashed: true),
            line((b) => b.actual, actual),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.color, this.label, {this.dashed = false});

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < (dashed ? 2 : 1); i++)
        Container(
          width: dashed ? 8 : 20,
          height: 2,
          margin: EdgeInsets.only(right: dashed && i == 0 ? 4 : 8),
          color: color,
        ),
      Text(label, style: chartLabelStyle(context)),
    ],
  );
}
