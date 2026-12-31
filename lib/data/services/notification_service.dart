import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules the learner's daily review reminder on the device.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    Future<String> Function()? timezoneName,
    this.onNotificationTap,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _timezoneName = timezoneName ?? _deviceTimezoneName;

  static const reminderId = 4101;
  static const channelId = 'daily_review_reminder';
  static const channelName = 'Nhắc ôn hằng ngày';

  final FlutterLocalNotificationsPlugin _plugin;
  final Future<String> Function() _timezoneName;
  final void Function()? onNotificationTap;
  Future<void>? _initializing;
  bool _permissionGranted = true;

  bool get permissionGranted => _permissionGranted;

  Future<void> init() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(await _timezoneName()));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (_) => onNotificationTap?.call(),
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    _permissionGranted = await android?.areNotificationsEnabled() ?? true;
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      onNotificationTap?.call();
    }
  }

  Future<bool> requestPermission() async {
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      _permissionGranted =
          await android.requestNotificationsPermission() ?? false;
    } else if (ios != null) {
      _permissionGranted =
          await ios.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    }
    return _permissionGranted;
  }

  Future<void> scheduleDailyReminder(int minutesOfDay) async {
    await init();
    if (!_permissionGranted) return;
    if (minutesOfDay < 0 || minutesOfDay >= 24 * 60) {
      throw ArgumentError.value(minutesOfDay, 'minutesOfDay');
    }
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      minutesOfDay ~/ 60,
      minutesOfDay % 60,
    );
    if (!next.isAfter(now)) {
      next = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        minutesOfDay ~/ 60,
        minutesOfDay % 60,
      );
    }
    await _plugin.cancel(id: reminderId);
    await _plugin.zonedSchedule(
      id: reminderId,
      title: 'Hanzi',
      body: 'Bạn có thẻ cần ôn hôm nay',
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'Nhắc bạn ôn lại các thẻ từ vựng mỗi ngày',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelReminder() async {
    await init();
    await _plugin.cancel(id: reminderId);
  }

  static Future<String> _deviceTimezoneName() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;
}
