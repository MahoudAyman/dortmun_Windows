/// إشعارات محلية — نسخة ويندوز: بدون إضافة إشعارات أصلية.
/// (إضافة flutter_local_notifications كانت بتكسر بناء ويندوز؛
/// التنبيهات داخل التطبيق شغالة من صفحة التنبيهات والمتابعة.)
class NotificationService {
  Future<void> init() async {}
  Future<bool> requestPermission() async => false;
  Future<void> showEvent(String title, [String? body]) async {}
  Future<void> scheduleDailyReminder({required bool enabled, required int hour}) async {}
}
