import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Một dòng mục từ kiểu từ điển: chữ Hán bên trái; âm Hán-Việt (in hoa,
/// màu son), pinyin nghiêng và nghĩa bên phải; kẻ 1px ở dưới.
class EntryRow extends StatelessWidget {
  const EntryRow({
    super.key,
    required this.hanzi,
    required this.hanViet,
    required this.pinyin,
    required this.meaning,
    this.heroTag,
    this.trailing,
    this.onTap,
  });

  final String hanzi, hanViet, pinyin, meaning;
  final Object? heroTag;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    Widget head = Text(
      hanzi,
      style: AppTheme.hanM.copyWith(color: s.onSurface),
    );
    if (heroTag != null) {
      head = Hero(
        tag: heroTag!,
        child: Material(
          type: MaterialType.transparency,
          // Scales with the flight instead of jumping between two sizes.
          child: FittedBox(child: head),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: s.outlineVariant)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            head,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        if (hanViet.isNotEmpty)
                          TextSpan(
                            text: '${hanViet.toUpperCase()}   ',
                            style: AppTheme.hanVietS.copyWith(color: s.primary),
                          ),
                        TextSpan(
                          text: pinyin,
                          style: AppTheme.pinyinS.copyWith(color: s.secondary),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meaning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.meaning.copyWith(color: s.onSurface),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Nhãn "HSK n" viền mảnh.
class HskTag extends StatelessWidget {
  const HskTag(this.level, {super.key});

  final int level;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: s.outline),
        borderRadius: AppTheme.radius,
      ),
      child: Text(
        'HSK $level',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: s.onSurfaceVariant),
      ),
    );
  }
}
