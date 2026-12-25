import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// إشعارات محلية على الجهاز + تنبيه يومي قابل للضبط.
/// الإشعارات الفورية عبر FCM تحتاج مشروع Firebase من المالك —
/// البنية موثقة في README ولا توجد مفاتيح مخترعة هنا.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  int _idSeq = 1000;

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } catch (_) {}
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(
        settings: const InitializationSettings(android: android),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'dortmun_events',
      'أحداث دورتمون',
      channelDescription: 'سلف وحضور وشيكات وتنبيهات دورتمون',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
  );

  Future<void> showEvent(String title, [String? body]) async {
    if (!_ready) return;
    try {
      await _plugin.show(
          id: _idSeq++,
          title: 'دورتمون',
          body: body ?? title,
          notificationDetails: _details);
    } catch (_) {}
  }

  /// تنبيه يومي متكرر في ساعة يختارها المالك من الإعدادات.
  Future<void> scheduleDailyReminder({
    required bool enabled,
    required int hour,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: 77);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
      if (when.isBefore(now)) when = when.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: 77,
        title: 'دورتمون — تذكير اليوم',
        body: 'سجّل العدد اليومي والحضور والسلف، وراجع الشيكات المستحقة',
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }
}
