import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calculations.dart';
import 'config.dart';
import 'models.dart';
import 'notifications.dart';
import 'supabase_client.dart';

enum SyncStatus { localOnly, syncing, connected, offline, error }

/// مخزن التطبيق: نفس آلية snapshot الحالية في الموقع —
/// صف واحد في dortmun_cloud_state، دمج قبل الدفع، حارس ضد المسح،
/// ولا حذف من التطبيق إطلاقاً.
class AppStore extends ChangeNotifier {
  final SupabaseRest supabase;
  final notifications = NotificationService();

  AppStore({SupabaseRest? supabaseClient})
      : supabase = supabaseClient ?? SupabaseRest();

  final Map<String, List<Rec>> data = {
    for (final c in collections) c: <Rec>[],
  };
  Rec settings = defaultSettings();

  int cloudVersion = 0;
  String lastSyncAt = '';
  String lastOperation = '';
  SyncStatus syncStatus = SyncStatus.localOnly;

  /// تغييرات محلية لسه ما وصلتش الخادم — لازم تبقى باينة للمستخدم.
  int pendingChanges = 0;

  /// آخر خطأ رفع بصيغة مفهومة، ووقت آخر رفع ناجح.
  String? lastSyncError;
  String lastPushAt = '';
  bool get hasPending => pendingChanges > 0;
  String? authError;
  bool authBusy = false;
  bool ready = false;

  String deviceId = '';
  String deviceName = 'موبايل محمود';
  int _opsCount = 0;
  String _firstLoginAt = '';

  final List<Rec> offlineQueue = [];
  final List<Rec> syncLog = [];
  bool _syncing = false;
  bool _pendingSync = false;
  Timer? _pollTimer;
  Timer? _debounce;
  Timer? _retryTimer;
  int _retryDelaySec = 15;

  // تفضيلات محلية
  String themeMode = 'system'; // system | light | dark
  String density = 'comfortable'; // comfortable | compact (سطح المكتب)
  String startupPage = 'dashboard'; // route key لصفحة البداية
  bool notifEnabled = true;
  bool notifDailyReminder = true;
  int notifReminderHour = 8;

  List<Rec> list(String collection) => data[collection] ?? const [];
  Rec? byId(String collection, int? id) {
    if (id == null) return null;
    for (final r in list(collection)) {
      if (intOf(r, 'id') == id) return r;
    }
    return null;
  }

  String workerName(int? id) =>
      byId('workers', id) == null ? '—' : strOf(byId('workers', id)!, 'name');
  String projectName(int? id) => byId('projects', id) == null
      ? '—'
      : strOf(byId('projects', id)!, 'name');

  String get numeralMode => strOf(settings, 'numeralMode').isEmpty
      ? 'ar'
      : strOf(settings, 'numeralMode');
  String money(num v) => formatCurrency(v, mode: numeralMode);
  String number(num v, {int decimals = 0}) =>
      formatNumber(v, mode: numeralMode, decimals: decimals);

  CustodianBalancesResult get custodianBalances => calculateCustodianBalances(
        incomingPayments: list('incomingPayments'),
        advances: list('advances'),
        expenses: list('expenses'),
        settlements: list('settlements'),
        extraCashes: list('extraCashes'),
        checks: list('checks'),
        extractLines: list('extractLines'),
        extracts: list('extracts'),
        custodianTransfers: list('custodianTransfers'),
      );

  // ── الإقلاع ─────────────────────────────────────────────────────
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    deviceId = prefs.getString('device_id') ?? '';
    if (deviceId.isEmpty) {
      deviceId =
          'dev-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}-flutter';
      await prefs.setString('device_id', deviceId);
    }
    deviceName = prefs.getString('device_name') ?? deviceName;
    _firstLoginAt = prefs.getString('device_first_login') ?? _nowStamp();
    await prefs.setString('device_first_login', _firstLoginAt);
    _opsCount = prefs.getInt('device_ops') ?? 0;
    themeMode = prefs.getString('theme_mode') ?? 'system';
    density = prefs.getString('density') ?? 'comfortable';
    startupPage = prefs.getString('startup_page') ?? 'dashboard';
    notifEnabled = prefs.getBool('notif_enabled') ?? true;
    notifDailyReminder = prefs.getBool('notif_daily') ?? true;
    notifReminderHour = prefs.getInt('notif_hour') ?? 8;

    final local = prefs.getString('snapshot_local');
    if (local != null) {
      try {
        _applySnapshot(jsonDecode(local) as Map<String, dynamic>,
            forceReplace: true, fromLocal: true);
      } catch (_) {}
    }
    final queue = prefs.getString('offline_queue');
    if (queue != null) {
      try {
        offlineQueue.addAll((jsonDecode(queue) as List)
            .map((e) => Map<String, dynamic>.from(e as Map)));
      } catch (_) {}
    }
    pendingChanges = prefs.getInt('pending_changes') ?? offlineQueue.length;
    lastPushAt = prefs.getString('last_push_at') ?? '';
    final session = prefs.getString('session');
    if (session != null) {
      try {
        supabase.restoreSession(
            Map<String, dynamic>.from(jsonDecode(session) as Map));
        if (supabase.userEmail != AppConfig.ownerEmail) {
          supabase.accessToken = null;
          supabase.refreshToken = null;
          supabase.userEmail = null;
        }
      } catch (_) {}
    }
    await notifications.init();
    ready = true;
    notifyListeners();
    if (supabase.signedIn) {
      await _ensureFreshSession();
      await pullFromCloud();
      _startPolling();
      // تغييرات محلية من جلسة سابقة لسه ما اترفعتش — ارفعها دلوقتي.
      if (pendingChanges > 0) {
        _scheduleSync('رفع تغييرات متبقية من الجلسة السابقة');
      }
    }
  }

  String _nowStamp() =>
      DateTime.now().toUtc().toIso8601String().replaceAll('T', ' ').substring(0, 16);

  Future<void> _persistLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('snapshot_local', jsonEncode(_buildSnapshot('محلي')));
    await prefs.setString('offline_queue', jsonEncode(offlineQueue));
    await prefs.setInt('pending_changes', pendingChanges);
    await prefs.setString('last_push_at', lastPushAt);
    await prefs.setInt('device_ops', _opsCount);
    if (supabase.signedIn) {
      await prefs.setString('session', jsonEncode(supabase.sessionToJson()));
    } else {
      await prefs.remove('session');
    }
  }

  Future<void> savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', themeMode);
    await prefs.setString('density', density);
    await prefs.setString('startup_page', startupPage);
    await prefs.setBool('notif_enabled', notifEnabled);
    await prefs.setBool('notif_daily', notifDailyReminder);
    await prefs.setInt('notif_hour', notifReminderHour);
    await prefs.setString('device_name', deviceName);
    notifyListeners();
  }

  // ── الدخول ──────────────────────────────────────────────────────
  Future<bool> signIn(String email, String password) async {
    authBusy = true;
    authError = null;
    notifyListeners();
    try {
      final locked = await supabase.rpc('dortmun_login_lock_status');
      if (locked is String &&
          DateTime.tryParse(locked)?.isAfter(DateTime.now()) == true) {
        authError = 'النظام مقفل حالياً بعد 3 محاولات فاشلة، حتى $locked';
        return false;
      }
      try {
        await supabase.signIn(email, password);
      } catch (_) {
        final newLock = await supabase.rpc('dortmun_login_record_failure');
        authError = newLock is String
            ? 'تم قفل النظام بالكامل لمدة 5 ساعات بعد 3 محاولات فاشلة'
            : 'بيانات الدخول غير صحيحة';
        return false;
      }
      if (supabase.userEmail != AppConfig.ownerEmail) {
        await supabase.signOut();
        authError = 'هذا الحساب غير مصرح له بالدخول إلى هذا النظام';
        return false;
      }
      await supabase.rpc('dortmun_login_record_success');
      await _persistLocal();
      await pullFromCloud();
      _startPolling();
      if (pendingChanges > 0) {
        _scheduleSync('رفع تغييرات كانت مستنية تسجيل الدخول');
      }
      return true;
    } catch (_) {
      authError = 'تعذر تسجيل الدخول حالياً، حاول مرة أخرى';
      return false;
    } finally {
      authBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _pollTimer?.cancel();
    _retryTimer?.cancel();
    await supabase.signOut();
    syncStatus = SyncStatus.localOnly;
    await _persistLocal();
    notifyListeners();
  }

  Future<void> _ensureFreshSession() async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (supabase.expiresAtEpoch - now < 120) {
      await supabase.refreshSession();
      await _persistLocal();
    }
  }

  // ── snapshot ────────────────────────────────────────────────────
  Rec _buildSnapshot(String operation) {
    return {
      'version': cloudVersion + 1,
      'updatedAt': _nowStamp(),
      'updatedByDeviceId': deviceId,
      'updatedByDeviceName': deviceName,
      'lastOperation': operation,
      for (final c in collections)
        c: c == 'auditLogs'
            ? list(c).take(100).toList()
            : list(c),
      'settings': settings,
    };
  }

  void _applySnapshot(Rec snap,
      {bool forceReplace = false, bool fromLocal = false}) {
    for (final c in collections) {
      final raw = snap[c];
      if (raw is! List) continue;
      final incoming =
          raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      // حارس ضد المسح: مجموعة بعيدة فارغة لا تمسح محلية غير فارغة
      if (!forceReplace && incoming.isEmpty && data[c]!.isNotEmpty) continue;
      data[c] = incoming;
    }
    if (snap['settings'] is Map) {
      settings = {
        ...defaultSettings(),
        ...Map<String, dynamic>.from(snap['settings'] as Map),
      };
    }
    final v = snap['version'];
    if (v is num) cloudVersion = math.max(cloudVersion, v.toInt());
    if (!fromLocal) {
      lastSyncAt = strOf(snap, 'updatedAt');
      lastOperation = strOf(snap, 'lastOperation');
    }
  }

  String _signature(String collection, Rec r) {
    String s(String k) => strOf(r, k).trim();
    switch (collection) {
      case 'workers':
        return '${s('name')}|${s('role')}';
      case 'projects':
        return s('name');
      case 'advances':
        return '${s('date')}|${r['workerId']}|${r['amount']}|${s('reason')}';
      case 'attendances':
        return '${s('date')}|${r['workerId']}|${r['projectId']}';
      case 'deductions':
        return '${s('date')}|${r['workerId']}|${r['amount']}|${s('reason')}';
      case 'expenses':
        return '${s('date')}|${s('category')}|${r['amount']}|${s('note')}';
      case 'checks':
        return '${s('number')}|${s('bank')}|${r['amount']}';
      case 'custodianTransfers':
        return '${s('date')}|${s('kind')}|${r['fromCustodian']}|${r['toCustodian']}|${r['amount']}|${s('method')}|${s('notes')}';
      case 'incomingPayments':
        return '${s('date')}|${s('sourceType')}|${s('sourceName')}|${r['amount']}|${s('method')}';
      case 'settlements':
        return '${r['workerId']}|${s('from')}|${s('to')}|${r['netPaid']}';
      case 'extracts':
        return '${r['projectId']}|${r['number']}|${s('from')}|${s('to')}';
      case 'extractLines':
        return '${r['extractId']}|${r['workerId']}|${r['calculated']}|${r['claimed']}';
      case 'extras':
        return '${s('date')}|${r['projectId']}|${s('type')}|${r['amount']}|${r['days']}';
      case 'extraCashes':
        return '${r['extraId']}|${r['workerId']}|${r['amount']}|${r['paidCash']}';
      case 'dailyHeadcounts':
        return '${s('date')}|${r['projectId']}|${r['expectedDayCount']}|${r['expectedNightCount']}';
      default:
        return jsonEncode(r);
    }
  }

  /// دمج البعيد في المحلي قبل الدفع — المحلي يفوز عند تطابق التوقيع.
  void _mergeRemoteIntoLocal(Rec snap) {
    for (final c in collections) {
      if (c == 'auditLogs' || c == 'devices') continue;
      final raw = snap[c];
      if (raw is! List) continue;
      final local = data[c]!;
      final sigs = local.map((r) => _signature(c, r)).toSet();
      var maxId = local.fold(0, (m, r) => math.max(m, intOf(r, 'id')));
      final usedIds = local.map((r) => intOf(r, 'id')).toSet();
      for (final e in raw) {
        final rec = Map<String, dynamic>.from(e as Map);
        if (sigs.contains(_signature(c, rec))) continue;
        var id = intOf(rec, 'id');
        if (id == 0 || usedIds.contains(id)) {
          id = ++maxId;
          rec['id'] = id;
        }
        usedIds.add(id);
        maxId = math.max(maxId, id);
        local.add(rec);
      }
    }
  }

  Future<bool> pullFromCloud() async {
    if (!supabase.signedIn) return false;
    syncStatus = SyncStatus.syncing;
    notifyListeners();
    try {
      await _ensureFreshSession();
      final rows = await supabase.select(
          'dortmun_cloud_state', 'select=*&id=eq.main');
      if (rows.isEmpty) {
        syncStatus = SyncStatus.connected;
        notifyListeners();
        return false;
      }
      final row = Map<String, dynamic>.from(rows.first as Map);
      final payload = row['payload'];
      if (payload is Map) {
        final snap = Map<String, dynamic>.from(payload);
        if (pendingChanges > 0) {
          // عندنا إضافات محلية لسه ما اترفعتش: ندمج البعيد فيها بدل ما
          // نستبدلها، عشان الجلب ما يمسحش اللي لسه ما وصلش الخادم.
          _mergeRemoteIntoLocal(snap);
          final v = snap['version'];
          if (v is num) cloudVersion = math.max(cloudVersion, v.toInt());
        } else {
          _applySnapshot(snap);
        }
      }
      syncStatus = SyncStatus.connected;
      lastSyncError = null;
      await _persistLocal();
      await _registerDevice('متصل من تطبيق Flutter');
      notifyListeners();
      if (pendingChanges > 0) {
        _scheduleSync('رفع التغييرات المعلقة بعد الجلب');
      }
      return true;
    } catch (e) {
      syncStatus = SyncStatus.error;
      lastSyncError = 'تعذر الجلب من الخادم: ${_friendlyError(e)}';
      notifyListeners();
      return false;
    }
  }

  String _friendlyError(Object e) {
    if (e is SupabaseException) {
      return switch (e.status) {
        401 || 403 => 'الجلسة انتهت أو غير مصرح — سجّل دخولك تاني (${e.status})',
        >= 500 => 'الخادم رد بخطأ (${e.status}): ${e.message}',
        _ => 'الخادم رفض الطلب (${e.status}): ${e.message}',
      };
    }
    return 'مفيش اتصال بالإنترنت أو الخادم مش بيرد';
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (!supabase.signedIn || _syncing || _pendingSync) return;
      try {
        final rows = await supabase.select('dortmun_cloud_state',
            'select=version,updated_at,updated_by_device_id&id=eq.main');
        if (rows.isEmpty) return;
        final row = Map<String, dynamic>.from(rows.first as Map);
        final remoteVersion = (row['version'] as num?)?.toInt() ?? 0;
        if (remoteVersion > cloudVersion &&
            row['updated_by_device_id'] != deviceId) {
          await pullFromCloud();
        }
      } catch (_) {}
    });
  }

  void _scheduleSync(String operation) {
    _pendingSync = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _pendingSync = false;
      unawaited(pushToCloud(operation));
    });
  }

  void _scheduleRetry(String operation) {
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: _retryDelaySec), () {
      if (pendingChanges > 0 && supabase.signedIn) {
        unawaited(pushToCloud(operation));
      }
    });
    _retryDelaySec = math.min(_retryDelaySec * 2, 90);
  }

  /// رفع فوري بطلب المستخدم — بيصفّر مهلة إعادة المحاولة.
  Future<bool> retryPushNow() {
    _retryTimer?.cancel();
    _retryDelaySec = 15;
    return pushToCloud('مزامنة يدوية من التطبيق');
  }

  Future<bool> pushToCloud(String operation) async {
    if (!supabase.signedIn) {
      syncStatus = SyncStatus.localOnly;
      notifyListeners();
      return false;
    }
    if (_syncing) {
      _scheduleSync(operation);
      return false;
    }
    _syncing = true;
    syncStatus = SyncStatus.syncing;
    notifyListeners();
    try {
      await _ensureFreshSession();
      final rows = await supabase.select(
          'dortmun_cloud_state', 'select=version,payload&id=eq.main');
      if (rows.isNotEmpty) {
        final row = Map<String, dynamic>.from(rows.first as Map);
        final remoteVersion = (row['version'] as num?)?.toInt() ?? 0;
        if (remoteVersion > cloudVersion && row['payload'] is Map) {
          _mergeRemoteIntoLocal(
              Map<String, dynamic>.from(row['payload'] as Map));
        }
        cloudVersion = math.max(cloudVersion, remoteVersion);
      }
      final snapshot = _buildSnapshot(operation);
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final payload = {...snapshot, 'updatedAtIso': nowIso};
      final row = <String, dynamic>{
        'id': 'main',
        'version': snapshot['version'],
        'updated_at': nowIso,
        'updated_by_device_id': deviceId,
        'updated_by_device_name': deviceName,
        'last_action': operation,
        'payload': payload,
      };
      dynamic result;
      try {
        result = await supabase.upsert('dortmun_cloud_state', row);
      } on SupabaseException catch (e) {
        if (e.status != 401 && e.status != 403) rethrow;
        // الجلسة ممكن تكون انتهت: حدّثها وحاول مرة كمان قبل ما نستسلم.
        final refreshed = await supabase.refreshSession();
        if (!refreshed) rethrow;
        result = await supabase.upsert('dortmun_cloud_state', row);
      }
      // التحقق إن الخادم أكّد الكتابة فعلاً بنفس الإصدار — من غير تأكيد
      // ما نقولش «اتزامن».
      final returned = result is List && result.isNotEmpty
          ? Map<String, dynamic>.from(result.first as Map)
          : (result is Map ? Map<String, dynamic>.from(result) : null);
      if (returned == null ||
          (returned['version'] as num?)?.toInt() != snapshot['version']) {
        throw SupabaseException(
            0, {'message': 'الخادم لم يؤكد استلام البيانات'});
      }
      cloudVersion = snapshot['version'] as int;
      lastSyncAt = snapshot['updatedAt'] as String;
      lastOperation = operation;
      lastPushAt = _nowStamp();
      lastSyncError = null;
      pendingChanges = 0;
      offlineQueue.clear();
      _retryDelaySec = 15;
      _retryTimer?.cancel();
      syncStatus = SyncStatus.connected;
      syncLog.insert(0, {
        'title': 'تم الرفع للخادم ✓: $operation',
        'at': _nowStamp(),
      });
      if (syncLog.length > 50) syncLog.removeRange(50, syncLog.length);
      await _persistLocal();
      unawaited(_registerDevice(operation));
      notifyListeners();
      return true;
    } catch (e) {
      // الفشل لازم يبان ويتحاول تاني — مش يتدفن في صمت.
      syncStatus =
          e is SupabaseException ? SyncStatus.error : SyncStatus.offline;
      lastSyncError = 'تعذر رفع البيانات للخادم: ${_friendlyError(e)}';
      syncLog.insert(0, {
        'title': 'فشل الرفع: $operation — هيتحاول تاني تلقائياً',
        'at': _nowStamp(),
      });
      if (syncLog.length > 50) syncLog.removeRange(50, syncLog.length);
      await _persistLocal();
      notifyListeners();
      _scheduleRetry(operation);
      return false;
    } finally {
      _syncing = false;
    }
  }

  Future<void> _registerDevice(String action) async {
    if (!supabase.signedIn) return;
    try {
      await supabase.upsert(
        'dortmun_devices',
        {
          'device_id': deviceId,
          'device_name': deviceName,
          'device_type': 'mobile',
          'browser_os': 'Android Flutter',
          'first_login_at': _firstLoginAt,
          'last_active_at': _nowStamp(),
          'last_action': action,
          'operations_count': _opsCount,
          'is_online': true,
          'sync_mode': 'cloud',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'device_id',
      );
    } catch (_) {}
  }

  // ── الكتابة (إضافة/تعديل فقط — لا حذف) ─────────────────────────
  int _nextId(String collection) =>
      list(collection).fold(0, (m, r) => math.max(m, intOf(r, 'id'))) + 1;

  void _audit(String action, String entity, String details) {
    data['auditLogs']!.insert(0, {
      'id': _nextId('auditLogs'),
      'timestamp': _nowStamp(),
      'action': action,
      'entity': entity,
      'details': details,
      'deviceId': deviceId,
      'deviceName': deviceName,
    });
    if (data['auditLogs']!.length > 100) {
      data['auditLogs'] = data['auditLogs']!.take(100).toList();
    }
  }

  /// تسجيل تغيير محلي لسه ما وصلش الخادم — العداد والقائمة بيبانوا في
  /// الواجهة، وبيتصفروا بس لما الخادم يؤكد الرفع.
  void _markDirty(String collection, String description) {
    pendingChanges++;
    offlineQueue.insert(0, {
      'id': 'q-${DateTime.now().millisecondsSinceEpoch}-$pendingChanges',
      'timestamp': _nowStamp(),
      'table': collection,
      'description': description,
    });
    if (offlineQueue.length > 50) {
      offlineQueue.removeRange(50, offlineQueue.length);
    }
  }

  Future<Rec> addRecord(
      String collection, Rec record, String description) async {
    final rec = {...record, 'id': _nextId(collection)};
    data[collection]!.add(rec);
    _opsCount++;
    _audit('add', collection, description);
    _markDirty(collection, description);
    await _persistLocal();
    notifyListeners();
    _scheduleSync(description);
    if (notifEnabled) {
      unawaited(notifications.showEvent(description));
    }
    return rec;
  }

  Future<void> updateRecord(
      String collection, Rec record, String description) async {
    final idx =
        data[collection]!.indexWhere((r) => intOf(r, 'id') == intOf(record, 'id'));
    if (idx < 0) return;
    data[collection]![idx] = {...data[collection]![idx], ...record};
    _opsCount++;
    _audit('update', collection, description);
    _markDirty(collection, description);
    await _persistLocal();
    notifyListeners();
    _scheduleSync(description);
  }

  Future<void> updateSettings(Rec patch, String description) async {
    settings = {...settings, ...patch};
    _audit('update', 'settings', description);
    _markDirty('settings', description);
    await _persistLocal();
    notifyListeners();
    _scheduleSync(description);
  }

  /// الحذف ممنوع من التطبيق نهائياً بقرار إنتاج 2026-12-24.
  String refuseDeletion() => 'الحذف ممنوع من التطبيق — الحذف من Supabase بس';

  bool get hasAnyData => collections
      .where((c) => c != 'auditLogs' && c != 'devices')
      .any((c) => list(c).isNotEmpty);
}
