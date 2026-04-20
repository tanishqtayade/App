import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._internal();

  static final NotificationService instance = NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _timezonesInitialized = false;

  static const NotificationDetails _deadlineReminderDetails =
      NotificationDetails(
        android: AndroidNotificationDetails(
          'civic_bridge_deadline_reminders',
          'CivicBridge Deadline Reminders',
          channelDescription: 'Scheme deadline reminder notifications',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      );

  Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    if (!_timezonesInitialized) {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      _timezonesInitialized = true;
    }

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
          macOS: DarwinInitializationSettings(),
        );

    await _plugin.initialize(settings: initializationSettings);

    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
    await androidImplementation?.requestNotificationsPermission();

    final IOSFlutterLocalNotificationsPlugin? iosImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await iosImplementation?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    final MacOSFlutterLocalNotificationsPlugin? macOsImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    await macOsImplementation?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );

    _isInitialized = true;
  }

  Future<void> bookmarkSchemeAndScheduleReminder(
    int schemeId,
    String schemeName,
    DateTime deadline,
  ) async {
    if (!_isInitialized) {
      await initialize();
    }

    final tz.TZDateTime deadlineTime = tz.TZDateTime.from(deadline, tz.local);
    final tz.TZDateTime reminderTime = deadlineTime.subtract(
      const Duration(days: 5),
    );

    if (reminderTime.isBefore(tz.TZDateTime.now(tz.local))) {
      return;
    }

    await _plugin.cancel(id: schemeId);
    await _plugin.zonedSchedule(
      id: schemeId,
      title: 'Deadline Approaching!',
      body:
          'Friendly reminder: The application for $schemeName closes in 5 days!',
      scheduledDate: reminderTime,
      notificationDetails: _deadlineReminderDetails,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> removeBookmarkAndCancelReminder(int schemeId) async {
    if (!_isInitialized) {
      await initialize();
    }

    await _plugin.cancel(id: schemeId);
  }

  Future<void> showAlert({required String title, required String body}) async {
    if (!_isInitialized) {
      await initialize();
    }

    await _plugin.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'civic_bridge_alerts',
          'CivicBridge Alerts',
          channelDescription: 'Important government scheme and deadline alerts',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      ),
    );
  }
}
