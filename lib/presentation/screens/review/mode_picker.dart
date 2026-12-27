import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/review_repository.dart';

/// Chọn kiểu ôn trước khi vào phiên. Thẻ mới luôn là Lật thẻ, dù chọn gì.
class ModePicker extends StatefulWidget {
  const ModePicker({super.key, required this.onStart});

  /// [mixed] = Trộn: mỗi thẻ đã học được hỏi bằng một kiểu ngẫu nhiên.
  final void Function(ReviewMode mode, {required bool mixed}) onStart;

  @override
  State<ModePicker> createState() => _ModePickerState();
}

class _ModePickerState extends State<ModePicker> {
  static const _options = [
    (ReviewMode.flip, 'Lật thẻ'),
    (ReviewMode.choice, 'Trắc nghiệm'),
    (ReviewMode.typing, 'Gõ pinyin'),
    (ReviewMode.listening, 'Nghe'),
    (null, 'Trộn'),
  ];

  /// Index in [_options].
  int _picked = 0;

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
            for (var i = 0; i < _options.length; i++)
              ChoiceChip(
                label: Text(_options[i].$2),
                selected: _picked == i,
                onSelected: (_) => setState(() => _picked = i),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Từ mới luôn được hỏi bằng Lật thẻ.', style: muted),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: () {
            final mode = _options[_picked].$1;
            widget.onStart(mode ?? ReviewMode.flip, mixed: mode == null);
          },
          child: const Text('Bắt đầu'),
        ),
      ],
    );
  }
}
