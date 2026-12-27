import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode, TimeOfDay;

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/notification_service.dart';

/// App-wide settings; the state is the settings themselves.
class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this._settings, this._notifications)
    : super(const AppSettings()) {
    _sub = _settings.watch().listen((s) {
      if (_saving == 0) emit(s);
    });
  }

  final SettingsRepository _settings;
  final NotificationService _notifications;
  late final StreamSubscription<AppSettings> _sub;

  /// While saving, the stream may still deliver an older row; the state is
  /// already newer.
  int _saving = 0;

  Future<void> setRetention(double v) =>
      _save(state.copyWith(desiredRetention: v));

  Future<void> setNewPerDay(int n) =>
      _save(state.copyWith(newPerDay: n.clamp(kMinNewPerDay, kMaxNewPerDay)));

  Future<void> setTheme(ThemeMode m) => _save(state.copyWith(themeMode: m));

  /// Null turns the reminder off.
  Future<void> setReminder(TimeOfDay? time) async {
    final minutes = time == null ? null : time.hour * 60 + time.minute;
    await _save(state.withReminder(minutes));
    await (minutes == null
        ? _notifications.cancelReminder()
        : _notifications.scheduleDailyReminder(minutes));
  }

  Future<void> _save(AppSettings s) async {
    emit(s);
    _saving++;
    try {
      await _settings.save(s);
    } finally {
      _saving--;
    }
  }

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
