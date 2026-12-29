import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_router.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../state/settings/settings_cubit.dart';
import '../../state/sync/sync_cubit.dart';
import '../../state/sync/sync_state.dart';

// D3 thêm "Đăng xuất", D6 thêm "Đồng bộ ngay" vào cuối danh sách này.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SettingsCubit>();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: BlocBuilder<SettingsCubit, AppSettings>(
        builder: (context, s) => ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text('Ôn tập', style: text.titleMedium),
            _RetentionSlider(
              value: s.desiredRetention,
              onChanged: cubit.setRetention,
            ),
            const Divider(),
            _NewPerDay(
              value: s.newPerDay,
              onStep: (d) => cubit.setNewPerDay(cubit.state.newPerDay + d),
            ),
            const Divider(),
            _Reminder(
              minutes: s.reminderMinutes,
              permissionDenied: s.reminderPermissionDenied,
              onChanged: cubit.setReminder,
            ),
            const Divider(),
            const SizedBox(height: 24),
            Text('Giao diện', style: text.titleMedium),
            const SizedBox(height: 12),
            SegmentedButton(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Theo máy')),
                ButtonSegment(value: ThemeMode.light, label: Text('Sáng')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Tối')),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => cubit.setTheme(v.single),
            ),
            const SizedBox(height: 24),
            const Divider(),
            BlocBuilder<SyncCubit, SyncState>(
              builder: (context, sync) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_sync_outlined),
                title: const Text('Đồng bộ ngay'),
                subtitle: Text(
                  sync.pendingCount > 0
                      ? '${sync.statusLabel} · ${sync.pendingCount} mục đang chờ'
                      : sync.statusLabel,
                ),
                onTap: sync.status == SyncStatus.syncing
                    ? null
                    : () => context.read<SyncCubit>().syncNow(),
              ),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout),
              title: const Text('Đăng xuất'),
              onTap: () => _requestSignOut(context),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Nguồn dữ liệu và giấy phép'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.licenses),
            ),
            const Divider(),
          ],
        ),
      ),
    );
  }
}

Future<void> _requestSignOut(BuildContext context) async {
  final sync = context.read<SyncCubit>();
  final pending = await sync.prepareSignOut();
  if (!context.mounted) return;
  var discardPending = false;
  if (pending > 0) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Còn dữ liệu chưa đồng bộ'),
        content: Text(
          'Còn $pending mục chưa được đưa lên đám mây. '
          'Nếu đăng xuất bây giờ, dữ liệu trên thiết bị sẽ bị xoá.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Vẫn đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      sync.cancelSignOut();
      return;
    }
    discardPending = true;
  }
  final success = await sync.confirmSignOut(discardPending: discardPending);
  if (!success && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Không thể đăng xuất lúc này. Hãy thử lại.'),
      ),
    );
  }
}

/// Saves when the finger lifts; the number follows while dragging.
class _RetentionSlider extends StatefulWidget {
  const _RetentionSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_RetentionSlider> createState() => _RetentionSliderState();
}

class _RetentionSliderState extends State<_RetentionSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final value = _dragging ?? widget.value;
    final percent = '${(value * 100).round()}%';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Tỉ lệ ghi nhớ mong muốn', style: text.bodyLarge),
              ),
              Text(percent, style: text.titleMedium),
            ],
          ),
          Slider(
            value: value.clamp(kMinRetention, kMaxRetention),
            min: kMinRetention,
            max: kMaxRetention,
            divisions: 15,
            label: percent,
            semanticFormatterCallback: (v) => '${(v * 100).round()}%',
            onChanged: (v) => setState(() => _dragging = v),
            onChangeEnd: (v) {
              widget.onChanged(v);
              setState(() => _dragging = null);
            },
          ),
          Text(
            'Cao hơn thì nhớ chắc hơn nhưng phải ôn nhiều hơn. '
            'Áp dụng từ lần ôn kế tiếp của mỗi thẻ.',
            style: _muted(context),
          ),
        ],
      ),
    );
  }
}

class _NewPerDay extends StatelessWidget {
  const _NewPerDay({required this.value, required this.onStep});

  final int value;

  /// +1 or -1, so two quick taps count twice.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text('Từ mới mỗi ngày', style: text.bodyLarge)),
          IconButton(
            tooltip: 'Bớt từ mới',
            icon: const Icon(Icons.remove),
            onPressed: value > kMinNewPerDay ? () => onStep(-1) : null,
          ),
          SizedBox(
            width: 40,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: text.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Thêm từ mới',
            icon: const Icon(Icons.add),
            onPressed: value < kMaxNewPerDay ? () => onStep(1) : null,
          ),
        ],
      ),
    );
  }
}

class _Reminder extends StatelessWidget {
  const _Reminder({
    required this.minutes,
    required this.permissionDenied,
    required this.onChanged,
  });

  final int? minutes;
  final bool permissionDenied;
  final ValueChanged<TimeOfDay?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final m = minutes ?? 20 * 60;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      helpText: 'Giờ nhắc ôn',
      cancelText: 'Huỷ',
      confirmText: 'Xong',
      hourLabelText: 'Giờ',
      minuteLabelText: 'Phút',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time != null) onChanged(time);
  }

  @override
  Widget build(BuildContext context) {
    final m = minutes;
    String two(int n) => '$n'.padLeft(2, '0');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Nhắc ôn hằng ngày'),
      subtitle: Text(
        permissionDenied
            ? 'Thông báo đang bị chặn. Hãy bật quyền thông báo trong Cài đặt của thiết bị.'
            : m == null
            ? 'Đang tắt'
            : 'Mỗi ngày lúc ${two(m ~/ 60)}:${two(m % 60)}',
      ),
      onTap: () => _pick(context),
      trailing: Switch(
        value: m != null,
        onChanged: (on) => on ? _pick(context) : onChanged(null),
      ),
    );
  }
}

TextStyle? _muted(BuildContext context) {
  final t = Theme.of(context);
  return t.textTheme.bodyMedium?.copyWith(
    color: t.colorScheme.onSurfaceVariant,
  );
}
