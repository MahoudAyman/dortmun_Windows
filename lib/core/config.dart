/// إعدادات الاتصال بالخادم — نفس مشروع Supabase الحالي لموقع دورتمون.
/// المفتاح هنا هو المفتاح العام (publishable) نفسه المستخدم في الموقع،
/// وهو آمن للعميل لأن الحماية الحقيقية في RLS (المالك فقط).
class AppConfig {
  static const supabaseUrl = 'https://lmcxonnuzbamfqxbqshu.supabase.co';
  static const supabasePublishableKey =
      'sb_publishable_7A5T6fhkfAp0IApJMArKuA_Zk8hkPdj';

  /// نفس حساب المالك الوحيد المسموح له في الموقع الحالي.
  static const ownerEmail = 'gqikdubrjntorldfieo36@gmail.com';

  /// Edge Function الخاصة بزكي على نفس مشروع Supabase.
  static const zakiFunction = 'zaki-chat';

  /// نطاق الـ Worker الحالي الذي يخدم الموقع ومسارات /api/zaki.
  static const workerBaseUrl =
      'https://dortmun.gqikdubrjntorldfieo36.workers.dev';

  static const appName = 'دورتمون للمقاولات';
  static const appVersion = '2.2.0';
}
