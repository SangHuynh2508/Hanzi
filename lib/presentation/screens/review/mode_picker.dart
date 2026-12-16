import 'package:material_ui/material_ui.dart';

/// Chọn kiểu ôn trước khi vào phiên. L7 mới có Lật thẻ; ba kiểu còn lại
/// và Trộn bật ở L8.
class ModePicker extends StatelessWidget {
  const ModePicker({super.key, required this.onStart});

  final VoidCallback onStart;

  static const _later = ['Trắc nghiệm', 'Gõ pinyin', 'Nghe', 'Trộn'];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Text('Kiểu ôn', style: text.headlineSmall),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Lật thẻ'),
              selected: true,
              onSelected: (_) {},
            ),
            for (final m in _later)
              ChoiceChip(label: Text(m), selected: false, onSelected: null),
          ],
        ),
        const SizedBox(height: 8),
        Text('Các kiểu khác sẽ có ở bản sau.', style: muted),
        const SizedBox(height: 32),
        FilledButton(onPressed: onStart, child: const Text('Bắt đầu')),
      ],
    );
  }
}
