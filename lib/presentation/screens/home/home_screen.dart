import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../data/repositories/deck_repository.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../state/home/home_cubit.dart';
import '../../state/sync/sync_cubit.dart';
import '../../state/sync/sync_state.dart';

/// Trang chủ theo Figma: "Hôm nay", số thẻ cần ôn, nút ôn, mục lục bộ từ.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (c) => HomeCubit(
      c.read<DeckRepository>(),
      c.read<ReviewRepository>(),
      c.read<StatsRepository>(),
    ),
    child: const _HomeView(),
  );
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  bool? _shown;

  /// Tab ẩn vẫn sống (StatefulShellRoute) và có TickerMode tắt; tải lại mỗi
  /// lần quay về Trang chủ.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && _shown != true) context.read<HomeCubit>().load();
    _shown = shown;
  }

  Future<void> _open(String route) async {
    await context.push(route);
    if (mounted) await context.read<HomeCubit>().load();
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
        // D6 đặt biểu tượng đồng bộ trước nút này.
        actions: [
          BlocBuilder<SyncCubit, SyncState>(
            builder: (context, sync) => IconButton(
              tooltip: sync.statusLabel,
              onPressed: () => context.read<SyncCubit>().syncNow(),
              icon: Badge(
                isLabelVisible: sync.pendingCount > 0,
                label: Text('${sync.pendingCount}'),
                child: Icon(_syncIcon(sync)),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(AppRoutes.settings),
          ),
        ],
      ),
      body: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, home) {
          final decks = home.decks;
          final parts = [
            if (home.due > 0) '${home.due} thẻ cần ôn',
            if (home.fresh > 0) '${home.fresh} từ mới',
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              Text('Hôm nay', style: text.headlineLarge),
              Text(
                '${_weekdays[now.weekday - 1]}, ${now.day} tháng ${now.month}',
                style: muted,
              ),
              if (home.streak > 0)
                Text('Đã ôn ${home.streak} ngày liên tiếp', style: muted),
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
                  home.done
                      ? const TextSpan(text: 'Hôm nay đã ôn xong.')
                      : TextSpan(
                          children: [
                            TextSpan(
                              text: parts.join(' và '),
                              style: TextStyle(
                                color: s.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(
                              text: ' hôm nay, trong ${decks.length} bộ.',
                            ),
                          ],
                        ),
                  style: text.bodyLarge?.copyWith(fontFamily: 'serif'),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: home.done ? null : () => _open(AppRoutes.review),
                  child: const Text('Ôn ngay'),
                ),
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

IconData _syncIcon(SyncState sync) => switch (sync.status) {
  SyncStatus.idle => Icons.cloud_outlined,
  SyncStatus.syncing => Icons.sync,
  SyncStatus.ok =>
    sync.isSynced ? Icons.cloud_done_outlined : Icons.cloud_outlined,
  SyncStatus.offline => Icons.cloud_off_outlined,
  SyncStatus.error => Icons.cloud_off_outlined,
};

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
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) => Row(
                  children: [
                    ConstrainedBox(
                      // Tên dài thì cắt bớt, vẫn chừa chỗ cho vài dấu chấm.
                      constraints: BoxConstraints(maxWidth: box.maxWidth - 24),
                      child: Text(
                        deck.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyLarge,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomPaint(
                        size: const Size.fromHeight(2),
                        painter: _DotsPainter(s.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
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
