import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../data/repositories/deck_repository.dart';

/// Trang chủ theo Figma: "Hôm nay", số thẻ đến hạn, nút ôn, mục lục bộ từ.
// ponytail: đọc thẳng watchDecks(); L9 thay bằng HomeCubit khi có streak,
// từ mới trong ngày và cài đặt.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Stream<List<Deck>> _decks;
  bool? _shown;

  /// watchDecks() tính "đến hạn" theo giờ lúc mở stream, còn tab ẩn vẫn
  /// sống (StatefulShellRoute). Mở lại stream mỗi lần quay về Trang chủ;
  /// tab ẩn có TickerMode tắt.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && _shown != true) {
      _decks = context.read<DeckRepository>().watchDecks();
    }
    _shown = shown;
  }

  static const _weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ nhật',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final text = theme.textTheme;
    final now = DateTime.now();
    final muted = text.bodyMedium?.copyWith(color: s.onSurfaceVariant);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Hanzi',
          style: text.titleLarge?.copyWith(
            fontFamily: 'serif',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: StreamBuilder<List<Deck>>(
        stream: _decks,
        builder: (context, snap) {
          final decks = snap.data;
          final due = decks?.fold<int>(0, (n, d) => n + d.dueCount) ?? 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              Text('Hôm nay', style: text.headlineLarge),
              Text(
                '${_weekdays[now.weekday - 1]}, ${now.day} tháng ${now.month}',
                style: muted,
              ),
              const SizedBox(height: 16),
              if (decks == null)
                const LinearProgressIndicator()
              else if (decks.isEmpty) ...[
                Text(
                  'Chưa có bộ từ nào. Thêm bộ HSK hoặc tự tạo bộ để bắt đầu.',
                  style: text.bodyLarge?.copyWith(fontFamily: 'serif'),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.go(AppRoutes.decks),
                  child: const Text('Thêm bộ từ'),
                ),
              ] else ...[
                Text.rich(
                  due == 0
                      ? const TextSpan(
                          text: 'Hôm nay không còn thẻ nào đến hạn.',
                        )
                      : TextSpan(
                          children: [
                            TextSpan(
                              text: '$due thẻ đến hạn',
                              style: TextStyle(
                                color: s.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text: ' ôn hôm nay, trong ${decks.length} bộ.',
                            ),
                          ],
                        ),
                  style: text.bodyLarge?.copyWith(fontFamily: 'serif'),
                ),
                const SizedBox(height: 20),
                // Phiên ôn thuộc L7; nút để sẵn chỗ theo thiết kế.
                const FilledButton(onPressed: null, child: Text('Ôn ngay')),
                const SizedBox(height: 8),
                Text('Phiên ôn sẽ có ở bản sau.', style: muted),
                const SizedBox(height: 32),
                Text('Mục lục', style: text.titleMedium),
                const SizedBox(height: 4),
                const Divider(),
                for (final d in decks) _TocRow(d),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Tên bộ ........ số đến hạn
class _TocRow extends StatelessWidget {
  const _TocRow(this.deck);

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hasDue = deck.dueCount > 0;
    return InkWell(
      onTap: () => context.go('${AppRoutes.decks}/${deck.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Text(deck.name, style: text.bodyLarge),
            const SizedBox(width: 8),
            Expanded(
              child: CustomPaint(
                size: const Size.fromHeight(2),
                painter: _DotsPainter(s.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              hasDue ? '${deck.dueCount} đến hạn' : '${deck.cardCount} thẻ',
              style: text.labelLarge?.copyWith(
                color: hasDue ? s.primary : s.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (var x = 1.0; x < size.width; x += 5) {
      canvas.drawCircle(Offset(x, size.height / 2), 0.9, p);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}
