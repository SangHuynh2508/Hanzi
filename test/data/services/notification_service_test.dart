import 'package:doanmonhoc_hanzi/data/services/notification_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/timezone.dart' as tz;

class _MockPlugin extends Mock implements FlutterLocalNotificationsPlugin {}

class _FakeInitializationSettings extends Fake
    implements InitializationSettings {}

class _FakeNotificationDetails extends Fake implements NotificationDetails {}

class _FakeTzDateTime extends Fake implements tz.TZDateTime {}

class _TestAndroidPlugin extends AndroidFlutterLocalNotificationsPlugin {
  _TestAndroidPlugin({required this.enabled, required this.granted});

  bool enabled;
  bool granted;

  @override
  Future<bool?> areNotificationsEnabled() async => enabled;

  @override
  Future<bool?> requestNotificationsPermission() async => granted;
}

void main() {
  late _MockPlugin plugin;
  late _TestAndroidPlugin android;
  late NotificationService service;
  late tz.TZDateTime? scheduled;

  setUp(() {
    plugin = _MockPlugin();
    android = _TestAndroidPlugin(enabled: true, granted: true);
    scheduled = null;
    when(
      () => plugin.initialize(
        settings: any(named: 'settings'),
        onDidReceiveNotificationResponse: any(
          named: 'onDidReceiveNotificationResponse',
        ),
      ),
    ).thenAnswer((_) async => true);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(android);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(null);
    when(() => plugin.getNotificationAppLaunchDetails())
        .thenAnswer((_) async => const NotificationAppLaunchDetails(false));
    when(() => plugin.cancel(id: any(named: 'id'))).thenAnswer((_) async {});
    when(
      () => plugin.zonedSchedule(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
      ),
    ).thenAnswer((invocation) async {
      scheduled = invocation.namedArguments[#scheduledDate] as tz.TZDateTime;
    });
    service = NotificationService(
      plugin: plugin,
      timezoneName: () async => 'Asia/Ho_Chi_Minh',
    );
  });

  setUpAll(() {
    registerFallbackValue(_FakeInitializationSettings());
    registerFallbackValue(_FakeNotificationDetails());
    registerFallbackValue(_FakeTzDateTime());
  });

  test(
    'requests permission and reports an accepted or denied result',
    () async {
      expect(await service.requestPermission(), isTrue);
      android.granted = false;
      expect(await service.requestPermission(), isFalse);
    },
  );

  test('opens home when a notification launches the app', () async {
    var openedHome = false;
    when(() => plugin.getNotificationAppLaunchDetails())
        .thenAnswer((_) async => const NotificationAppLaunchDetails(true));
    service = NotificationService(
      plugin: plugin,
      timezoneName: () async => 'Asia/Ho_Chi_Minh',
      onNotificationTap: () => openedHome = true,
    );

    await service.init();

    expect(openedHome, isTrue);
  });

  test(
    'schedules minute 1230 as local 20:30 and replaces old reminder first',
    () async {
      await service.scheduleDailyReminder(1230);
      verifyInOrder([
        () => plugin.cancel(id: NotificationService.reminderId),
        () => plugin.zonedSchedule(
          id: NotificationService.reminderId,
          title: 'Hanzi',
          body: 'Bạn có thẻ cần ôn hôm nay',
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        ),
      ]);
      expect(scheduled!.location.name, 'Asia/Ho_Chi_Minh');
      expect((scheduled!.hour, scheduled!.minute), (20, 30));
    },
  );

  test(
    'does not schedule when permission is denied; cancel turns it off',
    () async {
      android.enabled = false;
      await service.init();
      await service.scheduleDailyReminder(1230);
      verifyNever(
        () => plugin.zonedSchedule(
          id: any(named: 'id'),
          payload: null,
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
        ),
      );
      await service.cancelReminder();
      verify(() => plugin.cancel(id: NotificationService.reminderId)).called(1);
    },
  );
}
