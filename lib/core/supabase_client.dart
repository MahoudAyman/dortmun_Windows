import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'config.dart';

/// عميل Supabase خفيف عبر REST مباشرة — نفس المشروع والمفتاح العام
/// ونفس دوال قفل الدخول المستخدمة في الموقع الحالي.
class SupabaseRest {
  /// للاختبارات: توجيه الطلبات لخادم محلي بدل Supabase الحقيقي.
  final String? baseUrlOverride;
  final String? workerBaseUrlOverride;
  SupabaseRest({this.baseUrlOverride, this.workerBaseUrlOverride});

  String get _baseUrl => baseUrlOverride ?? AppConfig.supabaseUrl;
  String get _workerBaseUrl => workerBaseUrlOverride ?? AppConfig.workerBaseUrl;

  String? accessToken;
  String? refreshToken;
  String? userEmail;
  int expiresAtEpoch = 0;

  bool get signedIn => accessToken != null && userEmail != null;

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? extraHeaders,
    bool useSession = true,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final uri = Uri.parse('$_baseUrl$path');
      final req = await client.openUrl(method, uri);
      req.headers.set('apikey', AppConfig.supabasePublishableKey);
      req.headers.set(
        'Authorization',
        'Bearer ${useSession && accessToken != null ? accessToken : AppConfig.supabasePublishableKey}',
      );
      req.headers.set('Content-Type', 'application/json; charset=utf-8');
      extraHeaders?.forEach(req.headers.set);
      if (body != null) {
        // مهم جداً: HttpClientRequest.write(String) بيستخدم latin1 افتراضياً
        // وبيفشل مع أي نص عربي («Contains invalid characters») — وده كان
        // سبب إن البيانات تيجي من الخادم وما تروحش أبداً. نبعت UTF-8 صريح.
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(const Duration(seconds: 30));
      final text = await res.transform(utf8.decoder).join();
      dynamic decoded;
      if (text.isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = text;
        }
      }
      if (res.statusCode >= 400) {
        throw SupabaseException(res.statusCode, decoded);
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  /// نداء RPC بلا وسائط أو بوسائط — مثل دوال قفل الدخول.
  Future<dynamic> rpc(String fn, [Map<String, dynamic>? params]) =>
      _request('POST', '/rest/v1/rpc/$fn', body: params ?? {});

  Future<List<dynamic>> select(String table, String query) async {
    final data = await _request('GET', '/rest/v1/$table?$query');
    return data is List ? data : [];
  }

  Future<dynamic> upsert(String table, Map<String, dynamic> row,
      {String onConflict = 'id'}) {
    return _request(
      'POST',
      '/rest/v1/$table?on_conflict=$onConflict',
      body: row,
      extraHeaders: {
        'Prefer': 'resolution=merge-duplicates,return=representation',
      },
    );
  }

  Future<void> signIn(String email, String password) async {
    final data = await _request(
      'POST',
      '/auth/v1/token?grant_type=password',
      body: {'email': email.trim().toLowerCase(), 'password': password},
      useSession: false,
    ) as Map<String, dynamic>;
    _applySession(data);
  }

  Future<bool> refreshSession() async {
    if (refreshToken == null) return false;
    try {
      final data = await _request(
        'POST',
        '/auth/v1/token?grant_type=refresh_token',
        body: {'refresh_token': refreshToken},
        useSession: false,
      ) as Map<String, dynamic>;
      _applySession(data);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _applySession(Map<String, dynamic> data) {
    accessToken = data['access_token']?.toString();
    refreshToken = data['refresh_token']?.toString() ?? refreshToken;
    final user = data['user'];
    if (user is Map) userEmail = user['email']?.toString();
    final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 3600;
    expiresAtEpoch =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresIn;
  }

  Future<void> signOut() async {
    try {
      await _request('POST', '/auth/v1/logout');
    } catch (_) {
      // تجاهل أخطاء الخروج وامسح الجلسة محلياً على أي حال
    }
    accessToken = null;
    refreshToken = null;
    userEmail = null;
    expiresAtEpoch = 0;
  }

  /// نداء Edge Function بجلسة المالك (زكي).
  Future<dynamic> invokeFunction(String name, Map<String, dynamic> body) =>
      _request('POST', '/functions/v1/$name', body: body);

  /// نداء مسار على نطاق الـ Worker الحالي (زكي API).
  Future<dynamic> workerPost(String path, Map<String, dynamic> body) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final uri = Uri.parse('$_workerBaseUrl$path');
      final req = await client.postUrl(uri);
      req.headers.set('Content-Type', 'application/json; charset=utf-8');
      if (accessToken != null) {
        req.headers.set('Authorization', 'Bearer $accessToken');
      }
      // UTF-8 صريح — write(String) بيفشل مع العربي (latin1).
      final bytes = utf8.encode(jsonEncode(body));
      req.headers.contentLength = bytes.length;
      req.add(bytes);
      final res = await req.close().timeout(const Duration(seconds: 35));
      final text = await res.transform(utf8.decoder).join();
      final decoded = text.isEmpty ? null : jsonDecode(text);
      if (res.statusCode >= 400) {
        throw SupabaseException(res.statusCode, decoded);
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> workerGet(String path) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final uri = Uri.parse('$_workerBaseUrl$path');
      final req = await client.getUrl(uri);
      if (accessToken != null) req.headers.set('Authorization', 'Bearer $accessToken');
      final res = await req.close().timeout(const Duration(seconds: 35));
      final text = await res.transform(utf8.decoder).join();
      final decoded = text.isEmpty ? null : jsonDecode(text);
      if (res.statusCode >= 400) throw SupabaseException(res.statusCode, decoded);
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Map<String, dynamic> sessionToJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'userEmail': userEmail,
        'expiresAtEpoch': expiresAtEpoch,
      };

  void restoreSession(Map<String, dynamic> json) {
    accessToken = json['accessToken']?.toString();
    refreshToken = json['refreshToken']?.toString();
    userEmail = json['userEmail']?.toString();
    expiresAtEpoch = (json['expiresAtEpoch'] as num?)?.toInt() ?? 0;
  }
}

class SupabaseException implements Exception {
  final int status;
  final dynamic body;
  SupabaseException(this.status, this.body);

  /// رسالة مفهومة من جسم الخطأ إن وجدت.
  String get message {
    if (body is Map) {
      final m = body['message'] ?? body['msg'] ?? body['error_description'] ?? body['error'];
      if (m != null) return m.toString();
    }
    return body?.toString() ?? 'خطأ غير معروف';
  }

  @override
  String toString() => 'SupabaseException($status): $message';
}
