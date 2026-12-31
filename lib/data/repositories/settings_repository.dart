import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../core/utils/clock.dart';
import '../db/app_database.dart';

const double kMinRetention = 0.80;
const double kMaxRetention = 0.95;
const int kMinNewPerDay = 1;
const int kMaxNewPerDay = 100;

class AppSettings extends Equatable {
  const AppSettings({
    this.desiredRetention = 0.9,
    this.newPerDay = 10,
    this.reminderMinutes,
    this.themeMode = ThemeMode.system,
    this.reminderPermissionDenied = false,
  });

  /// Share of cards the learner wants to still remember when they come due.
  final double desiredRetention;
  final int newPerDay;

  /// Minutes after local midnight; null = no reminder.
  final int? reminderMinutes;
  final ThemeMode themeMode;

  /// Transient UI guidance; this value is not persisted to the settings row.
  final bool reminderPermissionDenied;

  /// [reminderMinutes] is kept; use [withReminder] to change or clear it.
  AppSettings copyWith({
    double? desiredRetention,
    int? newPerDay,
    ThemeMode? themeMode,
    bool? reminderPermissionDenied,
  }) => AppSettings(
    desiredRetention: desiredRetention ?? this.desiredRetention,
    newPerDay: newPerDay ?? this.newPerDay,
    reminderMinutes: reminderMinutes,
    themeMode: themeMode ?? this.themeMode,
    reminderPermissionDenied:
        reminderPermissionDenied ?? this.reminderPermissionDenied,
  );

  AppSettings withReminder(int? minutes) => AppSettings(
    desiredRetention: desiredRetention,
    newPerDay: newPerDay,
    reminderMinutes: minutes,
    themeMode: themeMode,
    reminderPermissionDenied: false,
  );

  @override
  List<Object?> get props => [
    desiredRetention,
    newPerDay,
    reminderMinutes,
    themeMode,
    reminderPermissionDenied,
  ];
}

/// The single settings row (id 1), created with the database.
class SettingsRepository {
  SettingsRepository(this._db, {this._clock = const Clock()});

  final AppDatabase _db;
  final Clock _clock;

  Stream<AppSettings> watch() =>
      _db.select(_db.settings).watchSingle().map(_fromRow);

  Future<AppSettings> current() async =>
      _fromRow(await _db.select(_db.settings).getSingle());

  /// Out-of-range values are clamped.
  Future<void> save(AppSettings s) => _db
      .update(_db.settings)
      .write(
        SettingsCompanion(
          desiredRetention: Value(
            s.desiredRetention.clamp(kMinRetention, kMaxRetention),
          ),
          newPerDay: Value(s.newPerDay.clamp(kMinNewPerDay, kMaxNewPerDay)),
          reminderMinutes: Value(s.reminderMinutes),
          themeMode: Value(s.themeMode.name),
          updatedAt: Value(_clock.nowUtc()),
          dirty: const Value(true),
        ),
      );

  static AppSettings _fromRow(Setting r) => AppSettings(
    desiredRetention: r.desiredRetention,
    newPerDay: r.newPerDay,
    reminderMinutes: r.reminderMinutes,
    themeMode: ThemeMode.values.asNameMap()[r.themeMode] ?? ThemeMode.system,
  );
}
