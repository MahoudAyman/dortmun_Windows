import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';

class _Msg {
  final bool fromUser;
  String text;
  _PendingAction? action;
  bool resolved = false;
  String? provider;
  _Msg(this.fromUser, this.text, [this.action]);
}

class _PendingAction {
  final String type;
  final String summary;
  final String balancePreview;
  final List<List<String>>? table;
  final Future<String> Function() execute;
  _PendingAction(this.type, this.summary, this.balancePreview, this.execute, {this.table});
}

/// زكي الذكي: محرك محلي فوري + ذكاء اصطناعي حقيقي عبر خادم دورتمون
/// (Worker ← Edge Function، والمفاتيح على الخادم فقط — لا مفتاح في التطبيق).
/// أي تغيير فلوس يمر ببطاقة تأكيد فيها الأرصدة قبل/بعد، والحذف مرفوض دائماً.
class ZakiPage extends StatefulWidget {
  final AppStore store;
  const ZakiPage({super.key, required this.store});

  @override
  State<ZakiPage> createState() => _ZakiPageState();
}

class _ZakiPageState extends State<ZakiPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [
    _Msg(false,
        'أهلاً يا هندسة، أنا زكي 🤖 اسأل بالعامية — أسجّل الفلوس والعدد والسلف، وأحسبلك حسابك، وأصدّر إكسيل. أي تغيير فلوس هيظهرلك في بطاقة تأكيد فيها الأرصدة قبل وبعد، ومش هنفذ غير لما توافق.'),
  ];
  bool _busy = false;
  String _apiStatus = 'جارٍ فحص الاتصال بالذكاء الاصطناعي…';
  bool _apiConnected = false;

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _checkStatus() async {
    if (!store.supabase.signedIn) {
      if (mounted) setState(() => _apiStatus = 'المحرك المحلي (سجّل دخولك للذكاء الاصطناعي)');
      return;
    }
    try {
      final res = await store.supabase.workerGet('/api/zaki/status?ping=1');
      if (!mounted) return;
      if (res is Map && res['ok'] == true && res['status'] == 'connected') {
        setState(() {
          _apiConnected = true;
          _apiStatus = 'متصل بالذكاء الاصطناعي ✓ (${res['provider'] ?? 'AI'})';
        });
      } else {
        setState(() => _apiStatus = 'المحرك المحلي (الذكاء الاصطناعي غير متاح حالياً)');
      }
    } catch (_) {
      if (mounted) setState(() => _apiStatus = 'المحرك المحلي (الذكاء الاصطناعي غير متاح حالياً)');
    }
  }

  String _normalize(String s) => toEnglishDigits(s)
      .replaceAll('إ', 'ا').replaceAll('أ', 'ا').replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه').replaceAll('ى', 'ي').trim();

  Rec? _findWorker(String text) {
    final norm = _normalize(text);
    for (final w in store.list('workers')) {
      final name = _normalize(strOf(w, 'name'));
      if (name.isNotEmpty && norm.contains(name)) return w;
      final first = name.split(' ').first;
      if (first.length > 2 && norm.contains(first)) return w;
    }
    return null;
  }

  double? _findAmount(String text) {
    final m = RegExp(r'\d+(?:\.\d+)?').firstMatch(toEnglishDigits(text));
    return m == null ? null : double.tryParse(m.group(0)!);
  }

  String _balancesText() {
    final b = store.custodianBalances;
    final lines = b.all
        .map((x) => '${x.name}: فودافون ${store.money(x.vodafoneBalance)} · جيب ${store.money(x.pocketBalance)} · إجمالي ${store.money(x.balance)}')
        .join('\n');
    return 'أرصدة الأمناء دلوقتي:\n$lines\nالإجمالي الكلي: ${store.money(b.totalBalance)}';
  }

  String _custodianPreview(String custodian, double vodafoneDelta, double pocketDelta) {
    final b = store.custodianBalances.byCustodian[custodian]!;
    return '${b.name} — فودافون: قبل ${store.money(b.vodafoneBalance)} ← بعد ${store.money(b.vodafoneBalance + vodafoneDelta)}\n'
        '${b.name} — الجيب: قبل ${store.money(b.pocketBalance)} ← بعد ${store.money(b.pocketBalance + pocketDelta)}';
  }

  // ── تحويل إجراء الـ API لبطاقة تأكيد قابلة للتنفيذ ──────────────
  _PendingAction? _mapApiAction(Map<String, dynamic> a) {
    final type = a['type']?.toString() ?? '';
    double amt(String k) => (a[k] as num?)?.toDouble() ?? 0;
    String cust(String? v, [String fallback = 'mahmoud_ayman']) =>
        ['mahmoud_ayman', 'mahmoud_hamada', 'ayman_hassan'].contains(v) ? v! : fallback;

    switch (type) {
      case 'record_advance':
        final worker = _findWorker(a['workerName']?.toString() ?? '');
        final amount = amt('amount');
        if (worker == null || amount <= 0) return null;
        final fundedBy = cust(a['fundedBy']?.toString());
        final paidFrom = a['paidFrom'] == 'vodafone' ? 'vodafone' : 'pocket';
        return _PendingAction(type,
            'سلفة ${store.money(amount)} لـ ${strOf(worker, 'name')} من ${paidFrom == 'vodafone' ? 'فودافون' : 'جيب'} ${custodianNames[fundedBy]}',
            _custodianPreview(fundedBy, paidFrom == 'vodafone' ? -amount : 0, paidFrom == 'pocket' ? -amount : 0),
            () async {
              await store.addRecord('advances', {
                'date': todayIso(), 'workerId': intOf(worker, 'id'), 'amount': amount,
                'reason': 'مسجل عبر زكي الذكي', 'settlementId': null,
                'fundedBy': fundedBy, 'paidFrom': paidFrom, 'withdrawalFee': 0,
                'notes': 'مسجل عبر زكي الذكي',
              }, 'سلفة ${store.money(amount)} لـ ${strOf(worker, 'name')} عبر زكي');
              return 'اتسجلت السلفة واتزامنت ✓\n${_balancesText()}';
            });
      case 'record_expense':
        final amount = amt('amount');
        if (amount <= 0) return null;
        const cats = ['مواصلات', 'أكل', 'أدوات', 'صيانة', 'رسوم سحب شيك', 'أخرى'];
        final cat = cats.contains(a['category']) ? a['category'].toString() : 'أخرى';
        final note = a['note']?.toString() ?? 'مسجل عبر زكي الذكي';
        return _PendingAction(type, 'مصروف $cat ${store.money(amount)} من جيب محمود أيمن',
            _custodianPreview('mahmoud_ayman', 0, -amount), () async {
          await store.addRecord('expenses', {
            'date': todayIso(), 'category': cat, 'amount': amount, 'projectId': null,
            'note': note, 'paidBy': 'mahmoud_ayman', 'paidFrom': 'pocket', 'withdrawalFee': 0,
          }, 'مصروف $cat ${store.money(amount)} عبر زكي');
          return 'اتسجل المصروف واتزامن ✓\n${_balancesText()}';
        });
      case 'record_pocket_withdrawal':
        final amount = amt('amount');
        if (amount <= 0) return null;
        final c = cust(a['custodian']?.toString());
        final fee = amt('withdrawalFee');
        return _PendingAction(type,
            'سحب ${store.money(amount)} من فودافون ${custodianNames[c]} لجيبه${fee > 0 ? ' (رسوم ${store.money(fee)})' : ''}',
            _custodianPreview(c, -amount - fee, amount), () async {
          await store.addRecord('custodianTransfers', {
            'date': todayIso(), 'kind': 'pocket_withdrawal', 'fromCustodian': c,
            'toCustodian': c, 'amount': amount, 'withdrawalFee': fee,
            'method': 'فودافون كاش', 'notes': 'مسجل عبر زكي الذكي',
          }, 'سحب جيب ${store.money(amount)} عبر زكي');
          return 'اتسجلت سحبة الجيب واتزامنت ✓\n${_balancesText()}';
        });
      case 'record_custodian_transfer':
        final amount = amt('amount');
        final from = cust(a['fromCustodian']?.toString());
        final to = cust(a['toCustodian']?.toString(), 'mahmoud_hamada');
        if (amount <= 0 || from == to) return null;
        final fee = amt('withdrawalFee');
        return _PendingAction(type,
            'تحويل ${store.money(amount)} من ${custodianNames[from]} إلى ${custodianNames[to]}',
            '${_custodianPreview(from, -amount - fee, 0)}\n${_custodianPreview(to, amount, 0)}',
            () async {
              await store.addRecord('custodianTransfers', {
                'date': todayIso(), 'kind': 'transfer', 'fromCustodian': from,
                'toCustodian': to, 'amount': amount, 'withdrawalFee': fee,
                'method': 'فودافون كاش', 'notes': 'مسجل عبر زكي الذكي',
              }, 'تحويل ${store.money(amount)} بين أمناء عبر زكي');
              return 'اتسجل التحويل واتزامن ✓\n${_balancesText()}';
            });
      case 'record_incoming_payment':
        final amount = amt('amount');
        if (amount <= 0) return null;
        final sourceName = a['sourceName']?.toString() ?? '';
        if (sourceName.isEmpty) return null;
        return _PendingAction(type, 'مقبوض ${store.money(amount)} من $sourceName وصل لمحمود أيمن',
            _custodianPreview('mahmoud_ayman', amount, 0), () async {
          await store.addRecord('incomingPayments', {
            'date': todayIso(),
            'sourceType': a['sourceType']?.toString() ?? 'شركة',
            'sourceName': sourceName, 'amount': amount,
            'method': a['method']?.toString() ?? 'محفظة إلكترونية',
            'receivedBy': 'mahmoud_ayman', 'notes': 'مسجل عبر زكي الذكي',
          }, 'مقبوض ${store.money(amount)} من $sourceName عبر زكي');
          return 'اتسجل المقبوض واتزامن ✓\n${_balancesText()}';
        });
      case 'record_check':
        final amount = amt('amount');
        if (amount <= 0) return null;
        final direction = a['direction'] == 'صادر' ? 'صادر' : 'وارد';
        return _PendingAction(type,
            'شيك $direction ${store.money(amount)}${a['number'] != null ? ' رقم ${a['number']}' : ''}${a['bank'] != null ? ' — ${a['bank']}' : ''}',
            'لا تغيير رصيد مباشر — الشيك ${a['status'] ?? 'معلق'} لحد ما يتصرف', () async {
          await store.addRecord('checks', {
            'direction': direction, 'number': a['number']?.toString() ?? '',
            'bank': a['bank']?.toString() ?? '', 'amount': amount,
            'withdrawnAmount': 0, 'withdrawalFee': 0,
            'dueDate': a['dueDate']?.toString() ?? todayIso(),
            'status': a['status']?.toString() ?? 'معلق',
            'custodian': 'mahmoud_ayman', 'extractId': null, 'notes': 'مسجل عبر زكي الذكي',
          }, 'تسجيل شيك $direction ${store.money(amount)} عبر زكي');
          return 'اتسجل الشيك واتزامن ✓';
        });
      case 'update_worker_rate':
        final worker = _findWorker(a['workerName']?.toString() ?? '');
        final day = amt('workerDayRate');
        final night = amt('workerNightRate');
        if (worker == null || day <= 0 || night <= 0) return null;
        return _PendingAction(type,
            'تعديل سعر ${strOf(worker, 'name')}: يومية ${store.money(numOf(worker, 'workerDayRate'))} ← ${store.money(day)} · سهرة ${store.money(numOf(worker, 'workerNightRate'))} ← ${store.money(night)}',
            'الأسعار الجديدة تسري على التسجيلات الجاية', () async {
          await store.updateRecord('workers',
              {...worker, 'workerDayRate': day, 'workerNightRate': night},
              'تعديل سعر ${strOf(worker, 'name')} عبر زكي');
          return 'اتعدل السعر واتزامن ✓';
        });
      case 'update_check_status':
        final checkId = (a['checkId'] as num?)?.toInt();
        final check = checkId == null ? null : store.byId('checks', checkId);
        final newStatus = a['newStatus']?.toString() ?? '';
        if (check == null || !['معلق', 'اتصرف', 'مرتجع'].contains(newStatus)) return null;
        return _PendingAction(type,
            'تغيير حالة شيك ${strOf(check, 'number')}: ${strOf(check, 'status')} ← $newStatus',
            newStatus == 'اتصرف' ? 'الرصيد هيتحدث حسب اتجاه الشيك' : 'لا تغيير رصيد مباشر',
            () async {
              await store.updateRecord('checks', {...check, 'status': newStatus},
                  'تغيير حالة شيك ${strOf(check, 'number')} عبر زكي');
              return 'اتغيرت حالة الشيك واتزامنت ✓\n${_balancesText()}';
            });
      case 'record_bulk':
        final entries = a['entries'];
        if (entries is! List || entries.length < 2 || entries.length > 20) return null;
        final parsed = <(Rec, bool, bool, double)>[];
        for (final e in entries) {
          if (e is! Map) return null;
          final wid = (e['workerId'] as num?)?.toInt();
          final worker = wid == null ? null : store.byId('workers', wid);
          if (worker == null) return null;
          parsed.add((worker, e['dayWorked'] == 1, e['nightWorked'] == 1,
              (e['advanceAmount'] as num?)?.toDouble() ?? 0));
        }
        final totalAdv = parsed.fold<double>(0, (s, x) => s + x.$4);
        return _PendingAction(
          type,
          'تسجيل جماعي لـ ${store.number(parsed.length)} عامل${totalAdv > 0 ? ' وسلف إجمالي ${store.money(totalAdv)} من جيب محمود أيمن' : ''}',
          totalAdv > 0 ? _custodianPreview('mahmoud_ayman', 0, -totalAdv) : 'حضور فقط — لا تغيير فلوس مباشر',
          () async {
            final project = store.list('projects').isEmpty ? null : store.list('projects').first;
            var done = 0;
            for (final (worker, day, night, adv) in parsed) {
              if (day || night) {
                final exists = store.list('attendances').any((x) =>
                    intOf(x, 'workerId') == intOf(worker, 'id') && strOf(x, 'date') == todayIso());
                if (!exists) {
                  await store.addRecord('attendances', {
                    'date': todayIso(), 'workerId': intOf(worker, 'id'),
                    'projectId': project == null ? 0 : intOf(project, 'id'),
                    'dayWorked': day ? 1 : 0, 'nightWorked': night ? 1 : 0,
                    'workerDayRateSnapshot': numOf(worker, 'workerDayRate'),
                    'workerNightRateSnapshot': numOf(worker, 'workerNightRate'),
                    'companyDayRateSnapshot': project == null ? 0 : numOf(project, 'companyDayRate'),
                    'companyNightRateSnapshot': project == null ? 0 : numOf(project, 'companyNightRate'),
                    'note': 'مسجل عبر زكي الذكي',
                  }, 'حضور ${strOf(worker, 'name')} عبر زكي');
                  done++;
                }
              }
              if (adv > 0) {
                await store.addRecord('advances', {
                  'date': todayIso(), 'workerId': intOf(worker, 'id'), 'amount': adv,
                  'reason': 'سلفة عبر زكي', 'settlementId': null,
                  'fundedBy': 'mahmoud_ayman', 'paidFrom': 'pocket',
                  'withdrawalFee': 0, 'notes': 'مسجل عبر زكي الذكي',
                }, 'سلفة ${store.money(adv)} لـ ${strOf(worker, 'name')} عبر زكي');
                done++;
              }
            }
            return 'اتسجلت الدفعة ($done حركة) واتزامنت ✓\n${_balancesText()}';
          },
          table: [
            ['العامل', 'يومية', 'سهرة', 'سلفة'],
            for (final (worker, day, night, adv) in parsed)
              [strOf(worker, 'name'), day ? '✓' : '—', night ? '✓' : '—',
               adv > 0 ? store.money(adv) : '—'],
          ],
        );
      default:
        return null; // أي إجراء غير معروف (ومنها الحذف) يُرفض
    }
  }

  _Msg _localReply(String raw) {
    final text = _normalize(raw);
    if (text.startsWith('احذف') || text.startsWith('امسح') ||
        text.startsWith('شيل') || text.startsWith('الغي') || text.contains('حذف')) {
      return _Msg(false, store.refuseDeletion());
    }
    if (text.contains('اكسيل') || text.contains('excel') || text.contains('تصدير')) {
      return _Msg(false, 'جهزت ملف إكسيل كامل بكل البيانات — دوس تأكيد وأنا أشاركهولك.',
          _PendingAction('export_excel', 'تصدير كل المعلومات والبيانات إلى ملف Excel متعدد الشيتات',
              'لا تغيير في البيانات — تصدير فقط', () async {
            await shareXlsx(buildFullWorkbook(store), fullWorkbookFilename());
            return 'اتجهز ملف الإكسيل الكامل ✓';
          }));
    }
    if (text.contains('حسابي') || text.contains('معايا كام') ||
        text.contains('الخزنه') || text.contains('رصيد')) {
      return _Msg(false, _balancesText());
    }
    if (text.contains('شيك') && (text.contains('مستحق') || text.contains('معلق'))) {
      final due = getDueChecksAlerts(store.list('checks'), todayIso(), 7);
      if (due.isEmpty) return _Msg(false, 'لا توجد شيكات معلقة مستحقة قريباً ✓');
      return _Msg(false, due.map((a) =>
          'شيك ${strOf(a.check, 'number')} — ${store.money(numOf(a.check, 'amount'))} — استحقاق ${strOf(a.check, 'dueDate')}').join('\n'));
    }
    final amount = _findAmount(raw);
    final worker = _findWorker(raw);
    if ((text.contains('سلفه') || text.contains('سلف')) && amount != null && worker != null) {
      return _Msg(false, 'تمام، جهزت السلفة ومستني تأكيدك قبل التنفيذ.',
          _mapApiAction({'type': 'record_advance', 'workerName': strOf(worker, 'name'), 'amount': amount}));
    }
    if (text.contains('مصروف') && amount != null) {
      const cats = ['مواصلات', 'أكل', 'أدوات', 'صيانة', 'رسوم سحب شيك'];
      final cat = cats.firstWhere((c) => text.contains(_normalize(c)), orElse: () => 'أخرى');
      return _Msg(false, 'جهزت المصروف ومستني تأكيدك.',
          _mapApiAction({'type': 'record_expense', 'category': cat, 'amount': amount}));
    }
    if ((text.contains('اسحب') || text.contains('سحب')) && text.contains('جيب') && amount != null) {
      return _Msg(false, 'جهزت سحبة الجيب ومستني تأكيدك.',
          _mapApiAction({'type': 'record_pocket_withdrawal', 'amount': amount}));
    }
    if ((text.contains('يوميه') || text.contains('حضر') || text.contains('سهره')) && worker != null) {
      final night = text.contains('سهره');
      return _Msg(false, 'جهزت تسجيل الحضور ومستني تأكيدك.',
          _PendingAction('record_attendance',
              '${night ? 'سهرة' : 'يومية'} ${strOf(worker, 'name')} النهاردة',
              'لا تغيير فلوس مباشر — الأجر يتحسب في قبض يوم ١٥', () async {
            final project = store.list('projects').isEmpty ? null : store.list('projects').first;
            await store.addRecord('attendances', {
              'date': todayIso(), 'workerId': intOf(worker, 'id'),
              'projectId': project == null ? 0 : intOf(project, 'id'),
              'dayWorked': night ? 0 : 1, 'nightWorked': night ? 1 : 0,
              'workerDayRateSnapshot': numOf(worker, 'workerDayRate'),
              'workerNightRateSnapshot': numOf(worker, 'workerNightRate'),
              'companyDayRateSnapshot': project == null ? 0 : numOf(project, 'companyDayRate'),
              'companyNightRateSnapshot': project == null ? 0 : numOf(project, 'companyNightRate'),
              'note': 'مسجل عبر زكي',
            }, 'حضور ${strOf(worker, 'name')} عبر زكي');
            return 'اتسجل الحضور واتزامن ✓';
          }));
    }
    if (worker != null && (text.contains('حساب') || text.contains('اشتغل') || text.contains('كام'))) {
      final wid = intOf(worker, 'id');
      final att = store.list('attendances').where((a) => intOf(a, 'workerId') == wid);
      final days = att.where((a) => numOf(a, 'dayWorked') != 0).length;
      final nights = att.where((a) => numOf(a, 'nightWorked') != 0).length;
      return _Msg(false,
          '${strOf(worker, 'name')} (${strOf(worker, 'role')}): اشتغل ${store.number(days)} يومية و${store.number(nights)} سهرة، '
          'يومية ${store.money(numOf(worker, 'workerDayRate'))} وسهرة ${store.money(numOf(worker, 'workerNightRate'))}، '
          'إجمالي أجره ${store.money(workerGross(store, wid))}، سلف مفتوحة ${store.money(workerAdvances(store, wid, openOnly: true))}، '
          'خصومات مفتوحة ${store.money(workerDeductions(store, wid, openOnly: true))}.');
    }
    if (text.contains('ساعد') || text.contains('تقدر تعمل')) {
      return _Msg(false,
          'أقدر: أقولك حسابك والأرصدة، أسجل سلفة (سلفة 500 أحمد)، مصروف (مصروف 250 مواصلات)، سحب جيب (اسحب 4000 لجيبي)، '
          'حضور جماعي، تحويل بين أمناء، شيكات ومقبوضات، تعديل أسعار، وتصدير إكسيل كامل. الحذف ممنوع من التطبيق.');
    }
    return _Msg(false,
        'مش فاهم الأمر ده بالكامل. جرّب: «حسابي كام؟» أو «سلفة 500» واسم العامل، أو «صدّر إكسيل».');
  }

  String _contextSummary() {
    final b = store.custodianBalances;
    final workers = store.list('workers').where((w) => boolOf(w, 'active')).take(12)
        .map((w) => '${strOf(w, 'name')} (#${intOf(w, 'id')}، ${strOf(w, 'role')} — يومية ${numOf(w, 'workerDayRate')})')
        .join('، ');
    final projects = store.list('projects')
        .map((p) => '${strOf(p, 'name')} (#${intOf(p, 'id')}، يومية شركة ${numOf(p, 'companyDayRate')})')
        .join('، ');
    String recent(String collection, String Function(Rec) f) =>
        store.list(collection).reversed.take(5).map(f).join('؛ ');
    return 'الشركة: ${strOf(store.settings, 'companyName')} — تاريخ العمل ${todayIso()}\n'
        'المشاريع: $projects\n'
        'العمال: $workers\n'
        'أرصدة الأمناء: ${b.all.map((x) => '${x.name} فودافون ${x.vodafoneBalance} جيب ${x.pocketBalance}').join(' · ')}\n'
        'أحدث سلف: ${recent('advances', (a) => '#${intOf(a, 'id')} ${store.workerName(a['workerId'] is num ? (a['workerId'] as num).toInt() : null)} ${numOf(a, 'amount')}')}\n'
        'أحدث شيكات: ${recent('checks', (c) => '#${intOf(c, 'id')} شيك ${strOf(c, 'number')} ${strOf(c, 'direction')} ${numOf(c, 'amount')} ${strOf(c, 'status')}')}';
  }

  Future<void> _send() async {
    final raw = _input.text.trim();
    if (raw.isEmpty || _busy) return;
    _input.clear();
    setState(() {
      _messages.add(_Msg(true, raw));
      _busy = true;
    });
    _scrollDown();
    final local = _localReply(raw);
    if (store.supabase.signedIn) {
      try {
        final res = await store.supabase.workerPost('/api/zaki/chat', {
          'message': raw,
          'localReply': local.text,
          'hasPendingAction': local.action != null,
          'contextSummary': _contextSummary(),
        });
        if (res is Map && res['ok'] == true && res['reply'] is String) {
          local.text = res['reply'] as String;
          local.provider = res['provider']?.toString();
          _apiConnected = true;
          _apiStatus = 'متصل بالذكاء الاصطناعي ✓ (${res['provider'] ?? 'AI'})';
          final action = res['action'];
          if (action is Map) {
            final mapped = _mapApiAction(Map<String, dynamic>.from(action));
            if (mapped != null) local.action = mapped;
          }
        }
      } catch (_) {
        _apiStatus = 'المحرك المحلي (الذكاء الاصطناعي غير متاح حالياً)';
      }
    }
    if (!mounted) return;
    setState(() {
      _messages.add(local);
      _busy = false;
    });
    _scrollDown();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المساعد الذكي «زكي»'),
        actions: [
          Container(
            margin: const EdgeInsetsDirectional.only(end: 12),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: (_apiConnected ? DortmunColors.green : DortmunColors.amberDark).withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.smart_toy_outlined, size: 16,
                  color: _apiConnected ? DortmunColors.green : DortmunColors.amberDark),
              const SizedBox(width: 6),
              Text(_apiStatus, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
            ]),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final q in ['حسابي كام؟', 'الشيكات المستحقة', 'صدّر إكسيل كامل', 'تقدر تعمل إيه؟']) ...[
                ActionChip(label: Text(q), onPressed: () { _input.text = q; _send(); }),
                const SizedBox(width: 8),
              ],
            ]),
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            itemCount: _messages.length + (_busy ? 1 : 0),
            itemBuilder: (context, i) {
              if (_busy && i == _messages.length) {
                return const Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 9),
                      Text('زكي بيفكر…', style: TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                );
              }
              final m = _messages[i];
              return Align(
                alignment: m.fromUser ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
                  decoration: BoxDecoration(
                    gradient: m.fromUser ? DortmunColors.heroGradient : null,
                    color: m.fromUser ? null : Theme.of(context).cardColor,
                    borderRadius: BorderRadius.only(
                      topRight: const Radius.circular(22),
                      topLeft: const Radius.circular(22),
                      bottomRight: Radius.circular(m.fromUser ? 22 : 6),
                      bottomLeft: Radius.circular(m.fromUser ? 6 : 22),
                    ),
                    border: m.fromUser ? null : Border.all(color: Theme.of(context).dividerColor),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 5))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(m.fromUser ? Icons.person : Icons.smart_toy,
                          size: 16, color: m.fromUser ? Colors.white : DortmunColors.blue),
                      const SizedBox(width: 6),
                      Text(m.fromUser ? 'أنت' : 'زكي${m.provider == null ? '' : ' · ${m.provider}'}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900,
                              color: m.fromUser ? Colors.white : null)),
                    ]),
                    const SizedBox(height: 5),
                    Text(m.text, style: TextStyle(color: m.fromUser ? Colors.white : null, height: 1.55)),
                    if (m.action != null && !m.resolved) ...[
                      const Divider(height: 26),
                      const Text('🎯 المطلوب — هل توافق على التنفيذ؟',
                          style: TextStyle(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 7),
                      Text('📋 اللي هيتم: ${m.action!.summary}'),
                      if (m.action!.table != null) ...[
                        const SizedBox(height: 10),
                        Table(
                          border: TableBorder.all(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(10)),
                          children: [
                            for (var ri = 0; ri < m.action!.table!.length; ri++)
                              TableRow(
                                decoration: ri == 0
                                    ? BoxDecoration(color: DortmunColors.blue.withValues(alpha: 0.12))
                                    : null,
                                children: [
                                  for (final cell in m.action!.table![ri])
                                    Padding(padding: const EdgeInsets.all(8),
                                        child: Text(cell, style: TextStyle(
                                            fontWeight: ri == 0 ? FontWeight.w900 : FontWeight.w700, fontSize: 12.5))),
                                ],
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 7),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: DortmunColors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(m.action!.balancePreview,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      ),
                      const SizedBox(height: 13),
                      Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () async {
                              final result = await m.action!.execute();
                              if (!mounted) return;
                              setState(() {
                                m.resolved = true;
                                _messages.add(_Msg(false, '✅ اللي تم: $result'));
                              });
                              _scrollDown();
                            },
                            icon: const Icon(Icons.check),
                            label: const Text('تأكيد وتنفيذ فوراً'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            m.resolved = true;
                            _messages.add(_Msg(false, 'تم إلغاء العملية — مفيش حاجة اتنفذت'));
                          }),
                          child: const Text('إلغاء'),
                        ),
                      ]),
                    ],
                  ]),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 86),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  decoration: const InputDecoration(
                    hintText: 'اكتب لزكي بالعامية… مثلاً: سلفة 500 أحمد',
                    prefixIcon: Icon(Icons.chat_bubble_outline),
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _busy ? null : _send,
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(16),
                ),
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
