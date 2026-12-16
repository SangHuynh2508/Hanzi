import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/repositories/dictionary_repository.dart';

/// "⿱⺍⿱冖子" -> "⺍ + 冖 + 子". Android fonts have no glyphs for the
/// Ideographic Description Characters (U+2FF0–2FFF), so drop them.
String readableDecomposition(String ids) => ids.runes
    .where((r) => r < 0x2FF0 || r > 0x2FFF)
    .map(String.fromCharCode)
    .join(' + ');

/// One row per character: the character, its Hán-Việt reading, radical,
/// decomposition and meaning.
class HanziBreakdown extends StatelessWidget {
  const HanziBreakdown({super.key, required this.chars});

  final List<HanziInfo> chars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    return Column(
      children: [
        for (final h in chars)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.char, style: AppTheme.hanM.copyWith(color: s.onSurface)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        h.hanVietReadings.isEmpty
                            ? '—'
                            : h.hanVietReadings.toUpperCase(),
                        style: AppTheme.hanVietS.copyWith(color: s.primary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (h.radical.isNotEmpty) 'Bộ ${h.radical}',
                          if (readableDecomposition(h.decomposition).isNotEmpty)
                            readableDecomposition(h.decomposition),
                          if (h.meaning.isNotEmpty) h.meaning,
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: s.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
