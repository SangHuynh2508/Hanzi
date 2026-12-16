import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../data/repositories/quiz_builder.dart';
import '../../../../data/services/tts_service.dart';
import 'choice_view.dart';

/// Nghe: tự đọc từ khi hiện, chọn đúng chữ Hán trong 4 từ. Máy không có
/// giọng tiếng Trung thì hiện pinyin thay cho tiếng.
class ListeningView extends StatefulWidget {
  const ListeningView({
    super.key,
    required this.question,
    required this.chosen,
    required this.onChoose,
    required this.onNext,
  });

  final QuizQuestion question;
  final int? chosen;
  final ValueChanged<int> onChoose;
  final VoidCallback onNext;

  @override
  State<ListeningView> createState() => _ListeningViewState();
}

class _ListeningViewState extends State<ListeningView> {
  bool _noVoice = false;

  @override
  void initState() {
    super.initState();
    _speak();
  }

  Future<void> _speak() async {
    final ok = await context.read<TtsService>().speak(
      widget.question.card.hanzi,
    );
    if (mounted && !ok) setState(() => _noVoice = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final card = widget.question.card;
    final answered = widget.chosen != null;
    return QuizLayout(
      prompt: Column(
        children: [
          IconButton.outlined(
            iconSize: 40,
            padding: const EdgeInsets.all(20),
            tooltip: 'Nghe lại',
            onPressed: _speak,
            icon: const Icon(Icons.volume_up),
          ),
          const SizedBox(height: 12),
          if (answered) ...[
            Text(card.hanzi, style: AppTheme.hanM.copyWith(color: s.onSurface)),
            EntryCaption(card, showMeaning: true),
          ] else if (_noVoice) ...[
            Text(
              'Máy chưa có giọng đọc tiếng Trung, đọc pinyin thay:',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
            ),
            Text(
              card.pinyin,
              style: AppTheme.pinyinL.copyWith(color: s.secondary),
            ),
          ] else
            Text(
              'Nghe và chọn từ đúng',
              style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
            ),
        ],
      ),
      question: widget.question,
      chosen: widget.chosen,
      onChoose: widget.onChoose,
      onNext: widget.onNext,
      optionStyle: AppTheme.hanS,
    );
  }
}
