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
    ready = _restoreReminder();
  }

  final SettingsRepository _settings;
  final NotificationService _notifications;
  late final StreamSubscription<AppSettings> _sub;
  late final Future<void> ready;

  /// While saving, the stream may still deliver an older row; the state is
  /// already newer.
  int _saving = 0;
  int _reminderRevision = 0;

  Future<void> setRetention(double v) =>
      _save(state.copyWith(desiredRetention: v));

  Future<void> setNewPerDay(int n) =>
      _save(state.copyWith(newPerDay: n.clamp(kMinNewPerDay, kMaxNewPerDay)));

  Future<void> setTheme(ThemeMode m) => _save(state.copyWith(themeMode: m));

  /// Null turns the reminder off.
  Future<void> setReminder(TimeOfDay? time) async {
    _reminderRevision++;
    final minutes = time == null ? null : time.hour * 60 + time.minute;
    if (minutes == null) {
      await _save(state.withReminder(null));
      try {
        await _notifications.cancelReminder();
      } on Object {
        // Keep the settings UI usable if the platform plugin is unavailable.
      }
      return;
    }
    await _save(state.withReminder(minutes));
    var granted = false;
    try {
      await _notifications.init();
      granted = await _notifications.requestPermission();
    } on Object {
      // Treat platform errors like a denied permission and show guidance.
    }
    if (!granted) emit(state.copyWith(reminderPermissionDenied: true));
    try {
      if (granted) {
        await _notifications.scheduleDailyReminder(minutes);
      } else {
        await _notifications.cancelReminder();
      }
    } on Object {
      // Saving the user's choice must not depend on platform notification APIs.
    }
  }

  Future<void> _restoreReminder() async {
    final revision = _reminderRevision;
    try {
      await _notifications.init();
      if (revision != _reminderRevision) return;
      final saved = await _settings.current();
      if (revision != _reminderRevision) return;
      if (saved.reminderMinutes == null) return;
      if (_notifications.permissionGranted) {
        await _notifications.scheduleDailyReminder(saved.reminderMinutes!);
      } else {
        emit(saved.copyWith(reminderPermissionDenied: true));
      }
    } on Object {
      // A platform plugin failure should not prevent settings from opening.
    }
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
