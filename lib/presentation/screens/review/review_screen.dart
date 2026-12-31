import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/card_repository.dart';
import '../../../data/repositories/dictionary_repository.dart';
import '../../../data/repositories/quiz_builder.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../data/srs/srs_scheduler.dart';
import '../../state/review/review_session_cubit.dart';
import '../../state/review/review_session_state.dart';
import '../../state/sync/sync_cubit.dart';
import '../../widgets/flip_card.dart';
import 'mode_picker.dart';
import 'modes/choice_view.dart';
import 'modes/listening_view.dart';
import 'modes/typing_view.dart';
import 'review_summary_screen.dart';

/// Phiên ôn: chọn kiểu, rồi hỏi từng thẻ. Lật thẻ chấm bằng 4 nút có khoảng
/// ôn thật của FSRS; ba kiểu còn lại tự chấm. [deckId] null = ôn mọi bộ.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, this.deckId});

  final String? deckId;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final ReviewSessionCubit _cubit = ReviewSessionCubit(
    context.read<ReviewRepository>(),
    context.read<SrsScheduler>(),
    deckId: widget.deckId,
    quiz: QuizBuilder(context.read<DictionaryRepository>()),
  );
  late final SyncCubit _sync;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _sync = context.read<SyncCubit>();
  }

  @override
  void dispose() {
    // Thoát giữa phiên: các thẻ đã chấm cũng cần được đẩy lên.
    final session = _cubit.state;
    if (session.done > 0 && session.status != ReviewStatus.finished) {
      _sync.onReviewCompleted();
    }
    _cubit.close();
    super.dispose();
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.home);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ôn tập')),
      body: SafeArea(
        child: !_started
            ? ModePicker(
                onStart: (mode, {required mixed}) {
                  setState(() => _started = true);
                  _cubit.start(mode: mode, mixed: mixed);
                },
              )
            : BlocConsumer<ReviewSessionCubit, ReviewSessionState>(
                bloc: _cubit,
                listenWhen: (previous, current) =>
                    previous.status != ReviewStatus.finished &&
                    current.status == ReviewStatus.finished,
                listener: (_, _) => _sync.onReviewCompleted(),
                builder: (context, st) => switch (st.status) {
                  ReviewStatus.loading => const LinearProgressIndicator(),
                  ReviewStatus.empty => _Empty(onDone: _leave),
                  ReviewStatus.finished => ReviewSummary(
                    state: st,
                    onDone: _leave,
                  ),
                  ReviewStatus.front ||
                  ReviewStatus.back => _Session(state: st, cubit: _cubit),
                },
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Text(
          'Hôm nay không còn thẻ nào để ôn.',
          style: text.bodyLarge?.copyWith(fontFamily: 'serif'),
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: onDone, child: const Text('Về Trang chủ')),
      ],
    );
  }
}

class _Session extends StatelessWidget {
  const _Session({required this.state, required this.cubit});

  final ReviewSessionState state;
  final ReviewSessionCubit cubit;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final card = state.card!;
    final back = state.status == ReviewStatus.back;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: RatingMarks(ratings: state.ratings, total: state.total),
              ),
              const SizedBox(width: 12),
              Text(
                'còn ${state.total - state.done}',
                style: text.labelLarge?.copyWith(color: s.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(
                key: ValueKey('${card.id}/${state.mode.name}'),
                child: _body(card, back),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(CardItem card, bool back) {
    final q = state.question;
    return switch (state.mode) {
      ReviewMode.choice when q != null => ChoiceView(
        question: q,
        chosen: state.chosen,
        onChoose: cubit.choose,
        onNext: cubit.next,
      ),
      ReviewMode.listening when q != null => ListeningView(
        question: q,
        chosen: state.chosen,
        onChoose: cubit.choose,
        onNext: cubit.next,
      ),
      ReviewMode.typing => TypingView(
        card: card,
        result: state.typed,
        onSubmit: cubit.submitTyped,
        onNext: cubit.next,
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FlipCard(
              flipped: back,
              onTap: cubit.flip,
              front: _Face(child: _Front(card)),
              back: _Face(child: _Back(card)),
            ),
          ),
          const SizedBox(height: 16),
          if (back)
            _RatingBar(intervals: state.intervals, onRate: cubit.rate)
          else
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: cubit.flip,
                child: const Text('Hiện đáp án'),
              ),
            ),
        ],
      ),
    };
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: s.surfaceContainerLowest,
        border: Border.all(color: s.outlineVariant),
        borderRadius: AppTheme.radius,
      ),
      child: child,
    );
  }
}

class _Front extends StatelessWidget {
  const _Front(this.card);

  final CardItem card;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Center(
            // Chữ to theo chiều rộng thẻ; chặn lại để một chữ không chiếm
            // hết màn hình máy tính bảng.
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: FittedBox(
                child: Text(
                  card.hanzi,
                  style: AppTheme.hanL.copyWith(color: s.onSurface),
                ),
              ),
            ),
          ),
        ),
        Text(
          'Chạm để lật',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: s.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Mặt sau là mục từ đầy đủ, như một trang từ điển.
class _Back extends StatelessWidget {
  const _Back(this.card);

  final CardItem card;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              card.hanzi,
              style: AppTheme.hanL.copyWith(color: s.onSurface),
            ),
          ),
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
          const SizedBox(height: 12),
          Divider(color: s.outlineVariant, height: 1),
          const SizedBox(height: 12),
          Text(
            card.meaning,
            style: AppTheme.meaning.copyWith(color: s.onSurface),
          ),
          if (card.example.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              card.example,
              style: text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

class _RatingBar extends StatelessWidget {
  const _RatingBar({required this.intervals, required this.onRate});

  final List<Duration> intervals;
  final Future<void> Function(int) onRate;

  static const _labels = ['Quên', 'Khó', 'Được', 'Dễ'];

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 56),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                foregroundColor: i == 0 ? s.primary : s.onSurface,
              ),
              onPressed: () => onRate(i + 1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_labels[i]),
                  if (i < intervals.length)
                    Text(
                      formatInterval(intervals[i]),
                      style: text.labelSmall?.copyWith(
                        color: s.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "1 phút", "10 phút", "3 giờ", "4 ngày", "2 tháng", "1 năm".
String formatInterval(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes < 1 ? 1 : d.inMinutes} phút';
  if (d.inHours < 24) return '${d.inHours} giờ';
  if (d.inDays < 30) return '${d.inDays} ngày';
  if (d.inDays < 365) return '${d.inDays ~/ 30} tháng';
  return '${d.inDays ~/ 365} năm';
}

/// Dải dấu chấm điểm: mỗi thẻ một vạch; thẻ quên màu son, thẻ nhớ màu mực,
/// thẻ chưa ôn màu đường kẻ.
class RatingMarks extends StatelessWidget {
  const RatingMarks({super.key, required this.ratings, required this.total});

  final List<int> ratings;
  final int total;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Đã ôn ${ratings.length} trên $total thẻ',
      child: CustomPaint(
        size: const Size.fromHeight(4),
        painter: _MarksPainter(
          ratings: ratings,
          total: total,
          again: s.primary,
          known: s.onSurface,
          todo: s.outlineVariant,
        ),
      ),
    );
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter({
    required this.ratings,
    required this.total,
    required this.again,
    required this.known,
    required this.todo,
  });

  final List<int> ratings;
  final int total;
  final Color again, known, todo;

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;
    final gap = total > 40 ? 0.0 : 2.0;
    final w = (size.width - gap * (total - 1)) / total;
    final p = Paint();
    for (var i = 0; i < total; i++) {
      p.color = i >= ratings.length ? todo : (ratings[i] == 1 ? again : known);
      canvas.drawRect(Rect.fromLTWH(i * (w + gap), 0, w, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.ratings.length != ratings.length || old.total != total;
}
