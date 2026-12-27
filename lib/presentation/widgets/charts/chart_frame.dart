import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// Title, one line of explanation, then the chart or [empty].
class ChartFrame extends StatelessWidget {
  const ChartFrame({
    super.key,
    required this.title,
    required this.note,
    required this.summary,
    required this.chart,
    this.legend,
    this.empty,
    this.height = 200,
  });

  final String title, note;

  /// The chart's numbers in words, for screen readers.
  final String summary;
  final Widget chart;
  final Widget? legend;

  /// Shown instead of the chart when there is nothing to draw.
  final String? empty;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = text.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleMedium),
          const SizedBox(height: 4),
          if (empty != null)
            Text(empty!, style: muted)
          else ...[
            Text(note, style: muted),
            if (legend != null) ...[const SizedBox(height: 12), legend!],
            const SizedBox(height: 16),
            Semantics(
              label: summary,
              child: ExcludeSemantics(
                child: SizedBox(height: height, child: chart),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

TextStyle chartLabelStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall!
        .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

/// Axis labels; [label] returns null where nothing should be written.
AxisTitles chartAxis(
  BuildContext context, {
  required double size,
  required String? Function(double value) label,
  double interval = 1,
}) => AxisTitles(
  sideTitles: SideTitles(
    showTitles: true,
    reservedSize: MediaQuery.textScalerOf(context).scale(size),
    interval: interval,
    getTitlesWidget: (value, meta) {
      final s = label(value);
      if (s == null) return const SizedBox.shrink();
      return SideTitleWidget(
        meta: meta,
        child: Text(s, style: chartLabelStyle(context)),
      );
    },
  ),
);

/// The line the values stand on.
FlBorderData chartBaseline(BuildContext context) => FlBorderData(
  border: Border(
    bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
  ),
);

FlGridData chartGrid(BuildContext context, double interval) => FlGridData(
  drawVerticalLine: false,
  horizontalInterval: interval,
  getDrawingHorizontalLine: (_) => FlLine(
    color: Theme.of(context).colorScheme.outlineVariant,
    strokeWidth: 1,
  ),
);
