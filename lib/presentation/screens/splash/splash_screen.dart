import 'package:material_ui/material_ui.dart';

/// Shown while the dictionary is copied from assets on first launch.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, required this.progress, this.onRetry});

  final double progress;

  /// Set when the copy failed.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('汉字', style: theme.textTheme.displayLarge),
              const SizedBox(height: 8),
              Text('Hanzi', style: theme.textTheme.titleLarge),
              const SizedBox(height: 32),
              if (onRetry == null) ...[
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 8),
                Text(
                  'Đang chuẩn bị từ điển…',
                  style: theme.textTheme.bodySmall,
                ),
              ] else ...[
                const Text(
                  'Không mở được từ điển. Kiểm tra bộ nhớ máy còn trống rồi '
                  'thử lại.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: onRetry, child: const Text('Thử lại')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
