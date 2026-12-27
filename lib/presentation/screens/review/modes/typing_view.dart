import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/pinyin.dart';
import '../../../../data/repositories/card_repository.dart';
import 'choice_view.dart';

/// Gõ pinyin: chữ Hán và nghĩa ở trên, gõ pinyin (có số thanh, có dấu hay
/// không dấu đều được), bấm Kiểm tra.
class TypingView extends StatefulWidget {
  const TypingView({
    super.key,
    required this.card,
    required this.result,
    required this.onSubmit,
    required this.onNext,
  });

  final CardItem card;
  final PinyinMatch? result;
  final ValueChanged<String> onSubmit;
  final VoidCallback onNext;

  @override
  State<TypingView> createState() => _TypingViewState();
}

class _TypingViewState extends State<TypingView> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    if (_input.text.trim().isNotEmpty) widget.onSubmit(_input.text);
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final card = widget.card;
    final result = widget.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    card.hanzi,
                    style: AppTheme.hanL.copyWith(color: s.onSurface),
                  ),
                ),
                Text(
                  card.meaning,
                  textAlign: TextAlign.center,
                  style: AppTheme.meaning.copyWith(color: s.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _input,
                  autofocus: true,
                  enabled: result == null,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: AppTheme.pinyinL,
                  decoration: const InputDecoration(
                    labelText: 'Pinyin',
                    hintText: 'vd: xue2sheng1 hoặc xué shēng',
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: result == null
                      ? const SizedBox.shrink()
                      : Column(
                          key: ValueKey(result),
                          children: [
                            Text(
                              switch (result) {
                                PinyinMatch.exact => 'Đúng',
                                PinyinMatch.wrongTone =>
                                  'Đúng âm, sai thanh điệu',
                                PinyinMatch.wrong => 'Chưa đúng',
                              },
                              style: text.titleMedium?.copyWith(
                                color: result == PinyinMatch.exact
                                    ? s.onSurface
                                    : s.primary,
                              ),
                            ),
                            EntryCaption(card),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 56,
          child: result == null
              ? FilledButton(onPressed: _submit, child: const Text('Kiểm tra'))
              : FilledButton(
                  onPressed: widget.onNext,
                  child: const Text('Tiếp'),
                ),
        ),
      ],
    );
  }
}
