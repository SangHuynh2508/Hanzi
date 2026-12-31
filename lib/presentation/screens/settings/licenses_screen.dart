import 'package:material_ui/material_ui.dart';

/// Attribution required by the dictionary's sources (spec §4).
class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key});

  static const _sources = [
    (
      name: 'CVDICT',
      use: 'Nghĩa tiếng Việt',
      by: 'Phong Phan',
      license: 'CC BY-SA 4.0',
      url: 'github.com/ph0ngp/CVDICT',
    ),
    (
      name: 'CC-CEDICT',
      use: 'Mục từ, pinyin, nghĩa tiếng Anh',
      by: 'Cộng đồng CC-CEDICT, qua MDBG',
      license: 'CC BY-SA 4.0',
      url: 'mdbg.net/chinese/dictionary?page=cc-cedict',
    ),
    (
      name: 'hanviet-pinyin-wordlist',
      use: 'Âm Hán-Việt theo pinyin',
      by: 'Phong Phan',
      license: 'MIT',
      url: 'github.com/ph0ngp/hanviet-pinyin-wordlist',
    ),
    (
      name: 'Unihan',
      use: 'Cặp chữ giản thể và phồn thể, tần suất cách đọc',
      by: 'Unicode Consortium',
      license: 'Unicode License',
      url: 'unicode.org/charts/unihan.html',
    ),
    (
      name: 'Make Me a Hanzi',
      use: 'Bộ thủ và cấu tạo chữ',
      by: 'Shaunak Kishore',
      license: 'LGPL-3.0-or-later',
      url: 'github.com/skishore/makemeahanzi',
    ),
    (
      name: 'complete-hsk-vocabulary',
      use: 'Danh sách từ HSK 1–6',
      by: 'Yanis Zafirópulos',
      license: 'MIT',
      url: 'github.com/drkameleon/complete-hsk-vocabulary',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final muted = text.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Nguồn và giấy phép')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          Text(
            'Từ điển trong app được ghép và chỉnh sửa từ sáu nguồn mở dưới '
            'đây. Bản từ điển đã ghép được chia sẻ theo CC BY-SA 4.0.',
            style: text.bodyLarge?.copyWith(fontFamily: 'serif'),
          ),
          const SizedBox(height: 16),
          for (final s in _sources) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name, style: text.titleMedium),
                  Text(s.use, style: text.bodyMedium),
                  Text('${s.by}. Giấy phép: ${s.license}', style: muted),
                  SelectableText(s.url, style: muted),
                ],
              ),
            ),
          ],
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Giấy phép phần mềm'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                showLicensePage(context: context, applicationName: 'Hanzi'),
          ),
        ],
      ),
    );
  }
}
