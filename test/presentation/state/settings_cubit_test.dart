import 'package:doanmonhoc_hanzi/data/services/notification_service.dart';
import 'package:doanmonhoc_hanzi/presentation/state/settings/settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/repos.dart';

class _MockNotifications extends Mock implements NotificationService {}

void main() {
  late TestRepos r;
  late _MockNotifications notifications;
  late SettingsCubit cubit;

  setUp(() async {
    r = await TestRepos.open();
    notifications = _MockNotifications();
    when(() => notifications.init()).thenAnswer((_) async {});
    when(() => notifications.requestPermission()).thenAnswer((_) async => true);
    when(() => notifications.permissionGranted).thenReturn(true);
    when(() => notifications.scheduleDailyReminder(any()))
        .thenAnswer((_) async {});
    when(() => notifications.cancelReminder()).thenAnswer((_) async {});
    cubit = SettingsCubit(r.settings, notifications);
  });
  tearDown(() async {
    await cubit.close();
    await r.close();
  });

  test('setReminder(20:30) schedules minute 1230, null cancels', () async {
    await cubit.setReminder(const TimeOfDay(hour: 20, minute: 30));
    verify(() => notifications.requestPermission()).called(1);
    verify(() => notifications.scheduleDailyReminder(1230)).called(1);
    expect((await r.settings.current()).reminderMinutes, 1230);

    await cubit.setReminder(null);
    verify(() => notifications.cancelReminder()).called(1);
    expect((await r.settings.current()).reminderMinutes, isNull);
  });

  test('restores an existing reminder when the app starts', () async {
    await r.settings.save((await r.settings.current()).withReminder(1230));
    await cubit.close();
    cubit = SettingsCubit(r.settings, notifications);
    await cubit.ready;
    verify(() => notifications.scheduleDailyReminder(1230)).called(1);
  });

  test('keeps reminder and shows guidance when permission is denied', () async {
    when(() => notifications.requestPermission())
        .thenAnswer((_) async => false);
    await cubit.setReminder(const TimeOfDay(hour: 20, minute: 30));
    expect(cubit.state.reminderMinutes, 1230);
    expect(cubit.state.reminderPermissionDenied, isTrue);
    verify(() => notifications.cancelReminder()).called(1);
    verifyNever(() => notifications.scheduleDailyReminder(any()));
  });

  test('follows a reminder that sync or sign-out changes', () async {
    await cubit.ready;
    // Written by the database side, not through the cubit.
    await r.settings.save((await r.settings.current()).withReminder(420));
    await pumpEventQueue();
    verify(() => notifications.scheduleDailyReminder(420)).called(1);
    expect(cubit.state.reminderMinutes, 420);

    await r.app.clearUserData();
    await pumpEventQueue();
    verify(() => notifications.cancelReminder()).called(1);
    expect(cubit.state.reminderMinutes, isNull);
  });

  test('quick successive changes are all kept', () async {
    await Future.wait([
      cubit.setNewPerDay(11),
      cubit.setNewPerDay(12),
      cubit.setRetention(0.85),
      cubit.setTheme(ThemeMode.dark),
    ]);
    final s = await r.settings.current();
    expect(
      (s.newPerDay, s.desiredRetention, s.themeMode),
      (12, 0.85, ThemeMode.dark),
    );
  });
}
