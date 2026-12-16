import 'package:material_ui/material_ui.dart';

import '../../state/review/review_session_state.dart';
import 'review_screen.dart';

/// Tổng kết cuối phiên: số thẻ, nhớ / quên, và dải dấu chấm điểm.
class ReviewSummary extends StatelessWidget {
  const ReviewSummary({super.key, required this.state, required this.onDone});

  final ReviewSessionState state;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Text('Xong phiên ôn', style: text.headlineLarge),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Đã ôn ${state.total} thẻ: '),
              TextSpan(
                text: 'nhớ ${state.correct}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const TextSpan(text: ', '),
              TextSpan(
                text: 'quên ${state.wrong}',
                style: TextStyle(color: s.primary, fontWeight: FontWeight.w700),
              ),
              const TextSpan(text: '.'),
            ],
          ),
          style: text.bodyLarge?.copyWith(fontFamily: 'serif'),
        ),
        const SizedBox(height: 16),
        RatingMarks(ratings: state.ratings, total: state.total),
        if (state.wrong > 0) ...[
          const SizedBox(height: 8),
          Text(
            'Thẻ quên sẽ quay lại sau ít phút, ở phiên ôn kế tiếp.',
            style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 32),
        FilledButton(onPressed: onDone, child: const Text('Về Trang chủ')),
      ],
    );
  }
}
