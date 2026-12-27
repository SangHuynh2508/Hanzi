import 'package:material_ui/material_ui.dart';

/// Days in a row with a review.
class StreakCard extends StatelessWidget {
  const StreakCard(this.days, {super.key});

  final int days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$days ngày liên tiếp', style: text.headlineMedium),
          const SizedBox(height: 4),
          Text(
            days == 0
                ? 'Ôn một thẻ hôm nay để bắt đầu chuỗi ngày học.'
                : 'Có ôn ít nhất một thẻ mỗi ngày.',
            style: text.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
