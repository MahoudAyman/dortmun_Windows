import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'details.dart';

/// التنبيهات والمتابعة: شيكات مستحقة، سلف مفتوحة قديمة، أكبر السلف،
/// عمال غايبين من فترة، وأرصدة أمناء سالبة — كل صف بيفتح تفاصيله.
class AlertsPage extends StatefulWidget {
  final AppStore store;
  const AlertsPage({super.key, required this.store});

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  AppStore get store => widget.store;

  /// تنبيهات مخفية/مؤجلة محلياً على الجهاز ده بس (مش بتتزامن ومش حذف
  /// لأي بيانات): id -> وقت انتهاء الإخفاء (epoch ms).
  final Map<String, int> _hidden = {};

  @override
  void initState() {
    super.initState();
    _loadHidden();
  }

  Future<void> _loadHidden() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('alerts_hidden') ?? const [];
    final now = DateTime.now().millisecondsSinceEpoch;
    var changed = false;
    for (final e in raw) {
      final parts = e.split('|');
      if (parts.length != 2) continue;
      final until = int.tryParse(parts[1]) ?? 0;
      if (until > now) {
        _hidden[parts[0]] = until;
      } else {
        changed = true;
      }
    }
    if (changed) await _saveHidden();
    if (mounted) setState(() {});
  }

  Future<void> _saveHidden() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('alerts_hidden', [
      for (final e in _hidden.entries) '${e.key}|${e.value}',
    ]);
  }

  bool _isHidden(String id) =>
      (_hidden[id] ?? 0) > DateTime.now().millisecondsSinceEpoch;

  Future<void> _hide(String id, Duration duration, String message) async {
    setState(
      () => _hidden[id] = DateTime.now().add(duration).millisecondsSinceEpoch,
    );
    await _saveHidden();
    if (mounted) showSnack(context, message);
  }

  Future<void> _restoreAll() async {
    setState(_hidden.clear);
    await _saveHidden();
    if (mounted) showSnack(context, 'رجعت كل التنبيهات المخفية ✓');
  }

  /// قائمة إخفاء/تأجيل محلي لكل تنبيه.
  Widget _alertActions(String id) {
    return PopupMenuButton<String>(
      tooltip: 'تأجيل / إخفاء محلياً',
      icon: const Icon(Icons.more_vert),
      onSelected: (v) {
        switch (v) {
          case 'snooze1':
            _hide(id, const Duration(days: 1), 'اتأجل التنبيه لبكرة');
          case 'snooze3':
            _hide(id, const Duration(days: 3), 'اتأجل التنبيه ٣ أيام');
          case 'dismiss':
            _hide(
              id,
              const Duration(days: 3650),
              'اتخفى التنبيه على الجهاز ده — تقدر ترجعه من فوق',
            );
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'snooze1',
          child: ListTile(
            leading: Icon(Icons.snooze_outlined),
            title: Text('تأجيل لبكرة'),
          ),
        ),
        PopupMenuItem(
          value: 'snooze3',
          child: ListTile(
            leading: Icon(Icons.schedule_outlined),
            title: Text('تأجيل ٣ أيام'),
          ),
        ),
        PopupMenuItem(
          value: 'dismiss',
          child: ListTile(
            leading: Icon(Icons.visibility_off_outlined),
            title: Text('إخفاء محلياً'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final today = todayIso();

        // ── شيكات معلقة مستحقة خلال أسبوع أو متأخرة ──
        final dueChecks = getDueChecksAlerts(
          store.list('checks'),
          today,
          7,
        ).where((a) => !_isHidden('check:${intOf(a.check, 'id')}')).toList();
        final pendingChecks = store
            .list('checks')
            .where((c) => strOf(c, 'status') == 'معلق')
            .length;

        // ── سلف مفتوحة (لسه ما اتخصمتش في تسوية) ──
        final openAdvances = store
            .list('advances')
            .where((a) => a['settlementId'] == null)
            .toList();

        // سلف قديمة: عدّى عليها أكتر من ١٤ يوم، مجمّعة لكل عامل
        final oldByWorker = <int, _OldAdvances>{};
        for (final a in openAdvances) {
          final age = _ageDays(strOf(a, 'date'), today);
          if (age == null || age <= 14) continue;
          final wid = a['workerId'] is num
              ? (a['workerId'] as num).toInt()
              : intOf(a, 'workerId');
          final group = oldByWorker.putIfAbsent(wid, _OldAdvances.new);
          group.count++;
          group.total += numOf(a, 'amount');
          if (age > group.oldestAge) group.oldestAge = age;
        }
        final oldGroups =
            oldByWorker.entries
                .where((e) => !_isHidden('oldadv:${e.key}'))
                .toList()
              ..sort((a, b) => b.value.total.compareTo(a.value.total));

        // أكبر سلف مفتوحة
        final biggestAdvances = [...openAdvances]
          ..sort((a, b) => numOf(b, 'amount').compareTo(numOf(a, 'amount')));
        final topAdvances = biggestAdvances
            .where((a) => !_isHidden('adv:${intOf(a, 'id')}'))
            .take(5)
            .toList();

        // ── عمال نشطين ما اشتغلوش من فترة (لو فيه حضور مسجل أصلاً) ──
        final attendances = store.list('attendances');
        final idleWorkers = <({Rec worker, String? lastDate, int? idleDays})>[];
        if (attendances.isNotEmpty) {
          final lastByWorker = <int, String>{};
          for (final a in attendances) {
            if (numOf(a, 'dayWorked') == 0 && numOf(a, 'nightWorked') == 0) {
              continue;
            }
            final wid = intOf(a, 'workerId');
            final date = strOf(a, 'date');
            if (date.isEmpty) continue;
            final prev = lastByWorker[wid];
            if (prev == null || date.compareTo(prev) > 0) {
              lastByWorker[wid] = date;
            }
          }
          for (final w in store.list('workers')) {
            if (!boolOf(w, 'active')) continue;
            final last = lastByWorker[intOf(w, 'id')];
            final idle = last == null ? null : _ageDays(last, today);
            if (last == null || (idle != null && idle > 7)) {
              idleWorkers.add((worker: w, lastDate: last, idleDays: idle));
            }
          }
          idleWorkers.removeWhere(
            (w) => _isHidden('idle:${intOf(w.worker, 'id')}'),
          );
          idleWorkers.sort((a, b) {
            // اللي ما اشتغلش خالص الأول، وبعده الأقدم غياباً
            if (a.lastDate == null && b.lastDate != null) return -1;
            if (a.lastDate != null && b.lastDate == null) return 1;
            return (b.idleDays ?? 0).compareTo(a.idleDays ?? 0);
          });
        }

        // ── أرصدة أمناء سالبة ──
        final negativeCustodians = store.custodianBalances.all
            .where(
              (b) =>
                  (b.balance < -0.01 ||
                      b.vodafoneBalance < -0.01 ||
                      b.pocketBalance < -0.01) &&
                  !_isHidden('neg:${b.custodian}'),
            )
            .toList();

        final totalAlerts =
            dueChecks.length +
            oldGroups.length +
            idleWorkers.length +
            negativeCustodians.length;
        final nothingAtAll = totalAlerts == 0 && topAdvances.isEmpty;

        return Scaffold(
          appBar: AppBar(title: const Text('التنبيهات والمتابعة')),
          body: RefreshIndicator(
            onRefresh: () => store.pullFromCloud(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1250),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                  children: [
                    _SummaryHeader(
                      store: store,
                      total: totalAlerts,
                      chips: [
                        if (dueChecks.isNotEmpty)
                          (
                            'شيكات ${store.number(dueChecks.length)}',
                            Icons.account_balance_outlined,
                          ),
                        if (oldGroups.isNotEmpty)
                          (
                            'سلف قديمة ${store.number(oldGroups.length)}',
                            Icons.payments_outlined,
                          ),
                        if (idleWorkers.isNotEmpty)
                          (
                            'عمال غايبين ${store.number(idleWorkers.length)}',
                            Icons.person_off_outlined,
                          ),
                        if (negativeCustodians.isNotEmpty)
                          (
                            'أرصدة سالبة ${store.number(negativeCustodians.length)}',
                            Icons.warning_amber_outlined,
                          ),
                      ],
                    ),
                    if (_hidden.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.visibility_off_outlined),
                          title: Text(
                            '${store.number(_hidden.length)} تنبيه مخفي/مؤجل على الجهاز ده',
                          ),
                          subtitle: const Text(
                            'الإخفاء محلي بس — البيانات زي ما هي',
                          ),
                          trailing: TextButton(
                            onPressed: _restoreAll,
                            child: const Text('إظهار الكل'),
                          ),
                        ),
                      ),
                    ],
                    if (nothingAtAll) ...[
                      const SizedBox(height: 16),
                      const EmptyState(
                        'مفيش تنبيهات — الدنيا تمام',
                        icon: Icons.verified_outlined,
                      ),
                    ],

                    // ── الشيكات ──
                    if (dueChecks.isNotEmpty) ...[
                      SectionTitle(
                        'شيكات مستحقة أو قريبة',
                        icon: Icons.account_balance_outlined,
                        trailing: StatusPill(
                          store.number(dueChecks.length),
                          DortmunColors.rose,
                        ),
                      ),
                      if (pendingChecks > dueChecks.length)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'إجمالي الشيكات المعلقة: ${store.number(pendingChecks)} — اللي تحت دي المستحقة خلال أسبوع أو المتأخرة',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                      for (final alert in dueChecks) ...[
                        _checkTile(context, alert.check, alert.daysRemaining),
                        const SizedBox(height: 10),
                      ],
                    ],

                    // ── سلف مفتوحة قديمة ──
                    if (oldGroups.isNotEmpty) ...[
                      SectionTitle(
                        'سلف مفتوحة قديمة (أكتر من أسبوعين)',
                        icon: Icons.history_outlined,
                        trailing: StatusPill(
                          store.number(oldGroups.length),
                          DortmunColors.amberDark,
                        ),
                      ),
                      for (final entry in oldGroups) ...[
                        _oldAdvanceTile(context, entry.key, entry.value),
                        const SizedBox(height: 10),
                      ],
                    ],

                    // ── أكبر سلف مفتوحة ──
                    if (topAdvances.isNotEmpty) ...[
                      SectionTitle(
                        'أكبر سلف مفتوحة',
                        icon: Icons.payments_outlined,
                        trailing: StatusPill(
                          'إجمالي المفتوح ${store.money(openAdvances.fold<double>(0, (s, a) => s + numOf(a, 'amount')))}',
                          DortmunColors.violet,
                        ),
                      ),
                      for (final a in topAdvances) ...[
                        _advanceTile(context, a, today),
                        const SizedBox(height: 10),
                      ],
                    ],

                    // ── عمال غايبين ──
                    if (idleWorkers.isNotEmpty) ...[
                      SectionTitle(
                        'عمال نشطين ما اشتغلوش من فترة',
                        icon: Icons.person_off_outlined,
                        trailing: StatusPill(
                          store.number(idleWorkers.length),
                          DortmunColors.blue,
                        ),
                      ),
                      for (final idle in idleWorkers.take(20)) ...[
                        _idleWorkerTile(
                          context,
                          idle.worker,
                          idle.lastDate,
                          idle.idleDays,
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (idleWorkers.length > 20)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'و${store.number(idleWorkers.length - 20)} عامل تانيين…',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],

                    // ── أرصدة سالبة ──
                    if (negativeCustodians.isNotEmpty) ...[
                      SectionTitle(
                        'أرصدة أمناء سالبة',
                        icon: Icons.warning_amber_outlined,
                        trailing: StatusPill(
                          store.number(negativeCustodians.length),
                          DortmunColors.rose,
                        ),
                      ),
                      for (final b in negativeCustodians) ...[
                        Card(
                          child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: DortmunColors.rose.withValues(
                                  alpha: 0.13,
                                ),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(
                                Icons.warning_amber_outlined,
                                color: DortmunColors.rose,
                                size: 21,
                              ),
                            ),
                            title: Text(
                              b.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              'فودافون كاش ${store.money(b.vodafoneBalance)} · جيب ${store.money(b.pocketBalance)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    MoneyText(
                                      store,
                                      b.balance,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: DortmunColors.rose,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const StatusPill(
                                      'أولوية عالية',
                                      DortmunColors.rose,
                                    ),
                                  ],
                                ),
                                _alertActions('neg:${b.custodian}'),
                              ],
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CustodianDetailPage(
                                  store: store,
                                  custodianId: b.custodian,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _checkTile(BuildContext context, Rec check, int daysRemaining) {
    final (label, color) = switch (daysRemaining) {
      < 0 => ('متأخر ${_daysLabel(store, -daysRemaining)}', DortmunColors.rose),
      0 => ('يستحق النهاردة', DortmunColors.amberDark),
      1 => ('يستحق بكرة', DortmunColors.amberDark),
      _ => ('بعد ${_daysLabel(store, daysRemaining)}', DortmunColors.blue),
    };
    final direction = strOf(check, 'direction');
    return Card(
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(Icons.account_balance_outlined, color: color, size: 21),
        ),
        title: Text(
          'شيك ${strOf(check, 'number')} — ${strOf(check, 'bank')}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          '${direction.isEmpty ? '' : '$direction · '}استحقاق ${strOf(check, 'dueDate')}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MoneyText(store, numOf(check, 'amount')),
                const SizedBox(height: 4),
                StatusPill(label, color),
              ],
            ),
            _alertActions('check:${intOf(check, 'id')}'),
          ],
        ),
        onTap: () => openRecordDetail(context, store, 'checks', check),
      ),
    );
  }

  Widget _oldAdvanceTile(BuildContext context, int workerId, _OldAdvances g) {
    final worker = store.byId('workers', workerId);
    final name = store.workerName(workerId);
    return Card(
      child: ListTile(
        leading: NameAvatar(name, radius: 22),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          '${store.number(g.count)} ${g.count == 1 ? 'سلفة مفتوحة' : 'سلف مفتوحة'} · أقدمها من ${_daysLabel(store, g.oldestAge)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MoneyText(
                  store,
                  g.total,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: DortmunColors.amberDark,
                  ),
                ),
                const SizedBox(height: 4),
                const StatusPill('أولوية متوسطة', DortmunColors.amberDark),
              ],
            ),
            _alertActions('oldadv:$workerId'),
          ],
        ),
        onTap: worker == null
            ? null
            : () => openRecordDetail(context, store, 'workers', worker),
      ),
    );
  }

  Widget _advanceTile(BuildContext context, Rec advance, String today) {
    final workerId = advance['workerId'] is num
        ? (advance['workerId'] as num).toInt()
        : null;
    final name = store.workerName(workerId);
    final age = _ageDays(strOf(advance, 'date'), today);
    final reason = strOf(advance, 'reason').trim();
    return Card(
      child: ListTile(
        leading: NameAvatar(name, radius: 22),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          '${strOf(advance, 'date')}${age != null && age > 0 ? ' · من ${_daysLabel(store, age)}' : ''}${reason.isEmpty ? '' : ' · $reason'}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoneyText(
              store,
              numOf(advance, 'amount'),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: DortmunColors.violet,
              ),
            ),
            _alertActions('adv:${intOf(advance, 'id')}'),
          ],
        ),
        onTap: () => openRecordDetail(context, store, 'advances', advance),
      ),
    );
  }

  Widget _idleWorkerTile(
    BuildContext context,
    Rec worker,
    String? lastDate,
    int? idleDays,
  ) {
    final name = strOf(worker, 'name');
    final role = strOf(worker, 'role');
    return Card(
      child: ListTile(
        leading: NameAvatar(name, radius: 22),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
          lastDate == null
              ? '${role.isEmpty ? '' : '$role · '}لسه ما اشتغلش ولا يوم مسجل'
              : '${role.isEmpty ? '' : '$role · '}آخر شغل $lastDate · من ${_daysLabel(store, idleDays ?? 0)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StatusPill('متابعة', DortmunColors.blue),
            _alertActions('idle:${intOf(worker, 'id')}'),
            const Icon(Icons.chevron_left),
          ],
        ),
        onTap: () => openRecordDetail(context, store, 'workers', worker),
      ),
    );
  }
}

class _OldAdvances {
  int count = 0;
  double total = 0;
  int oldestAge = 0;
}

/// عدد الأيام من [date] لحد [today] (موجب = في الماضي).
int? _ageDays(String date, String today) {
  final d = DateTime.tryParse('${date}T00:00:00Z');
  final t = DateTime.tryParse('${today}T00:00:00Z');
  if (d == null || t == null) return null;
  return t.difference(d).inDays;
}

String _daysLabel(AppStore store, int days) => switch (days) {
  1 => 'يوم',
  2 => 'يومين',
  _ => '${store.number(days)} يوم',
};

class _SummaryHeader extends StatelessWidget {
  final AppStore store;
  final int total;
  final List<(String, IconData)> chips;
  const _SummaryHeader({
    required this.store,
    required this.total,
    required this.chips,
  });

  @override
  Widget build(BuildContext context) {
    final ok = total == 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: DortmunColors.navyGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: DortmunColors.navy.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  gradient: ok
                      ? DortmunColors.greenGradient
                      : DortmunColors.amberGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  ok
                      ? Icons.verified_outlined
                      : Icons.notifications_active_outlined,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ok
                          ? 'الدنيا تمام'
                          : '${store.number(total)} ${total == 1 ? 'تنبيه' : 'تنبيهات'} محتاجة متابعة',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      ok
                          ? 'مفيش حاجة مستعجلة دلوقتي'
                          : 'راجعهم واحدة واحدة من تحت',
                      style: const TextStyle(color: Color(0xFFBFDBFE)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final chip in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(chip.$2, size: 15, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          chip.$1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
