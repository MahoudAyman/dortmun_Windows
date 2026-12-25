import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/entity_form.dart';
import 'specs.dart';

void openRecordDetail(
  BuildContext context,
  AppStore store,
  String collection,
  Rec record,
) {
  Widget page;
  switch (collection) {
    case 'workers':
      page = WorkerDetailPage(store: store, workerId: intOf(record, 'id'));
    case 'projects':
      page = ProjectDetailPage(store: store, projectId: intOf(record, 'id'));
    case 'checks':
      page = CheckDetailPage(store: store, checkId: intOf(record, 'id'));
    default:
      page = RecordDetailPage(
        store: store,
        collection: collection,
        recordId: intOf(record, 'id'),
      );
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

/// جسم التفاصيل بدون Scaffold — للعرض جنب القائمة في الشاشات الواسعة
/// (master-detail). نفس المحتوى والحسابات بالضبط، بدون شريط علوي.
Widget detailBodyFor(AppStore store, String collection, Rec record) {
  switch (collection) {
    case 'workers':
      return WorkerDetailPage(
        store: store,
        workerId: intOf(record, 'id'),
        embedded: true,
      );
    case 'projects':
      return ProjectDetailPage(
        store: store,
        projectId: intOf(record, 'id'),
        embedded: true,
      );
    case 'checks':
      return CheckDetailPage(
        store: store,
        checkId: intOf(record, 'id'),
        embedded: true,
      );
    default:
      return RecordDetailPage(
        store: store,
        collection: collection,
        recordId: intOf(record, 'id'),
        embedded: true,
      );
  }
}

Widget _editButton(
  BuildContext context,
  AppStore store,
  String collection,
  Rec record,
) {
  final spec = specForCollection(collection);
  if (spec == null) return const SizedBox.shrink();
  return FilledButton.icon(
    onPressed: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EntityFormPage(store: store, spec: spec, existing: record),
      ),
    ),
    icon: const Icon(Icons.edit_outlined),
    label: const Text('تعديل'),
  );
}

Widget _historyTile(
  BuildContext context,
  AppStore store,
  String collection,
  Rec r,
  String title,
  String subtitle,
  double? amount,
  IconData icon,
  Color color,
) {
  return Card(
    child: ListTile(
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: amount == null
          ? const Icon(Icons.chevron_left)
          : MoneyText(store, amount),
      onTap: () => openRecordDetail(context, store, collection, r),
    ),
  );
}

/// تفاصيل العامل: اشتغل كام، السعر كام، سهر كام، الخصم كام، الصافي، والسجل كامل.
class WorkerDetailPage extends StatelessWidget {
  final AppStore store;
  final bool embedded;
  final int workerId;
  const WorkerDetailPage({
    super.key,
    required this.store,
    required this.workerId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final w = store.byId('workers', workerId);
        if (w == null) {
          const empty = Padding(
            padding: EdgeInsets.all(16),
            child: EmptyState('العامل غير موجود'),
          );
          return embedded
              ? empty
              : Scaffold(
                  appBar: AppBar(title: const Text('تفاصيل العامل')),
                  body: empty,
                );
        }
        final att =
            store
                .list('attendances')
                .where((a) => intOf(a, 'workerId') == workerId)
                .toList()
              ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final advs =
            store
                .list('advances')
                .where((a) => intOf(a, 'workerId') == workerId)
                .toList()
              ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final deds =
            store
                .list('deductions')
                .where((d) => intOf(d, 'workerId') == workerId)
                .toList()
              ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final settles =
            store
                .list('settlements')
                .where((s) => intOf(s, 'workerId') == workerId)
                .toList()
              ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        final days = att.where((a) => numOf(a, 'dayWorked') != 0).length;
        final nights = att.where((a) => numOf(a, 'nightWorked') != 0).length;
        final gross = workerGross(store, workerId);
        final advOpen = workerAdvances(store, workerId, openOnly: true);
        final advTotal = workerAdvances(store, workerId);
        final dedOpen = workerDeductions(store, workerId, openOnly: true);
        final dedTotal = workerDeductions(store, workerId);
        final paid = settles.fold<double>(0, (s, x) => s + numOf(x, 'netPaid'));
        final cycle = getPaydayCycleInfo(
          todayIso(),
          intOf(store.settings, 'paydayDayOfMonth') == 0
              ? 15
              : intOf(store.settings, 'paydayDayOfMonth'),
        );
        final calc = calculateSettlement(
          worker: w,
          from: cycle.from,
          to: cycle.to,
          attendances: store.list('attendances'),
          advances: store.list('advances'),
          extraCashes: store.list('extraCashes'),
          extras: store.list('extras'),
          deductions: store.list('deductions'),
        );
        // آخر ٦ شهور حضور
        final now = DateTime.now();
        final monthValues = <double>[];
        final monthLabels = <String>[];
        for (var i = 5; i >= 0; i--) {
          final d = DateTime(now.year, now.month - i);
          final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
          monthValues.add(
            att
                .where(
                  (a) =>
                      strOf(a, 'date').startsWith(key) &&
                      numOf(a, 'dayWorked') != 0,
                )
                .length
                .toDouble(),
          );
          monthLabels.add('${d.month}/${d.year % 100}');
        }
        final projectsWorked = <int, int>{};
        for (final a in att) {
          projectsWorked[intOf(a, 'projectId')] =
              (projectsWorked[intOf(a, 'projectId')] ?? 0) + 1;
        }

        final body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            GradientHeader(
              title: strOf(w, 'name'),
              subtitle:
                  '${strOf(w, 'role')} · ${boolOf(w, 'active') ? 'نشط' : 'غير نشط'}${strOf(w, 'phone').isEmpty ? '' : ' · ${strOf(w, 'phone')}'}',
              leading: NameAvatar(
                strOf(w, 'name'),
                radius: 30,
                color: DortmunColors.amber,
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'صافي الدورة الحالية',
                    style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5),
                  ),
                  Text(
                    store.money(calc.netPaid),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 1200 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.28,
              children: [
                StatCard(
                  label: 'اشتغل (يوميات)',
                  value: store.number(days),
                  icon: Icons.wb_sunny_outlined,
                  color: DortmunColors.amberDark,
                  subtitle:
                      'سعر اليومية ${store.money(numOf(w, 'workerDayRate'))}',
                ),
                StatCard(
                  label: 'سهر (سهرات)',
                  value: store.number(nights),
                  icon: Icons.nightlight_outlined,
                  color: DortmunColors.violet,
                  subtitle:
                      'سعر السهرة ${store.money(numOf(w, 'workerNightRate'))}',
                ),
                StatCard(
                  label: 'إجمالي أجره',
                  value: store.money(gross),
                  icon: Icons.payments_outlined,
                  color: DortmunColors.green,
                ),
                StatCard(
                  label: 'قبض فعلياً (تسويات)',
                  value: store.money(paid),
                  icon: Icons.event_available_outlined,
                  color: DortmunColors.blue,
                ),
                StatCard(
                  label: 'سلف مفتوحة عليه',
                  value: store.money(advOpen),
                  icon: Icons.account_balance_wallet_outlined,
                  color: DortmunColors.rose,
                  subtitle: 'إجمالي سلفه ${store.money(advTotal)}',
                ),
                StatCard(
                  label: 'خصومات مفتوحة',
                  value: store.money(dedOpen),
                  icon: Icons.remove_circle_outline,
                  color: DortmunColors.pink,
                  subtitle: 'إجمالي الخصومات ${store.money(dedTotal)}',
                ),
              ],
            ),
            const SectionTitle(
              'حساب الدورة الحالية — قبض يوم ١٥',
              icon: Icons.calculate_outlined,
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    DetailRow(
                      'الفترة',
                      '${cycle.from} إلى ${cycle.to}',
                      icon: Icons.date_range_outlined,
                    ),
                    DetailRow(
                      'يوميات الدورة',
                      store.number(calc.days),
                      icon: Icons.wb_sunny_outlined,
                    ),
                    DetailRow(
                      'سهرات الدورة',
                      store.number(calc.nights),
                      icon: Icons.nightlight_outlined,
                    ),
                    DetailRow('أجر اليوميات', store.money(calc.dayWages)),
                    DetailRow('أجر السهرات', store.money(calc.nightWages)),
                    if (calc.extraWages > 0)
                      DetailRow('إضافي وناش', store.money(calc.extraWages)),
                    DetailRow('إجمالي الأجر', store.money(calc.grossWages)),
                    DetailRow(
                      'سلف هتتخصم',
                      store.money(calc.advancesDeducted),
                      valueColor: DortmunColors.rose,
                    ),
                    DetailRow(
                      'خصومات هتتخصم',
                      store.money(calc.deductionsDeducted),
                      valueColor: DortmunColors.rose,
                    ),
                    const Divider(height: 22),
                    DetailRow(
                      'الصافي المستحق للقبض',
                      store.money(calc.netPaid),
                      icon: Icons.payments_outlined,
                      valueColor: DortmunColors.green,
                    ),
                  ],
                ),
              ),
            ),
            const SectionTitle(
              'حضوره آخر ٦ شهور',
              icon: Icons.bar_chart_outlined,
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: MiniBarChart(
                  values: monthValues,
                  labels: monthLabels,
                  format: (v) => store.number(v),
                ),
              ),
            ),
            if (projectsWorked.isNotEmpty) ...[
              const SectionTitle(
                'اشتغل في مشاريع',
                icon: Icons.apartment_outlined,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in projectsWorked.entries)
                    ActionChip(
                      avatar: const Icon(Icons.apartment_outlined, size: 17),
                      label: Text(
                        '${store.projectName(e.key)} · ${store.number(e.value)} يوم',
                      ),
                      onPressed: () {
                        final p = store.byId('projects', e.key);
                        if (p != null) {
                          openRecordDetail(context, store, 'projects', p);
                        }
                      },
                    ),
                ],
              ),
            ],
            const SectionTitle('سجل الحضور', icon: Icons.fact_check_outlined),
            if (att.isEmpty)
              const EmptyState('لا يوجد حضور مسجل بعد')
            else
              for (final a in att.take(40)) ...[
                _historyTile(
                  context,
                  store,
                  'attendances',
                  a,
                  '${strOf(a, 'date')} — ${numOf(a, 'dayWorked') != 0 ? 'يومية' : ''}${numOf(a, 'dayWorked') != 0 && numOf(a, 'nightWorked') != 0 ? ' + ' : ''}${numOf(a, 'nightWorked') != 0 ? 'سهرة' : ''}',
                  store.projectName(intOf(a, 'projectId')),
                  (numOf(a, 'dayWorked') != 0
                          ? numOf(a, 'workerDayRateSnapshot')
                          : 0) +
                      (numOf(a, 'nightWorked') != 0
                          ? numOf(a, 'workerNightRateSnapshot')
                          : 0),
                  Icons.how_to_reg_outlined,
                  DortmunColors.green,
                ),
                const SizedBox(height: 9),
              ],
            const SectionTitle('السلف', icon: Icons.payments_outlined),
            if (advs.isEmpty)
              const EmptyState('لا توجد سلف')
            else
              for (final a in advs) ...[
                _historyTile(
                  context,
                  store,
                  'advances',
                  a,
                  'سلفة ${strOf(a, 'date')}',
                  '${strOf(a, 'reason')} · ${a['settlementId'] == null ? 'مفتوحة' : 'اتخصمت'} · من ${custodianLabel(strOf(a, 'fundedBy'), strOf(a, 'fundedByName'))}',
                  numOf(a, 'amount'),
                  Icons.payments_outlined,
                  DortmunColors.amberDark,
                ),
                const SizedBox(height: 9),
              ],
            const SectionTitle('الخصومات', icon: Icons.remove_circle_outline),
            if (deds.isEmpty)
              const EmptyState('لا توجد خصومات — نظيف ✓')
            else
              for (final d in deds) ...[
                _historyTile(
                  context,
                  store,
                  'deductions',
                  d,
                  'خصم ${strOf(d, 'date')}',
                  '${strOf(d, 'reason')} · ${d['settlementId'] == null ? 'مفتوح' : 'اتخصم'}',
                  numOf(d, 'amount'),
                  Icons.remove_circle_outline,
                  DortmunColors.rose,
                ),
                const SizedBox(height: 9),
              ],
            const SectionTitle(
              'التسويات والقبض',
              icon: Icons.event_available_outlined,
            ),
            if (settles.isEmpty)
              const EmptyState('لا توجد تسويات بعد')
            else
              for (final s in settles) ...[
                _historyTile(
                  context,
                  store,
                  'settlements',
                  s,
                  'قبض ${strOf(s, 'date')}',
                  '${strOf(s, 'from')} إلى ${strOf(s, 'to')} · ${store.number(numOf(s, 'days'))} يومية · ${store.number(numOf(s, 'nights'))} سهرة',
                  numOf(s, 'netPaid'),
                  Icons.event_available_outlined,
                  DortmunColors.blue,
                ),
                const SizedBox(height: 9),
              ],
            if (strOf(w, 'notes').isNotEmpty) ...[
              const SectionTitle('ملاحظات', icon: Icons.notes_outlined),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(strOf(w, 'notes')),
                ),
              ),
            ],
            const SizedBox(height: 18),
            _editButton(context, store, 'workers', w),
          ],
        );
        if (embedded) return body;
        return Scaffold(
          appBar: AppBar(
            title: const Text('تفاصيل العامل'),
            actions: [
              IconButton(
                tooltip: 'تصدير كشف العامل Excel',
                icon: const Icon(Icons.table_chart_outlined),
                onPressed: () async {
                  await shareXlsx(
                    buildSheetWorkbook(store, 'attendances', att),
                    'كشف_${strOf(w, 'name')}_${todayIso()}.xlsx',
                  );
                },
              ),
            ],
          ),
          body: body,
        );
      },
    );
  }
}

/// تفاصيل المشروع: مستحق الشركة، العمالة، السلف، المصاريف، الربح، المستخلصات.
class ProjectDetailPage extends StatelessWidget {
  final AppStore store;
  final bool embedded;
  final int projectId;
  const ProjectDetailPage({
    super.key,
    required this.store,
    required this.projectId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final p = store.byId('projects', projectId);
        if (p == null) {
          const empty = Padding(
            padding: EdgeInsets.all(16),
            child: EmptyState('المشروع غير موجود'),
          );
          return embedded
              ? empty
              : Scaffold(
                  appBar: AppBar(title: const Text('تفاصيل المشروع')),
                  body: empty,
                );
        }
        final att = store
            .list('attendances')
            .where((a) => intOf(a, 'projectId') == projectId)
            .toList();
        final labor = att.fold<double>(
          0,
          (s, a) =>
              s +
              (numOf(a, 'dayWorked') != 0
                  ? numOf(a, 'workerDayRateSnapshot')
                  : 0) +
              (numOf(a, 'nightWorked') != 0
                  ? numOf(a, 'workerNightRateSnapshot')
                  : 0),
        );
        final due = att.fold<double>(
          0,
          (s, a) =>
              s +
              (numOf(a, 'dayWorked') != 0
                  ? numOf(a, 'companyDayRateSnapshot')
                  : 0) +
              (numOf(a, 'nightWorked') != 0
                  ? numOf(a, 'companyNightRateSnapshot')
                  : 0),
        );
        final advs = store
            .list('advances')
            .where((a) => a['projectId'] == projectId)
            .toList();
        final exps = store
            .list('expenses')
            .where((e) => e['projectId'] == projectId)
            .toList();
        final extracts = store
            .list('extracts')
            .where((e) => intOf(e, 'projectId') == projectId)
            .toList();
        final advTotal = advs.fold<double>(0, (s, a) => s + numOf(a, 'amount'));
        final expTotal = exps.fold<double>(0, (s, e) => s + numOf(e, 'amount'));
        final collected = extracts.fold<double>(
          0,
          (s, e) => s + numOf(e, 'paidAmount'),
        );
        final profit = due - labor - expTotal;
        final workerDays = <int, int>{};
        for (final a in att) {
          workerDays[intOf(a, 'workerId')] =
              (workerDays[intOf(a, 'workerId')] ?? 0) + 1;
        }
        final topWorkers = workerDays.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        final body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            GradientHeader(
              title: strOf(p, 'name'),
              subtitle:
                  'يومية الشركة ${store.money(numOf(p, 'companyDayRate'))} · سهرة ${store.money(numOf(p, 'companyNightRate'))} · ${boolOf(p, 'active') ? 'نشط' : 'غير نشط'}',
              leading: const Icon(
                Icons.apartment,
                color: Colors.white,
                size: 38,
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'صافي الربح',
                    style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5),
                  ),
                  Text(
                    store.money(profit),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 1200 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.28,
              children: [
                StatCard(
                  label: 'مستحق الشركة',
                  value: store.money(due),
                  icon: Icons.apartment_outlined,
                  color: DortmunColors.blue,
                  subtitle: '${store.number(att.length)} تسجيل حضور',
                ),
                StatCard(
                  label: 'أجور العمالة',
                  value: store.money(labor),
                  icon: Icons.engineering_outlined,
                  color: DortmunColors.amberDark,
                ),
                StatCard(
                  label: 'سلف على المشروع',
                  value: store.money(advTotal),
                  icon: Icons.payments_outlined,
                  color: DortmunColors.rose,
                ),
                StatCard(
                  label: 'مصاريف المشروع',
                  value: store.money(expTotal),
                  icon: Icons.receipt_long_outlined,
                  color: DortmunColors.violet,
                ),
                StatCard(
                  label: 'محصّل من مستخلصات',
                  value: store.money(collected),
                  icon: Icons.description_outlined,
                  color: DortmunColors.green,
                ),
                StatCard(
                  label: 'هامش الربح',
                  value: due == 0
                      ? '—'
                      : '${store.number(profit / due * 100)}٪',
                  icon: Icons.trending_up_outlined,
                  color: profit >= 0 ? DortmunColors.green : DortmunColors.rose,
                ),
              ],
            ),
            const SectionTitle(
              'أكثر العمال شغلاً هنا',
              icon: Icons.groups_outlined,
            ),
            if (topWorkers.isEmpty)
              const EmptyState('لا يوجد حضور على المشروع بعد')
            else
              for (final e in topWorkers.take(12)) ...[
                Card(
                  child: ListTile(
                    leading: NameAvatar(store.workerName(e.key), radius: 21),
                    title: Text(
                      store.workerName(e.key),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text('${store.number(e.value)} يوم حضور'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () {
                      final w = store.byId('workers', e.key);
                      if (w != null) {
                        openRecordDetail(context, store, 'workers', w);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 9),
              ],
            const SectionTitle('المستخلصات', icon: Icons.description_outlined),
            if (extracts.isEmpty)
              const EmptyState('لا توجد مستخلصات')
            else
              for (final e in extracts) ...[
                _historyTile(
                  context,
                  store,
                  'extracts',
                  e,
                  'مستخلص ${strOf(e, 'number')}',
                  '${strOf(e, 'from')} إلى ${strOf(e, 'to')} · مطالبة ${store.money(numOf(e, 'claimedAmount'))}',
                  numOf(e, 'paidAmount'),
                  Icons.description_outlined,
                  DortmunColors.blue,
                ),
                const SizedBox(height: 9),
              ],
            const SectionTitle(
              'مصاريف المشروع',
              icon: Icons.receipt_long_outlined,
            ),
            if (exps.isEmpty)
              const EmptyState('لا توجد مصاريف')
            else
              for (final e in exps.take(30)) ...[
                _historyTile(
                  context,
                  store,
                  'expenses',
                  e,
                  strOf(e, 'category'),
                  '${strOf(e, 'date')} · ${strOf(e, 'note')}',
                  numOf(e, 'amount'),
                  Icons.receipt_long_outlined,
                  DortmunColors.violet,
                ),
                const SizedBox(height: 9),
              ],
            if (strOf(p, 'notes').isNotEmpty) ...[
              const SectionTitle('ملاحظات', icon: Icons.notes_outlined),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(strOf(p, 'notes')),
                ),
              ),
            ],
            const SizedBox(height: 18),
            _editButton(context, store, 'projects', p),
          ],
        );
        if (embedded) return body;
        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل المشروع')),
          body: body,
        );
      },
    );
  }
}

/// تفاصيل الشيك: المسحوب، الباقي في البنك والجيب، والحركات المرتبطة.
class CheckDetailPage extends StatelessWidget {
  final AppStore store;
  final bool embedded;
  final int checkId;
  const CheckDetailPage({
    super.key,
    required this.store,
    required this.checkId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final c = store.byId('checks', checkId);
        if (c == null) {
          const empty = Padding(
            padding: EdgeInsets.all(16),
            child: EmptyState('الشيك غير موجود'),
          );
          return embedded
              ? empty
              : Scaffold(
                  appBar: AppBar(title: const Text('تفاصيل الشيك')),
                  body: empty,
                );
        }
        final linkedAdv = store
            .list('advances')
            .where((a) => a['checkId'] == checkId)
            .toList();
        final linkedExp = store
            .list('expenses')
            .where((e) => e['checkId'] == checkId)
            .toList();
        final spentFromCheck =
            linkedAdv.fold<double>(0, (s, a) => s + numOf(a, 'amount')) +
            linkedExp.fold<double>(0, (s, e) => s + numOf(e, 'amount'));
        final withdrawn = numOf(c, 'withdrawnAmount');
        final amount = numOf(c, 'amount');
        final body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            GradientHeader(
              title: 'شيك ${strOf(c, 'number')}',
              subtitle:
                  '${strOf(c, 'direction')} · ${strOf(c, 'bank')} · استحقاق ${strOf(c, 'dueDate')}',
              leading: const Icon(
                Icons.account_balance,
                color: Colors.white,
                size: 38,
              ),
              trailing: StatusPill(
                strOf(c, 'status'),
                strOf(c, 'status') == 'اتصرف'
                    ? DortmunColors.green
                    : DortmunColors.amber,
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 1200 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.28,
              children: [
                StatCard(
                  label: 'قيمة الشيك',
                  value: store.money(amount),
                  icon: Icons.account_balance_outlined,
                  color: DortmunColors.blue,
                ),
                StatCard(
                  label: 'المسحوب كاش',
                  value: store.money(withdrawn),
                  icon: Icons.payments_outlined,
                  color: DortmunColors.amberDark,
                ),
                StatCard(
                  label: 'باقي في البنك',
                  value: store.money(amount - withdrawn),
                  icon: Icons.savings_outlined,
                  color: DortmunColors.violet,
                ),
                StatCard(
                  label: 'باقي في الجيب منه',
                  value: store.money(withdrawn - spentFromCheck),
                  icon: Icons.wallet_outlined,
                  color: DortmunColors.green,
                  subtitle: 'اتصرف منه ${store.money(spentFromCheck)}',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    DetailRow(
                      'نسبة المسحوب',
                      amount == 0
                          ? '—'
                          : '${store.number(withdrawn / amount * 100)}٪',
                      icon: Icons.percent_outlined,
                    ),
                    const SizedBox(height: 6),
                    GradientProgress(
                      value: amount == 0 ? 0 : withdrawn / amount,
                    ),
                    const SizedBox(height: 8),
                    DetailRow(
                      'مصاريف السحب',
                      store.money(numOf(c, 'withdrawalFee')),
                    ),
                    DetailRow(
                      'وصل / اتصرف من حساب',
                      custodianLabel(
                        strOf(c, 'custodian'),
                        strOf(c, 'custodianName'),
                      ),
                    ),
                    DetailRow(
                      'المشروع',
                      store.projectName(
                        c['projectId'] is num
                            ? (c['projectId'] as num).toInt()
                            : null,
                      ),
                    ),
                    if (strOf(c, 'notes').isNotEmpty)
                      DetailRow('ملاحظات', strOf(c, 'notes')),
                  ],
                ),
              ),
            ),
            const SectionTitle(
              'حركات اتصرفت من الشيك',
              icon: Icons.swap_vert_outlined,
            ),
            if (linkedAdv.isEmpty && linkedExp.isEmpty)
              const EmptyState('لا توجد حركات مرتبطة بالشيك')
            else ...[
              for (final a in linkedAdv) ...[
                _historyTile(
                  context,
                  store,
                  'advances',
                  a,
                  'سلفة ${store.workerName(a['workerId'] is num ? (a['workerId'] as num).toInt() : null)}',
                  strOf(a, 'date'),
                  numOf(a, 'amount'),
                  Icons.payments_outlined,
                  DortmunColors.amberDark,
                ),
                const SizedBox(height: 9),
              ],
              for (final e in linkedExp) ...[
                _historyTile(
                  context,
                  store,
                  'expenses',
                  e,
                  'مصروف ${strOf(e, 'category')}',
                  strOf(e, 'date'),
                  numOf(e, 'amount'),
                  Icons.receipt_long_outlined,
                  DortmunColors.violet,
                ),
                const SizedBox(height: 9),
              ],
            ],
            const SizedBox(height: 18),
            _editButton(context, store, 'checks', c),
          ],
        );
        if (embedded) return body;
        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل الشيك')),
          body: body,
        );
      },
    );
  }
}

/// تفاصيل أمين العهدة: فودافون/جيب وكل حركاته.
class CustodianDetailPage extends StatelessWidget {
  final AppStore store;
  final bool embedded;
  final String custodianId;
  const CustodianDetailPage({
    super.key,
    required this.store,
    required this.custodianId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final b = store.custodianBalances.byCustodian[custodianId]!;
        // خط زمني كامل: وارد/سلف/مصاريف/تسويات/ناش/مستخلصات/شيكات/تحويلات
        // مع وسم القناة (فودافون كاش / جيب) لكل حركة — عرض فقط،
        // الحسابات نفسها من calculateCustodianBalances بدون أي تغيير.
        String channelOf(Rec r) =>
            strOf(r, 'paidFrom') == 'vodafone' ? 'vodafone' : 'pocket';
        String feeNote(Rec r) => numOf(r, 'withdrawalFee') > 0
            ? ' · رسوم سحب ${store.money(numOf(r, 'withdrawalFee'))}'
            : '';
        final movements = <_Movement>[];
        for (final r in store.list('incomingPayments')) {
          if (strOf(r, 'receivedBy') != custodianId) continue;
          final cash = strOf(r, 'method') == 'نقدي';
          movements.add(
            _Movement(
              strOf(r, 'date'),
              'مقبوض من ${strOf(r, 'sourceName')}',
              cash ? 'وارد نقدي — جيب' : 'وارد — فودافون كاش',
              numOf(r, 'amount'),
              'incomingPayments',
              r,
              cash ? 'pocket' : 'vodafone',
            ),
          );
        }
        for (final r in store.list('advances')) {
          if (strOf(r, 'fundedBy') != custodianId) continue;
          movements.add(
            _Movement(
              strOf(r, 'date'),
              'سلفة ${store.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}${strOf(r, 'reason').isEmpty ? '' : ' — ${strOf(r, 'reason')}'}',
              '${channelOf(r) == 'vodafone' ? 'من فودافون كاش' : 'من الجيب'}${feeNote(r)}',
              -numOf(r, 'amount'),
              'advances',
              r,
              channelOf(r),
            ),
          );
        }
        for (final r in store.list('expenses')) {
          if (strOf(r, 'paidBy') != custodianId) continue;
          movements.add(
            _Movement(
              strOf(r, 'date'),
              'مصروف ${strOf(r, 'category')}${strOf(r, 'note').isEmpty ? '' : ' — ${strOf(r, 'note')}'}',
              '${channelOf(r) == 'vodafone' ? 'من فودافون كاش' : 'من الجيب'}${feeNote(r)}',
              -numOf(r, 'amount'),
              'expenses',
              r,
              channelOf(r),
            ),
          );
        }
        for (final r in store.list('settlements')) {
          if (strOf(r, 'paidBy') != custodianId) continue;
          movements.add(
            _Movement(
              strOf(r, 'date'),
              'قبض ${store.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
              'تسوية · ${channelOf(r) == 'vodafone' ? 'من فودافون كاش' : 'من الجيب'}${feeNote(r)}',
              -numOf(r, 'netPaid'),
              'settlements',
              r,
              channelOf(r),
            ),
          );
        }
        for (final r in store.list('extraCashes')) {
          if (strOf(r, 'paidBy') != custodianId || numOf(r, 'paidCash') == 0) {
            continue;
          }
          movements.add(
            _Movement(
              strOf(r, 'date'),
              'ناش ${store.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
              '${channelOf(r) == 'vodafone' ? 'من فودافون كاش' : 'من الجيب'}${feeNote(r)}',
              -numOf(r, 'paidCash'),
              'extraCashes',
              r,
              channelOf(r),
            ),
          );
        }
        for (final r in store.list('extractLines')) {
          if (strOf(r, 'collectedBy') != custodianId ||
              numOf(r, 'collected') == 0) {
            continue;
          }
          movements.add(
            _Movement(
              strOf(r, 'date').isEmpty
                  ? strOf(
                      store.byId('extracts', intOf(r, 'extractId')) ?? {},
                      'to',
                    )
                  : strOf(r, 'date'),
              'تحصيل مستخلص — ${store.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
              'وارد — فودافون كاش',
              numOf(r, 'collected'),
              'extractLines',
              r,
              'vodafone',
            ),
          );
        }
        for (final r in store.list('checks')) {
          if (strOf(r, 'custodian') != custodianId ||
              strOf(r, 'status') != 'اتصرف') {
            continue;
          }
          final incoming = strOf(r, 'direction') == 'وارد';
          movements.add(
            _Movement(
              strOf(r, 'dueDate'),
              'شيك ${strOf(r, 'number')} ${incoming ? 'وارد اتصرف' : 'صادر اتصرف'} — ${strOf(r, 'bank')}',
              '${incoming ? 'وارد' : 'صادر'} — فودافون كاش${feeNote(r)}',
              incoming ? numOf(r, 'amount') : -numOf(r, 'amount'),
              'checks',
              r,
              'vodafone',
            ),
          );
        }
        for (final r in store.list('custodianTransfers')) {
          final kind = strOf(r, 'kind');
          if (kind == 'transfer' && strOf(r, 'toCustodian') == custodianId) {
            movements.add(
              _Movement(
                strOf(r, 'date'),
                'تحويل وصله من ${custodianLabel(strOf(r, 'fromCustodian'), strOf(r, 'fromCustodianName'))}',
                'تحويل وارد · ${strOf(r, 'method')}',
                numOf(r, 'amount'),
                'custodianTransfers',
                r,
                'vodafone',
              ),
            );
          } else if (kind == 'transfer' &&
              strOf(r, 'fromCustodian') == custodianId) {
            movements.add(
              _Movement(
                strOf(r, 'date'),
                'حوّل لـ ${custodianLabel(strOf(r, 'toCustodian'), strOf(r, 'toCustodianName'))}',
                'تحويل صادر · ${strOf(r, 'method')}${feeNote(r)}',
                -numOf(r, 'amount'),
                'custodianTransfers',
                r,
                'vodafone',
              ),
            );
          } else if (kind != 'transfer' &&
              strOf(r, 'fromCustodian') == custodianId) {
            // سحب جيب: حركة داخلية فودافون ← جيب، الإجمالي ما بيتغيرش
            // (ما عدا رسوم السحب) — يظهر بمبلغه ووسم القناتين.
            movements.add(
              _Movement(
                strOf(r, 'date'),
                'سحب من فودافون كاش لجيبه',
                'فودافون ← جيب${feeNote(r)}',
                numOf(r, 'amount'),
                'custodianTransfers',
                r,
                'both',
                internal: true,
              ),
            );
          }
        }
        movements.sort((a, b2) => b2.date.compareTo(a.date));

        final body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            GradientHeader(
              title: b.name,
              subtitle: 'أمين عهدة — كل جنيه معاه متتبع',
              leading: NameAvatar(
                b.name,
                radius: 30,
                color: DortmunColors.amber,
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'الإجمالي معاه',
                    style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 11.5),
                  ),
                  Text(
                    store.money(b.balance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    DonutChart(
                      a: b.vodafoneBalance,
                      b: b.pocketBalance,
                      size: 118,
                      center: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            store.money(b.balance),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          const Text(
                            'الإجمالي',
                            style: TextStyle(fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DetailRow(
                            'على فودافون كاش',
                            store.money(b.vodafoneBalance),
                            icon: Icons.phone_android,
                            valueColor: DortmunColors.blue,
                          ),
                          DetailRow(
                            'في الجيب (كاش)',
                            store.money(b.pocketBalance),
                            icon: Icons.wallet_outlined,
                            valueColor: DortmunColors.green,
                          ),
                          DetailRow('اللي وصله', store.money(b.received)),
                          DetailRow('اللي صرفه', store.money(b.paid)),
                          DetailRow('منها سلف', store.money(b.advancesPaid)),
                          DetailRow(
                            'مصاريف سحب',
                            store.money(b.withdrawalFees),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SectionTitle(
              'الخط الزمني للحركات',
              icon: Icons.timeline_outlined,
            ),
            _CustodianTimeline(store: store, movements: movements),
          ],
        );
        if (embedded) return body;
        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل أمين العهدة')),
          body: body,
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
  final bool embedded;
  const RecordDetailPage({
    super.key,
    required this.store,
    required this.collection,
    required this.recordId,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final r = store.byId(collection, recordId);
        final def = sheetDefs()
            .where((d) => d.collection == collection)
            .firstOrNull;
        if (r == null || def == null) {
          const empty = Padding(
            padding: EdgeInsets.all(16),
            child: EmptyState('السجل غير موجود'),
          );
          return embedded
              ? empty
              : Scaffold(
                  appBar: AppBar(title: const Text('تفاصيل')),
                  body: empty,
                );
        }
        final spec = specForCollection(collection);
        final title = spec?.tileTitle(store, r) ?? def.label;
        final amount = spec?.tileAmount(r);
        final body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          children: [
            GradientHeader(
              title: title,
              subtitle: def.label,
              leading: Icon(
                spec?.icon ?? Icons.description_outlined,
                color: Colors.white,
                size: 36,
              ),
              trailing: amount == null
                  ? null
                  : Text(
                      store.money(amount),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (final col in def.columns)
                      DetailRow(
                        col.label,
                        cellDisplay(store, col, r).isEmpty
                            ? '—'
                            : cellDisplay(store, col, r),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            _editButton(context, store, collection, r),
            const SizedBox(height: 10),
            Text(
              store.refuseDeletion(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12.5,
              ),
            ),
          ],
        );
        if (embedded) return body;
        return Scaffold(
          appBar: AppBar(title: Text('تفاصيل — ${def.label}')),
          body: body,
        );
      },
    );
  }
}

/// حركة واحدة في الخط الزمني للأمين (عرض فقط).
class _Movement {
  final String date;
  final String title;
  final String tag;
  final double amount; // موجب وارد، سالب صادر، وداخلي = سحب جيب
  final String collection;
  final Rec record;
  final String channel; // vodafone | pocket | both
  final bool internal;
  const _Movement(
    this.date,
    this.title,
    this.tag,
    this.amount,
    this.collection,
    this.record,
    this.channel, {
    this.internal = false,
  });
}

/// خط زمني مجمّع بالأيام مع فلاتر وارد/صادر/فودافون/جيب.
/// دوس على أي حركة يفتح تفاصيل سجلها.
class _CustodianTimeline extends StatefulWidget {
  final AppStore store;
  final List<_Movement> movements;
  const _CustodianTimeline({required this.store, required this.movements});

  @override
  State<_CustodianTimeline> createState() => _CustodianTimelineState();
}

class _CustodianTimelineState extends State<_CustodianTimeline> {
  String _filter = 'all'; // all | in | out | vodafone | pocket

  bool _match(_Movement m) => switch (_filter) {
    'in' => !m.internal && m.amount > 0,
    'out' => !m.internal && m.amount < 0,
    'vodafone' => m.channel == 'vodafone' || m.channel == 'both',
    'pocket' => m.channel == 'pocket' || m.channel == 'both',
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final shown = widget.movements.where(_match).take(120).toList();
    final inTotal = shown
        .where((m) => !m.internal && m.amount > 0)
        .fold<double>(0, (s, m) => s + m.amount);
    final outTotal = shown
        .where((m) => !m.internal && m.amount < 0)
        .fold<double>(0, (s, m) => s - m.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (key, label) in const [
                ('all', 'الكل'),
                ('in', 'وارد'),
                ('out', 'صادر'),
                ('vodafone', 'فودافون كاش'),
                ('pocket', 'الجيب'),
              ]) ...[
                ChoiceChip(
                  label: Text(label),
                  selected: _filter == key,
                  onSelected: (_) => setState(() => _filter = key),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${store.number(shown.length)} حركة · وارد ${store.money(inTotal)} · صادر ${store.money(outTotal)}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          const EmptyState('لا توجد حركات في الفلتر ده')
        else
          for (var i = 0; i < shown.length; i++) ...[
            if (i == 0 || shown[i].date != shown[i - 1].date)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: StatusPill(
                  shown[i].date.isEmpty ? 'بدون تاريخ' : shown[i].date,
                  DortmunColors.blue,
                  icon: Icons.calendar_month_outlined,
                ),
              ),
            _row(context, shown[i], i == shown.length - 1),
          ],
      ],
    );
  }

  Widget _row(BuildContext context, _Movement m, bool last) {
    final store = widget.store;
    final color = m.internal
        ? DortmunColors.violet
        : (m.amount > 0 ? DortmunColors.green : DortmunColors.rose);
    final icon = m.internal
        ? Icons.swap_horiz
        : (m.amount > 0 ? Icons.arrow_downward : Icons.arrow_upward);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    color: Theme.of(context).dividerColor
                        .withValues(alpha: 0.7),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  dense: store.density == 'compact',
                  title: Text(
                    m.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      StatusPill(
                        m.channel == 'vodafone'
                            ? 'فودافون كاش'
                            : m.channel == 'pocket'
                            ? 'جيب'
                            : 'فودافون ← جيب',
                        m.channel == 'pocket'
                            ? DortmunColors.green
                            : DortmunColors.blue,
                        icon: m.channel == 'pocket'
                            ? Icons.wallet_outlined
                            : Icons.phone_android,
                      ),
                      Text(m.tag, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                  trailing: Text(
                    m.internal
                        ? store.money(m.amount)
                        : '${m.amount > 0 ? '+' : '−'}${store.money(m.amount.abs())}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: color,
                      fontSize: 15,
                    ),
                  ),
                  onTap: () =>
                      openRecordDetail(context, store, m.collection, m.record),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
