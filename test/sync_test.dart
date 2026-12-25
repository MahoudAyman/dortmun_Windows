import 'dart:convert';
import 'dart:io';

import 'package:dortmun/core/config.dart';
import 'package:dortmun/core/store.dart';
import 'package:dortmun/core/supabase_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خادم وهمي بيحاكي PostgREST: بيخزن صف dortmun_cloud_state وبيسجل
/// كل الطلبات عشان نتأكد إن الرفع بيحصل فعلاً وبالعربي وبتوكن المالك.
class FakePostgrest {
  HttpServer? _server;
  int version = 141;
  Map<String, dynamic> payload = {
    'version': 141,
    'updatedAt': '2026-12-24 10:33',
    'lastOperation': 'تصفير بيانات الإنتاج',
    'workers': [
      {'id': 1, 'name': 'مصلطا', 'role': 'نحات', 'active': true},
    ],
    'advances': <dynamic>[],
    'settings': {'companyName': 'دورتمون للمقاولات'},
  };
  bool failUpserts = false;
  final List<Map<String, dynamic>> requests = [];

  String get baseUrl => 'http://[::1]:${_server!.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv6, 0);
    _server!.listen((req) async {
      final bytes =
          await req.fold<List<int>>([], (a, b) => a..addAll(b));
      final bodyText = bytes.isEmpty ? '' : utf8.decode(bytes);
      requests.add({
        'method': req.method,
        'path': req.uri.path,
        'query': req.uri.query,
        'authorization': req.headers.value('authorization'),
        'apikey': req.headers.value('apikey'),
        'body': bodyText.isEmpty ? null : jsonDecode(bodyText),
      });
      req.response.headers.contentType = ContentType.json;
      if (req.method == 'GET' &&
          req.uri.path == '/rest/v1/dortmun_cloud_state') {
        req.response.write(jsonEncode([
          {
            'id': 'main',
            'version': version,
            'updated_at': '2026-12-24T10:33:36Z',
            'updated_by_device_id': 'web-device',
            'last_action': payload['lastOperation'],
            'payload': payload,
          }
        ]));
      } else if (req.method == 'POST' &&
          req.uri.path == '/rest/v1/dortmun_cloud_state') {
        if (failUpserts) {
          req.response.statusCode = 500;
          req.response.write(jsonEncode({'message': 'boom'}));
        } else {
          final row = jsonDecode(bodyText) as Map<String, dynamic>;
          version = row['version'] as int;
          payload = Map<String, dynamic>.from(row['payload'] as Map);
          req.response.write(jsonEncode([
            {'version': version, 'updated_at': row['updated_at']}
          ]));
        }
      } else if (req.method == 'POST' &&
          req.uri.path == '/rest/v1/dortmun_devices') {
        req.response.write(jsonEncode([
          {'device_id': 'x'}
        ]));
      } else if (req.uri.path.startsWith('/rest/v1/rpc/')) {
        req.response.write('null');
      } else if (req.uri.path == '/api/zaki/chat') {
        req.response.write(jsonEncode({'ok': true, 'echo': jsonDecode(bodyText)}));
      } else {
        req.response.statusCode = 404;
        req.response.write(jsonEncode({'message': 'not found'}));
      }
      await req.response.close();
    });
  }

  Future<void> stop() async => _server?.close(force: true);

  List<Map<String, dynamic>> get upserts => requests
      .where((r) =>
          r['method'] == 'POST' && r['path'] == '/rest/v1/dortmun_cloud_state')
      .toList();
}

class _RealHttpOverrides extends HttpOverrides {}

AppStore signedInStore(FakePostgrest fake) {
  final client = SupabaseRest(
    baseUrlOverride: fake.baseUrl,
    workerBaseUrlOverride: fake.baseUrl,
  )
    ..accessToken = 'owner-jwt-token'
    ..refreshToken = 'refresh-token'
    ..userEmail = AppConfig.ownerEmail
    ..expiresAtEpoch =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
  final store = AppStore(supabaseClient: client)
    ..deviceId = 'test-device'
    ..notifEnabled = false;
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _RealHttpOverrides();

  late FakePostgrest fake;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    fake = FakePostgrest();
    await fake.start();
  });

  tearDown(() async => fake.stop());

  test('upsert بيبعت العربي UTF-8 سليم وبتوكن المالك', () async {
    final client = SupabaseRest(baseUrlOverride: fake.baseUrl)
      ..accessToken = 'owner-jwt-token'
      ..userEmail = AppConfig.ownerEmail;
    await client.upsert('dortmun_cloud_state', {
      'id': 'main',
      'version': 142,
      'last_action': 'إضافة سلفة للعامل مصلطا',
      'payload': {'workers': [{'id': 1, 'name': 'مصلطا'}]},
    });
    final sent = fake.upserts.single;
    expect(sent['authorization'], 'Bearer owner-jwt-token');
    expect(sent['apikey'], AppConfig.supabasePublishableKey);
    final body = sent['body'] as Map<String, dynamic>;
    expect(body['last_action'], 'إضافة سلفة للعامل مصلطا');
    expect(((body['payload'] as Map)['workers'] as List).first['name'],
        'مصلطا');
  });

  test('workerPost (زكي) بيبعت رسالة عربي سليمة', () async {
    final client = SupabaseRest(workerBaseUrlOverride: fake.baseUrl)
      ..accessToken = 'owner-jwt-token';
    final res = await client.workerPost('/api/zaki/chat', {
      'message': 'سجل سلفة ١٥٠ لمصلطا',
    }) as Map<String, dynamic>;
    expect((res['echo'] as Map)['message'], 'سجل سلفة ١٥٠ لمصلطا');
  });

  test('إضافة سلفة بتترفع للخادم بإصدار أعلى من اللي اتجلب', () async {
    final store = signedInStore(fake);
    expect(await store.pullFromCloud(), isTrue);
    expect(store.cloudVersion, 141);
    expect(store.list('workers').length, 1);

    await store.addRecord('advances', {
      'workerId': 1,
      'date': '2026-12-25',
      'amount': 150,
      'reason': 'سلفة أسبوعية',
    }, 'سلفة 150 لمصلطا');
    expect(store.pendingChanges, 1);

    expect(await store.pushToCloud('سلفة 150 لمصلطا'), isTrue);
    expect(store.pendingChanges, 0);
    expect(store.syncStatus, SyncStatus.connected);
    expect(store.lastSyncError, isNull);
    expect(store.lastPushAt, isNotEmpty);

    // الخادم استلم فعلاً: إصدار 142 والسلفة موجودة بالعربي.
    expect(fake.version, 142);
    final advances = fake.payload['advances'] as List;
    expect(advances.length, 1);
    expect(advances.first['amount'], 150);
    expect(advances.first['reason'], 'سلفة أسبوعية');
    expect(fake.payload['lastOperation'], 'سلفة 150 لمصلطا');
  });

  test('فشل الرفع بيبان وبيفضل معلق لحد ما ينجح', () async {
    final store = signedInStore(fake);
    await store.pullFromCloud();
    await store.addRecord('expenses', {
      'date': '2026-12-25',
      'category': 'مواصلات',
      'amount': 200,
      'note': 'نقل رملة',
    }, 'مصروف مواصلات 200');

    fake.failUpserts = true;
    expect(await store.pushToCloud('مصروف مواصلات 200'), isFalse);
    expect(store.pendingChanges, 1);
    expect(store.syncStatus, SyncStatus.error);
    expect(store.lastSyncError, isNotNull);
    expect(store.offlineQueue.length, 1);
    expect(fake.version, 141); // ما وصلش حاجة

    fake.failUpserts = false;
    expect(await store.retryPushNow(), isTrue);
    expect(store.pendingChanges, 0);
    expect(store.lastSyncError, isNull);
    expect(fake.version, 142);
    expect((fake.payload['expenses'] as List).length, 1);
  });

  test('إضافة من غير تسجيل دخول بتتخزن وتترفع بعد الدخول', () async {
    final client = SupabaseRest(baseUrlOverride: fake.baseUrl);
    final store = AppStore(supabaseClient: client)
      ..deviceId = 'test-device'
      ..notifEnabled = false;
    await store.addRecord('advances', {
      'workerId': 1,
      'date': '2026-12-25',
      'amount': 300,
      'reason': 'سلفة أوفلاين',
    }, 'سلفة أوفلاين 300');
    expect(store.pendingChanges, 1);
    expect(await store.pushToCloud('سلفة أوفلاين 300'), isFalse);
    expect(fake.upserts, isEmpty);

    // تسجيل الدخول بعد كده: الجلب يدمج المحلي والرفع يوصّل السلفة.
    client
      ..accessToken = 'owner-jwt-token'
      ..userEmail = AppConfig.ownerEmail
      ..expiresAtEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    expect(await store.pullFromCloud(), isTrue);
    // الجلب ما مسحش الإضافة المحلية المعلقة.
    expect(store.list('advances').length, 1);
    expect(await store.pushToCloud('رفع المعلّق'), isTrue);
    expect(store.pendingChanges, 0);
    expect((fake.payload['advances'] as List).length, 1);
    expect((fake.payload['advances'] as List).first['reason'],
        'سلفة أوفلاين');
    // والعامل اللي على الخادم لسه موجود بعد الدمج.
    expect((fake.payload['workers'] as List).length, 1);
  });
}
