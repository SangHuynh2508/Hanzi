import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../data/repositories/card_repository.dart';
import '../../../../data/repositories/quiz_builder.dart';

/// Trắc nghiệm: chữ Hán ở trên, 4 nghĩa để chọn. Chọn xong thì hiện mục từ
/// và nút "Tiếp".
class ChoiceView extends StatelessWidget {
  const ChoiceView({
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
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final card = question.card;
    return QuizLayout(
      prompt: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              card.hanzi,
              style: AppTheme.hanL.copyWith(color: s.onSurface),
            ),
          ),
          if (chosen != null) EntryCaption(card),
        ],
      ),
      question: question,
      chosen: chosen,
      onChoose: onChoose,
      onNext: onNext,
      optionStyle: AppTheme.meaning,
    );
  }
}

/// Phần chung của Trắc nghiệm và Nghe: đề ở trên, 4 lựa chọn, nút Tiếp.
class QuizLayout extends StatelessWidget {
  const QuizLayout({
    super.key,
    required this.prompt,
    required this.question,
    required this.chosen,
    required this.onChoose,
    required this.onNext,
    required this.optionStyle,
  });

  final Widget prompt;
  final QuizQuestion question;
  final int? chosen;
  final ValueChanged<int> onChoose;
  final VoidCallback onNext;
  final TextStyle optionStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Lựa chọn nằm sát đáy; nghĩa dài thì cả đề và lựa chọn cùng cuộn.
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Center(child: prompt),
                    ),
                    Column(
                      spacing: 8,
                      children: [
                        for (var i = 0; i < question.options.length; i++)
                          AnswerOption(
                            text: question.options[i],
                            style: optionStyle,
                            result: chosen == null
                                ? null
                                : i == question.correctIndex
                                ? true
                                : i == chosen
                                ? false
                                : null,
                            onTap: chosen == null ? () => onChoose(i) : null,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: chosen == null ? null : onNext,
            child: const Text('Tiếp'),
          ),
        ),
      ],
    );
  }
}

/// Một lựa chọn. [result]: true = đáp án đúng, false = chọn sai, null = chưa
/// chấm hoặc không liên quan. Đổi viền và dấu trong 200 ms.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.text,
    required this.style,
    required this.result,
    required this.onTap,
  });

  final String text;
  final TextStyle style;
  final bool? result;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final color = switch (result) {
      true => s.onSurface,
      false => s.primary,
      null => s.outlineVariant,
    };
    return Material(
      color: switch (result) {
        false => s.primaryContainer,
        _ => s.surfaceContainerLowest,
      },
      borderRadius: AppTheme.radius,
      child: InkWell(
        borderRadius: AppTheme.radius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: AppTheme.radius,
            border: Border.all(color: color, width: result == null ? 1 : 2),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: style.copyWith(
                    color: result == false ? s.primary : s.onSurface,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: switch (result) {
                  true => Icon(
                    Icons.check,
                    key: const ValueKey(1),
                    color: color,
                  ),
                  false => Icon(
                    Icons.close,
                    key: const ValueKey(0),
                    color: color,
                  ),
                  null => const SizedBox(key: ValueKey(2)),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// HÁN-VIỆT · pinyin · nghĩa dưới chữ Hán, hiện sau khi trả lời.
class EntryCaption extends StatelessWidget {
  const EntryCaption(this.card, {super.key, this.showMeaning = false});

  final CardItem card;
  final bool showMeaning;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (card.hanViet.isNotEmpty)
          Text(
            card.hanViet.toUpperCase(),
            style: AppTheme.hanVietL.copyWith(color: s.primary),
          ),
        if (card.pinyin.isNotEmpty)
          Text(
            card.pinyin,
            style: AppTheme.pinyinL.copyWith(color: s.secondary),
          ),
        if (showMeaning)
          Text(
            card.meaning,
            textAlign: TextAlign.center,
            style: AppTheme.meaning.copyWith(color: s.onSurface),
          ),
      ],
    );
  }
}
