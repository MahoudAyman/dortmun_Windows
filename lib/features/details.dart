import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/entity_form.dart';
import 'specs.dart';

void openRecordDetail(BuildContext context, AppStore store, String collection, Rec record) {
  Widget page;
  switch (collection) {
    case 'workers':
      page = WorkerDetailPage(store: store, workerId: intOf(record, 'id'));
    case 'projects':
      page = ProjectDetailPage(store: store, projectId: intOf(record, 'id'));
    case 'checks':
      page = CheckDetailPage(store: store, checkId: intOf(record, 'id'));
    default:
      page = RecordDetailPage(store: store, collection: collection, recordId: intOf(record, 'id'));
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

Widget _editButton(BuildContext context, AppStore store, String collection, Rec record) {
  final spec = specForCollection(collection);
  if (spec == null) return const SizedBox.shrink();
  return FilledButton.icon(
    onPressed: () => Navigator.push(context,
        MaterialPageRoute(builder: (_) => EntityFormPage(store: store, spec: spec, existing: record))),
    icon: const Icon(Icons.edit_outlined),
    label: const Text('تعديل'),
  );
}

Widget _historyTile(BuildContext context, AppStore store, String collection, Rec r,
    String title, String subtitle, double? amount, IconData icon, Color color) {
  return Card(
    child: ListTile(
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: amount == null ? const Icon(Icons.chevron_left) : MoneyText(store, amount),
      onTap: () => openRecordDetail(context, store, collection, r),
    ),
  );
}

/// تفاصيل العامل: اشتغل كام، السعر كام، سهر كام، الخصم كام، الصافي، والسجل كامل.
class WorkerDetailPage extends StatelessWidget {
  final AppStore store;
  final int workerId;
  const WorkerDetailPage({super.key, required this.store, required this.workerId});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final w = store.byId('workers', workerId);
        if (w == null) {
          return Scaffold(appBar: AppBar(title: const Text('تفاصيل العامل')),
              body: const Padding(padding: EdgeInsets.all(16), child: EmptyState('العامل غير موجود')));
        }
        final att = store.list('attendances').where((a) => intOf(a, 'workerId') == workerId).toList()
          ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final advs = store.list('advances').where((a) => intOf(a, 'workerId') == workerId).toList()
          ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final deds = store.list('deductions').where((d) => intOf(d, 'workerId') == workerId).toList()
          ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final settles = store.list('settlements').where((s) => intOf(s, 'workerId') == workerId).toList()
          ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final days = att.where((a) => numOf(a, 'dayWorked') != 0).length;
        final nights = att.where((a) => numOf(a, 'nightWorked') != 0).length;
        final gross = workerGross(store, workerId);
        final advOpen = workerAdvances(store, workerId, openOnly: true);
        final advTotal = workerAdvances(store, workerId);
        final dedOpen = workerDeductions(store, workerId, openOnly: true);
        final dedTotal = workerDeductions(store, workerId);
        final paid = settles.fold<double>(0, (s, x) => s + numOf(x, 'netPaid'));
        final cycle = getPaydayCycleInfo(todayIso(),
            intOf(store.settings, 'paydayDayOfMonth') == 0 ? 15 : intOf(store.settings, 'paydayDayOfMonth'));
        final calc = calculateSettlement(
          worker: w, from: cycle.from, to: cycle.to,
          attendances: store.list('attendances'), advances: store.list('advances'),
          extraCashes: store.list('extraCashes'), extras: store.list('extras'),
          deductions: store.list('deductions'),
        );
        // آخر ٦ شهور حضور
        final now = DateTime.now();
        final monthValues = <double>[];
        final monthLabels = <String>[];
        for (var i = 5; i >= 0; i--) {
          final d = DateTime(now.year, now.month - i);
          final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
          monthValues.add(att.where((a) => strOf(a, 'date').startsWith(key) && numOf(a, 'dayWorked') != 0).length.toDouble());
          monthLabels.add('${d.month}/${d.year % 100}');
        }
        final projectsWorked = <int, int>{};
        for (final a in att) {
          projectsWorked[intOf(a, 'projectId')] = (projectsWorked[intOf(a, 'projectId')] ?? 0) + 1;
        }

        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل العامل'), actions: [
            IconButton(
              tooltip: 'تصدير كشف العامل Excel',
              icon: const Icon(Icons.table_chart_outlined),
              onPressed: () async {
                await shareXlsx(buildSheetWorkbook(store, 'attendances', att),
                    'كشف_${strOf(w, 'name')}_${todayIso()}.xlsx');
              },
            ),
          ]),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              GradientHeader(
                title: strOf(w, 'name'),
                subtitle: '${strOf(w, 'role')} · ${boolOf(w, 'active') ? 'نشط' : 'غير نشط'}${strOf(w, 'phone').isEmpty ? '' : ' · ${strOf(w, 'phone')}'}',
                leading: NameAvatar(strOf(w, 'name'), radius: 30, color: DortmunColors.amber),
                trailing: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('صافي الدورة الحالية', style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5)),
                  Text(store.money(calc.netPaid),
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                ]),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.28,
                children: [
                  StatCard(label: 'اشتغل (يوميات)', value: store.number(days), icon: Icons.wb_sunny_outlined, color: DortmunColors.amberDark,
                      subtitle: 'سعر اليومية ${store.money(numOf(w, 'workerDayRate'))}'),
                  StatCard(label: 'سهر (سهرات)', value: store.number(nights), icon: Icons.nightlight_outlined, color: DortmunColors.violet,
                      subtitle: 'سعر السهرة ${store.money(numOf(w, 'workerNightRate'))}'),
                  StatCard(label: 'إجمالي أجره', value: store.money(gross), icon: Icons.payments_outlined, color: DortmunColors.green),
                  StatCard(label: 'قبض فعلياً (تسويات)', value: store.money(paid), icon: Icons.event_available_outlined, color: DortmunColors.blue),
                  StatCard(label: 'سلف مفتوحة عليه', value: store.money(advOpen), icon: Icons.account_balance_wallet_outlined, color: DortmunColors.rose,
                      subtitle: 'إجمالي سلفه ${store.money(advTotal)}'),
                  StatCard(label: 'خصومات مفتوحة', value: store.money(dedOpen), icon: Icons.remove_circle_outline, color: DortmunColors.pink,
                      subtitle: 'إجمالي الخصومات ${store.money(dedTotal)}'),
                ],
              ),
              const SectionTitle('حساب الدورة الحالية — قبض يوم ١٥', icon: Icons.calculate_outlined),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                DetailRow('الفترة', '${cycle.from} إلى ${cycle.to}', icon: Icons.date_range_outlined),
                DetailRow('يوميات الدورة', store.number(calc.days), icon: Icons.wb_sunny_outlined),
                DetailRow('سهرات الدورة', store.number(calc.nights), icon: Icons.nightlight_outlined),
                DetailRow('أجر اليوميات', store.money(calc.dayWages)),
                DetailRow('أجر السهرات', store.money(calc.nightWages)),
                if (calc.extraWages > 0) DetailRow('إضافي وناش', store.money(calc.extraWages)),
                DetailRow('إجمالي الأجر', store.money(calc.grossWages)),
                DetailRow('سلف هتتخصم', store.money(calc.advancesDeducted), valueColor: DortmunColors.rose),
                DetailRow('خصومات هتتخصم', store.money(calc.deductionsDeducted), valueColor: DortmunColors.rose),
                const Divider(height: 22),
                DetailRow('الصافي المستحق للقبض', store.money(calc.netPaid),
                    icon: Icons.payments_outlined, valueColor: DortmunColors.green),
              ]))),
              const SectionTitle('حضوره آخر ٦ شهور', icon: Icons.bar_chart_outlined),
              Card(child: Padding(padding: const EdgeInsets.all(16),
                  child: MiniBarChart(values: monthValues, labels: monthLabels,
                      format: (v) => store.number(v)))),
              if (projectsWorked.isNotEmpty) ...[
                const SectionTitle('اشتغل في مشاريع', icon: Icons.apartment_outlined),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final e in projectsWorked.entries)
                    ActionChip(
                      avatar: const Icon(Icons.apartment_outlined, size: 17),
                      label: Text('${store.projectName(e.key)} · ${store.number(e.value)} يوم'),
                      onPressed: () {
                        final p = store.byId('projects', e.key);
                        if (p != null) openRecordDetail(context, store, 'projects', p);
                      },
                    ),
                ]),
              ],
              const SectionTitle('سجل الحضور', icon: Icons.fact_check_outlined),
              if (att.isEmpty) const EmptyState('لا يوجد حضور مسجل بعد')
              else
                for (final a in att.take(40)) ...[
                  _historyTile(context, store, 'attendances', a,
                      '${strOf(a, 'date')} — ${numOf(a, 'dayWorked') != 0 ? 'يومية' : ''}${numOf(a, 'dayWorked') != 0 && numOf(a, 'nightWorked') != 0 ? ' + ' : ''}${numOf(a, 'nightWorked') != 0 ? 'سهرة' : ''}',
                      store.projectName(intOf(a, 'projectId')),
                      (numOf(a, 'dayWorked') != 0 ? numOf(a, 'workerDayRateSnapshot') : 0) +
                          (numOf(a, 'nightWorked') != 0 ? numOf(a, 'workerNightRateSnapshot') : 0),
                      Icons.how_to_reg_outlined, DortmunColors.green),
                  const SizedBox(height: 9),
                ],
              const SectionTitle('السلف', icon: Icons.payments_outlined),
              if (advs.isEmpty) const EmptyState('لا توجد سلف')
              else
                for (final a in advs) ...[
                  _historyTile(context, store, 'advances', a,
                      'سلفة ${strOf(a, 'date')}',
                      '${strOf(a, 'reason')} · ${a['settlementId'] == null ? 'مفتوحة' : 'اتخصمت'} · من ${custodianLabel(strOf(a, 'fundedBy'), strOf(a, 'fundedByName'))}',
                      numOf(a, 'amount'), Icons.payments_outlined, DortmunColors.amberDark),
                  const SizedBox(height: 9),
                ],
              const SectionTitle('الخصومات', icon: Icons.remove_circle_outline),
              if (deds.isEmpty) const EmptyState('لا توجد خصومات — نظيف ✓')
              else
                for (final d in deds) ...[
                  _historyTile(context, store, 'deductions', d,
                      'خصم ${strOf(d, 'date')}',
                      '${strOf(d, 'reason')} · ${d['settlementId'] == null ? 'مفتوح' : 'اتخصم'}',
                      numOf(d, 'amount'), Icons.remove_circle_outline, DortmunColors.rose),
                  const SizedBox(height: 9),
                ],
              const SectionTitle('التسويات والقبض', icon: Icons.event_available_outlined),
              if (settles.isEmpty) const EmptyState('لا توجد تسويات بعد')
              else
                for (final s in settles) ...[
                  _historyTile(context, store, 'settlements', s,
                      'قبض ${strOf(s, 'date')}',
                      '${strOf(s, 'from')} إلى ${strOf(s, 'to')} · ${store.number(numOf(s, 'days'))} يومية · ${store.number(numOf(s, 'nights'))} سهرة',
                      numOf(s, 'netPaid'), Icons.event_available_outlined, DortmunColors.blue),
                  const SizedBox(height: 9),
                ],
              if (strOf(w, 'notes').isNotEmpty) ...[
                const SectionTitle('ملاحظات', icon: Icons.notes_outlined),
                Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(strOf(w, 'notes')))),
              ],
              const SizedBox(height: 18),
              _editButton(context, store, 'workers', w),
            ],
          ),
        );
      },
    );
  }
}

/// تفاصيل المشروع: مستحق الشركة، العمالة، السلف، المصاريف، الربح، المستخلصات.
class ProjectDetailPage extends StatelessWidget {
  final AppStore store;
  final int projectId;
  const ProjectDetailPage({super.key, required this.store, required this.projectId});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final p = store.byId('projects', projectId);
        if (p == null) {
          return Scaffold(appBar: AppBar(title: const Text('تفاصيل المشروع')),
              body: const Padding(padding: EdgeInsets.all(16), child: EmptyState('المشروع غير موجود')));
        }
        final att = store.list('attendances').where((a) => intOf(a, 'projectId') == projectId).toList();
        final labor = att.fold<double>(0, (s, a) =>
            s + (numOf(a, 'dayWorked') != 0 ? numOf(a, 'workerDayRateSnapshot') : 0) +
                (numOf(a, 'nightWorked') != 0 ? numOf(a, 'workerNightRateSnapshot') : 0));
        final due = att.fold<double>(0, (s, a) =>
            s + (numOf(a, 'dayWorked') != 0 ? numOf(a, 'companyDayRateSnapshot') : 0) +
                (numOf(a, 'nightWorked') != 0 ? numOf(a, 'companyNightRateSnapshot') : 0));
        final advs = store.list('advances').where((a) => a['projectId'] == projectId).toList();
        final exps = store.list('expenses').where((e) => e['projectId'] == projectId).toList();
        final extracts = store.list('extracts').where((e) => intOf(e, 'projectId') == projectId).toList();
        final advTotal = advs.fold<double>(0, (s, a) => s + numOf(a, 'amount'));
        final expTotal = exps.fold<double>(0, (s, e) => s + numOf(e, 'amount'));
        final collected = extracts.fold<double>(0, (s, e) => s + numOf(e, 'paidAmount'));
        final profit = due - labor - expTotal;
        final workerDays = <int, int>{};
        for (final a in att) {
          workerDays[intOf(a, 'workerId')] = (workerDays[intOf(a, 'workerId')] ?? 0) + 1;
        }
        final topWorkers = workerDays.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل المشروع')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              GradientHeader(
                title: strOf(p, 'name'),
                subtitle: 'يومية الشركة ${store.money(numOf(p, 'companyDayRate'))} · سهرة ${store.money(numOf(p, 'companyNightRate'))} · ${boolOf(p, 'active') ? 'نشط' : 'غير نشط'}',
                leading: const Icon(Icons.apartment, color: Colors.white, size: 38),
                trailing: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('صافي الربح', style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5)),
                  Text(store.money(profit), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                ]),
              ),
              const SizedBox(height: 14),
              GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.28, children: [
                StatCard(label: 'مستحق الشركة', value: store.money(due), icon: Icons.apartment_outlined, color: DortmunColors.blue,
                    subtitle: '${store.number(att.length)} تسجيل حضور'),
                StatCard(label: 'أجور العمالة', value: store.money(labor), icon: Icons.engineering_outlined, color: DortmunColors.amberDark),
                StatCard(label: 'سلف على المشروع', value: store.money(advTotal), icon: Icons.payments_outlined, color: DortmunColors.rose),
                StatCard(label: 'مصاريف المشروع', value: store.money(expTotal), icon: Icons.receipt_long_outlined, color: DortmunColors.violet),
                StatCard(label: 'محصّل من مستخلصات', value: store.money(collected), icon: Icons.description_outlined, color: DortmunColors.green),
                StatCard(label: 'هامش الربح', value: due == 0 ? '—' : '${store.number(profit / due * 100)}٪',
                    icon: Icons.trending_up_outlined, color: profit >= 0 ? DortmunColors.green : DortmunColors.rose),
              ]),
              const SectionTitle('أكثر العمال شغلاً هنا', icon: Icons.groups_outlined),
              if (topWorkers.isEmpty) const EmptyState('لا يوجد حضور على المشروع بعد')
              else
                for (final e in topWorkers.take(12)) ...[
                  Card(child: ListTile(
                    leading: NameAvatar(store.workerName(e.key), radius: 21),
                    title: Text(store.workerName(e.key), style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('${store.number(e.value)} يوم حضور'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () {
                      final w = store.byId('workers', e.key);
                      if (w != null) openRecordDetail(context, store, 'workers', w);
                    },
                  )),
                  const SizedBox(height: 9),
                ],
              const SectionTitle('المستخلصات', icon: Icons.description_outlined),
              if (extracts.isEmpty) const EmptyState('لا توجد مستخلصات')
              else
                for (final e in extracts) ...[
                  _historyTile(context, store, 'extracts', e,
                      'مستخلص ${strOf(e, 'number')}',
                      '${strOf(e, 'from')} إلى ${strOf(e, 'to')} · مطالبة ${store.money(numOf(e, 'claimedAmount'))}',
                      numOf(e, 'paidAmount'), Icons.description_outlined, DortmunColors.blue),
                  const SizedBox(height: 9),
                ],
              const SectionTitle('مصاريف المشروع', icon: Icons.receipt_long_outlined),
              if (exps.isEmpty) const EmptyState('لا توجد مصاريف')
              else
                for (final e in exps.take(30)) ...[
                  _historyTile(context, store, 'expenses', e, strOf(e, 'category'),
                      '${strOf(e, 'date')} · ${strOf(e, 'note')}', numOf(e, 'amount'),
                      Icons.receipt_long_outlined, DortmunColors.violet),
                  const SizedBox(height: 9),
                ],
              if (strOf(p, 'notes').isNotEmpty) ...[
                const SectionTitle('ملاحظات', icon: Icons.notes_outlined),
                Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(strOf(p, 'notes')))),
              ],
              const SizedBox(height: 18),
              _editButton(context, store, 'projects', p),
            ],
          ),
        );
      },
    );
  }
}

/// تفاصيل الشيك: المسحوب، الباقي في البنك والجيب، والحركات المرتبطة.
class CheckDetailPage extends StatelessWidget {
  final AppStore store;
  final int checkId;
  const CheckDetailPage({super.key, required this.store, required this.checkId});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final c = store.byId('checks', checkId);
        if (c == null) {
          return Scaffold(appBar: AppBar(title: const Text('تفاصيل الشيك')),
              body: const Padding(padding: EdgeInsets.all(16), child: EmptyState('الشيك غير موجود')));
        }
        final linkedAdv = store.list('advances').where((a) => a['checkId'] == checkId).toList();
        final linkedExp = store.list('expenses').where((e) => e['checkId'] == checkId).toList();
        final spentFromCheck = linkedAdv.fold<double>(0, (s, a) => s + numOf(a, 'amount')) +
            linkedExp.fold<double>(0, (s, e) => s + numOf(e, 'amount'));
        final withdrawn = numOf(c, 'withdrawnAmount');
        final amount = numOf(c, 'amount');
        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل الشيك')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              GradientHeader(
                title: 'شيك ${strOf(c, 'number')}',
                subtitle: '${strOf(c, 'direction')} · ${strOf(c, 'bank')} · استحقاق ${strOf(c, 'dueDate')}',
                leading: const Icon(Icons.account_balance, color: Colors.white, size: 38),
                trailing: StatusPill(strOf(c, 'status'),
                    strOf(c, 'status') == 'اتصرف' ? DortmunColors.green : DortmunColors.amber),
              ),
              const SizedBox(height: 14),
              GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.28, children: [
                StatCard(label: 'قيمة الشيك', value: store.money(amount), icon: Icons.account_balance_outlined, color: DortmunColors.blue),
                StatCard(label: 'المسحوب كاش', value: store.money(withdrawn), icon: Icons.payments_outlined, color: DortmunColors.amberDark),
                StatCard(label: 'باقي في البنك', value: store.money(amount - withdrawn), icon: Icons.savings_outlined, color: DortmunColors.violet),
                StatCard(label: 'باقي في الجيب منه', value: store.money(withdrawn - spentFromCheck), icon: Icons.wallet_outlined, color: DortmunColors.green,
                    subtitle: 'اتصرف منه ${store.money(spentFromCheck)}'),
              ]),
              const SizedBox(height: 14),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                DetailRow('نسبة المسحوب', amount == 0 ? '—' : '${store.number(withdrawn / amount * 100)}٪', icon: Icons.percent_outlined),
                const SizedBox(height: 6),
                GradientProgress(value: amount == 0 ? 0 : withdrawn / amount),
                const SizedBox(height: 8),
                DetailRow('مصاريف السحب', store.money(numOf(c, 'withdrawalFee'))),
                DetailRow('وصل / اتصرف من حساب', custodianLabel(strOf(c, 'custodian'), strOf(c, 'custodianName'))),
                DetailRow('المشروع', store.projectName(c['projectId'] is num ? (c['projectId'] as num).toInt() : null)),
                if (strOf(c, 'notes').isNotEmpty) DetailRow('ملاحظات', strOf(c, 'notes')),
              ]))),
              const SectionTitle('حركات اتصرفت من الشيك', icon: Icons.swap_vert_outlined),
              if (linkedAdv.isEmpty && linkedExp.isEmpty) const EmptyState('لا توجد حركات مرتبطة بالشيك')
              else ...[
                for (final a in linkedAdv) ...[
                  _historyTile(context, store, 'advances', a,
                      'سلفة ${store.workerName(a['workerId'] is num ? (a['workerId'] as num).toInt() : null)}',
                      strOf(a, 'date'), numOf(a, 'amount'), Icons.payments_outlined, DortmunColors.amberDark),
                  const SizedBox(height: 9),
                ],
                for (final e in linkedExp) ...[
                  _historyTile(context, store, 'expenses', e, 'مصروف ${strOf(e, 'category')}',
                      strOf(e, 'date'), numOf(e, 'amount'), Icons.receipt_long_outlined, DortmunColors.violet),
                  const SizedBox(height: 9),
                ],
              ],
              const SizedBox(height: 18),
              _editButton(context, store, 'checks', c),
            ],
          ),
        );
      },
    );
  }
}

/// تفاصيل أمين العهدة: فودافون/جيب وكل حركاته.
class CustodianDetailPage extends StatelessWidget {
  final AppStore store;
  final String custodianId;
  const CustodianDetailPage({super.key, required this.store, required this.custodianId});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final b = store.custodianBalances.byCustodian[custodianId]!;
        final movements = <(String, String, String, double, String, Rec)>[];
        for (final p in store.list('incomingPayments')) {
          if (strOf(p, 'receivedBy') == custodianId) {
            movements.add((strOf(p, 'date'), 'مقبوض من ${strOf(p, 'sourceName')}', 'وارد', numOf(p, 'amount'), 'incomingPayments', p));
          }
        }
        for (final a in store.list('advances')) {
          if (strOf(a, 'fundedBy') == custodianId) {
            movements.add((strOf(a, 'date'), 'سلفة ${store.workerName(a['workerId'] is num ? (a['workerId'] as num).toInt() : null)}',
                strOf(a, 'paidFrom') == 'vodafone' ? 'من فودافون' : 'من الجيب', -numOf(a, 'amount'), 'advances', a));
          }
        }
        for (final e in store.list('expenses')) {
          if (strOf(e, 'paidBy') == custodianId) {
            movements.add((strOf(e, 'date'), 'مصروف ${strOf(e, 'category')}',
                strOf(e, 'paidFrom') == 'vodafone' ? 'من فودافون' : 'من الجيب', -numOf(e, 'amount'), 'expenses', e));
          }
        }
        for (final s in store.list('settlements')) {
          if (strOf(s, 'paidBy') == custodianId) {
            movements.add((strOf(s, 'date'), 'قبض ${store.workerName(s['workerId'] is num ? (s['workerId'] as num).toInt() : null)}',
                'تسوية', -numOf(s, 'netPaid'), 'settlements', s));
          }
        }
        for (final t in store.list('custodianTransfers')) {
          if (strOf(t, 'kind') == 'transfer' && strOf(t, 'toCustodian') == custodianId) {
            movements.add((strOf(t, 'date'), 'تحويل وصله من ${custodianLabel(strOf(t, 'fromCustodian'), strOf(t, 'fromCustodianName'))}',
                'تحويل وارد', numOf(t, 'amount'), 'custodianTransfers', t));
          }
          if (strOf(t, 'kind') == 'transfer' && strOf(t, 'fromCustodian') == custodianId) {
            movements.add((strOf(t, 'date'), 'حوّل لـ ${custodianLabel(strOf(t, 'toCustodian'), strOf(t, 'toCustodianName'))}',
                'تحويل صادر', -numOf(t, 'amount'), 'custodianTransfers', t));
          }
          if (strOf(t, 'kind') != 'transfer' && strOf(t, 'fromCustodian') == custodianId) {
            movements.add((strOf(t, 'date'), 'سحب من فودافون لجيبه', 'سحب جيب', 0, 'custodianTransfers', t));
          }
        }
        movements.sort((a, b2) => b2.$1.compareTo(a.$1));

        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل أمين العهدة')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              GradientHeader(
                title: b.name,
                subtitle: 'أمين عهدة — كل جنيه معاه متتبع',
                leading: NameAvatar(b.name, radius: 30, color: DortmunColors.amber),
                trailing: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('الإجمالي معاه', style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5)),
                  Text(store.money(b.balance), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                ]),
              ),
              const SizedBox(height: 14),
              Card(child: Padding(padding: const EdgeInsets.all(18), child: Row(children: [
                DonutChart(a: b.vodafoneBalance, b: b.pocketBalance, size: 118,
                    center: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(store.money(b.balance), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                      const Text('الإجمالي', style: TextStyle(fontSize: 10.5)),
                    ])),
                const SizedBox(width: 16),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  DetailRow('على فودافون كاش', store.money(b.vodafoneBalance), icon: Icons.phone_android, valueColor: DortmunColors.blue),
                  DetailRow('في الجيب (كاش)', store.money(b.pocketBalance), icon: Icons.wallet_outlined, valueColor: DortmunColors.green),
                  DetailRow('اللي وصله', store.money(b.received)),
                  DetailRow('اللي صرفه', store.money(b.paid)),
                  DetailRow('منها سلف', store.money(b.advancesPaid)),
                  DetailRow('مصاريف سحب', store.money(b.withdrawalFees)),
                ])),
              ]))),
              const SectionTitle('كل حركاته', icon: Icons.swap_vert_outlined),
              if (movements.isEmpty) const EmptyState('لا توجد حركات بعد')
              else
                for (final m in movements.take(80)) ...[
                  _historyTile(context, store, m.$5, m.$6, m.$2, '${m.$1} · ${m.$3}',
                      m.$4 == 0 ? null : m.$4,
                      m.$4 > 0 ? Icons.arrow_downward : (m.$4 < 0 ? Icons.arrow_upward : Icons.swap_horiz),
                      m.$4 > 0 ? DortmunColors.green : DortmunColors.rose),
                  const SizedBox(height: 9),
                ],
            ],
          ),
        );
      },
    );
  }
}

/// تفاصيل أي سجل عام: كل حقوله بأسماء عربية + زر تعديل.
class RecordDetailPage extends StatelessWidget {
  final AppStore store;
  final String collection;
  final int recordId;
  const RecordDetailPage({super.key, required this.store, required this.collection, required this.recordId});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final r = store.byId(collection, recordId);
        final def = sheetDefs().where((d) => d.collection == collection).firstOrNull;
        if (r == null || def == null) {
          return Scaffold(appBar: AppBar(title: const Text('تفاصيل')),
              body: const Padding(padding: EdgeInsets.all(16), child: EmptyState('السجل غير موجود')));
        }
        final spec = specForCollection(collection);
        final title = spec?.tileTitle(store, r) ?? def.label;
        final amount = spec?.tileAmount(r);
        return Scaffold(
          appBar: AppBar(title: Text('تفاصيل — ${def.label}')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              GradientHeader(
                title: title,
                subtitle: def.label,
                leading: Icon(spec?.icon ?? Icons.description_outlined, color: Colors.white, size: 36),
                trailing: amount == null
                    ? null
                    : Text(store.money(amount),
                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 14),
              Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                for (final col in def.columns)
                  DetailRow(col.label, cellDisplay(store, col, r).isEmpty ? '—' : cellDisplay(store, col, r)),
              ]))),
              const SizedBox(height: 18),
              _editButton(context, store, collection, r),
              const SizedBox(height: 10),
              Text(store.refuseDeletion(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5)),
            ],
          ),
        );
      },
    );
  }
}
