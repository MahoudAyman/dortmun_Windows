import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/excel_export.dart';
import '../core/theme.dart';
import 'details.dart';
import '../widgets/common.dart';

double _sum(List<Rec> rows, String key) =>
    rows.fold(0, (s, r) => s + numOf(r, key));

class ReportsPage extends StatelessWidget {
  final AppStore store;
  const ReportsPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final incoming = _sum(store.list('incomingPayments'), 'amount');
        final advances = _sum(store.list('advances'), 'amount');
        final expenses = _sum(store.list('expenses'), 'amount');
        final settlements = _sum(store.list('settlements'), 'netPaid');
        final checksIn = store
            .list('checks')
            .where((c) => strOf(c, 'direction') == 'وارد')
            .fold<double>(0, (s, c) => s + numOf(c, 'amount'));
        final withdrawn = store
            .list('checks')
            .fold<double>(0, (s, c) => s + numOf(c, 'withdrawnAmount'));
        final wages = store
            .list('attendances')
            .fold<double>(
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
        final companyDue = store
            .list('attendances')
            .fold<double>(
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
        return Scaffold(
          appBar: AppBar(title: const Text('التقارير')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              GridView.count(
                crossAxisCount: MediaQuery.sizeOf(context).width >= 1000
                    ? 4
                    : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.3,
                children: [
                  StatCard(
                    label: 'شيكات ومقبوضات',
                    value: store.money(checksIn + incoming),
                    icon: Icons.south_west,
                    color: DortmunColors.green,
                  ),
                  StatCard(
                    label: 'مسحوب من البنك',
                    value: store.money(withdrawn),
                    icon: Icons.account_balance_outlined,
                    color: DortmunColors.blue,
                  ),
                  StatCard(
                    label: 'متبقي في البنك',
                    value: store.money(checksIn - withdrawn),
                    icon: Icons.savings_outlined,
                    color: DortmunColors.violet,
                  ),
                  StatCard(
                    label: 'سلف العمال',
                    value: store.money(advances),
                    icon: Icons.payments_outlined,
                    color: DortmunColors.amberDark,
                  ),
                  StatCard(
                    label: 'أجور اليوميات',
                    value: store.money(wages),
                    icon: Icons.engineering_outlined,
                    color: DortmunColors.slate,
                  ),
                  StatCard(
                    label: 'مستحق الشركة',
                    value: store.money(companyDue),
                    icon: Icons.apartment_outlined,
                    color: DortmunColors.blue,
                  ),
                  StatCard(
                    label: 'مصاريف خارجية',
                    value: store.money(expenses),
                    icon: Icons.receipt_long_outlined,
                    color: DortmunColors.rose,
                  ),
                  StatCard(
                    label: 'تسويات مدفوعة',
                    value: store.money(settlements),
                    icon: Icons.event_available_outlined,
                    color: DortmunColors.green,
                  ),
                ],
              ),
              const SectionTitle(
                'رسم بياني مالي',
                icon: Icons.bar_chart_outlined,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: MiniBarChart(
                    values: [
                      checksIn + incoming,
                      wages,
                      companyDue,
                      expenses,
                      advances,
                      settlements,
                    ],
                    labels: const [
                      'وارد',
                      'أجور',
                      'مستحق',
                      'مصاريف',
                      'سلف',
                      'تسويات',
                    ],
                    format: (v) => store.money(v),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async => shareXlsx(
                        buildFullWorkbook(store),
                        fullWorkbookFilename(),
                      ),
                      icon: const Icon(Icons.table_chart_outlined),
                      label: const Text('تصدير كل البيانات Excel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PrintableReportPage(store: store),
                        ),
                      ),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('تقرير للطباعة / المشاركة'),
                    ),
                  ),
                ],
              ),
              const SectionTitle(
                'موقف المشاريع',
                icon: Icons.apartment_outlined,
              ),
              if (store.list('projects').isEmpty)
                const EmptyState('لا توجد مشاريع بعد')
              else
                for (final p in store.list('projects')) ...[
                  Builder(
                    builder: (context) {
                      final pid = intOf(p, 'id');
                      final att = store
                          .list('attendances')
                          .where((a) => intOf(a, 'projectId') == pid);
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
                      final adv = store
                          .list('advances')
                          .where((a) => a['projectId'] == pid)
                          .fold<double>(0, (s, a) => s + numOf(a, 'amount'));
                      final exp = store
                          .list('expenses')
                          .where((a) => a['projectId'] == pid)
                          .fold<double>(0, (s, a) => s + numOf(a, 'amount'));
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.apartment_outlined),
                          title: Text(
                            strOf(p, 'name'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            'مستحق شركة ${store.money(due)} · سلف ${store.money(adv)} · مصاريف ${store.money(exp)}',
                          ),
                          trailing: MoneyText(store, due - adv - exp),
                          onTap: () =>
                              openRecordDetail(context, store, 'projects', p),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () async {
                  final text =
                      'تقرير دورتمون ${todayIso()}\n'
                      'شيكات ومقبوضات: ${store.money(checksIn + incoming)}\n'
                      'سلف: ${store.money(advances)} · مصاريف: ${store.money(expenses)}\n'
                      'أجور يوميات: ${store.money(wages)} · مستحق شركة: ${store.money(companyDue)}';
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) {
                    showSnack(context, 'اتنسخ تقرير واتساب ✓');
                  }
                },
                icon: const Icon(Icons.copy_outlined),
                label: const Text('نسخ تقرير واتساب'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class LedgerPage extends StatelessWidget {
  final AppStore store;
  const LedgerPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final balances = store.custodianBalances;
        final received =
            _sum(store.list('incomingPayments'), 'amount') +
            store
                .list('checks')
                .where(
                  (c) =>
                      strOf(c, 'direction') == 'وارد' &&
                      strOf(c, 'status') == 'اتصرف',
                )
                .fold<double>(0, (s, c) => s + numOf(c, 'amount')) +
            _sum(store.list('extractLines'), 'collected');
        final spent =
            _sum(store.list('advances'), 'amount') +
            _sum(store.list('settlements'), 'netPaid') +
            _sum(store.list('expenses'), 'amount') +
            _sum(store.list('extraCashes'), 'paidCash');
        final pendingIn = store
            .list('checks')
            .where(
              (c) =>
                  strOf(c, 'direction') == 'وارد' &&
                  strOf(c, 'status') == 'معلق',
            )
            .fold<double>(0, (s, c) => s + numOf(c, 'amount'));
        final pendingOut = store
            .list('checks')
            .where(
              (c) =>
                  strOf(c, 'direction') != 'وارد' &&
                  strOf(c, 'status') == 'معلق',
            )
            .fold<double>(0, (s, c) => s + numOf(c, 'amount'));
        final movements = <(String, String, double)>[
          for (final p in store.list('incomingPayments'))
            (
              strOf(p, 'date'),
              'مقبوض من ${strOf(p, 'sourceName')}',
              numOf(p, 'amount'),
            ),
          for (final a in store.list('advances'))
            (
              strOf(a, 'date'),
              'سلفة ${store.workerName(a['workerId'] is num ? (a['workerId'] as num).toInt() : null)}',
              -numOf(a, 'amount'),
            ),
          for (final e in store.list('expenses'))
            (
              strOf(e, 'date'),
              'مصروف ${strOf(e, 'category')}',
              -numOf(e, 'amount'),
            ),
          for (final s in store.list('settlements'))
            (
              strOf(s, 'date'),
              'قبض ${store.workerName(s['workerId'] is num ? (s['workerId'] as num).toInt() : null)}',
              -numOf(s, 'netPaid'),
            ),
          for (final t in store.list('custodianTransfers'))
            (
              strOf(t, 'date'),
              strOf(t, 'kind') == 'transfer' ? 'تحويل بين أمناء' : 'سحب جيب',
              0,
            ),
        ]..sort((a, b) => b.$1.compareTo(a.$1));
        return Scaffold(
          appBar: AppBar(title: const Text('حسابي الشامل والخزنة')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              GridView.count(
                crossAxisCount: MediaQuery.sizeOf(context).width >= 1000
                    ? 4
                    : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.3,
                children: [
                  StatCard(
                    label: '١. إجمالي اللي وصلني فعلياً',
                    value: store.money(received),
                    icon: Icons.south_west,
                    color: DortmunColors.green,
                  ),
                  StatCard(
                    label: '٢. إجمالي اللي اتصرف',
                    value: store.money(spent),
                    icon: Icons.north_east,
                    color: DortmunColors.rose,
                  ),
                  StatCard(
                    label: '٣. ليّا بره (شيكات معلقة واردة)',
                    value: store.money(pendingIn),
                    icon: Icons.hourglass_bottom_outlined,
                    color: DortmunColors.blue,
                  ),
                  StatCard(
                    label: '٤. عليّا التزامات (شيكات صادرة معلقة)',
                    value: store.money(pendingOut),
                    icon: Icons.warning_amber_outlined,
                    color: DortmunColors.amberDark,
                  ),
                  StatCard(
                    label: '٥. صافي السيولة مع الأمناء',
                    value: store.money(balances.totalBalance),
                    icon: Icons.account_balance_wallet_outlined,
                    color: DortmunColors.violet,
                  ),
                  StatCard(
                    label: 'فودافون / جيب',
                    value:
                        '${store.money(balances.totalVodafone)} / ${store.money(balances.totalPocket)}',
                    icon: Icons.phone_android,
                    color: DortmunColors.slate,
                  ),
                ],
              ),
              const SectionTitle(
                'كشف حركة الخزنة',
                icon: Icons.swap_vert_outlined,
              ),
              if (movements.isEmpty)
                const EmptyState('لا توجد حركات بعد')
              else
                for (final m in movements.take(60)) ...[
                  Card(
                    child: ListTile(
                      leading: Icon(
                        m.$3 > 0
                            ? Icons.arrow_downward
                            : (m.$3 < 0
                                  ? Icons.arrow_upward
                                  : Icons.swap_horiz),
                        color: m.$3 > 0
                            ? DortmunColors.green
                            : DortmunColors.rose,
                      ),
                      title: Text(m.$2),
                      subtitle: Text(m.$1),
                      trailing: m.$3 == 0 ? null : MoneyText(store, m.$3),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        );
      },
    );
  }
}

class DailyInspectorPage extends StatefulWidget {
  final AppStore store;
  const DailyInspectorPage({super.key, required this.store});

  @override
  State<DailyInspectorPage> createState() => _DailyInspectorPageState();
}

class _DailyInspectorPageState extends State<DailyInspectorPage> {
  String _date = todayIso();

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final att = store
            .list('attendances')
            .where((a) => strOf(a, 'date') == _date)
            .toList();
        final adv = store
            .list('advances')
            .where((a) => strOf(a, 'date') == _date)
            .toList();
        final exp = store
            .list('expenses')
            .where((a) => strOf(a, 'date') == _date)
            .toList();
        final workerWages = att.fold<double>(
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
        final companyDue = att.fold<double>(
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
        final advTotal = _sum(adv, 'amount');
        final expTotal = _sum(exp, 'amount');
        return Scaffold(
          appBar: AppBar(
            title: Text('كشف يوم $_date'),
            actions: [
              IconButton(
                tooltip: 'تصدير تقرير اليوم Excel',
                icon: const Icon(Icons.table_chart_outlined),
                onPressed: () async => shareXlsx(
                  buildDayReport(store, _date),
                  'كشف_اليوم_$_date.xlsx',
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              DateField(
                label: 'اختر تاريخ اليوم',
                value: _date,
                onChanged: (d) => setState(() => _date = d),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: MediaQuery.sizeOf(context).width >= 1000
                    ? 4
                    : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.3,
                children: [
                  StatCard(
                    label: 'كام واحد اشتغل اليوم',
                    value: store.number(att.length),
                    icon: Icons.groups_outlined,
                    color: DortmunColors.green,
                  ),
                  StatCard(
                    label: 'اتصرف في اليوم (سلف + مصاريف)',
                    value: store.money(advTotal + expTotal),
                    icon: Icons.payments_outlined,
                    color: DortmunColors.rose,
                  ),
                  StatCard(
                    label: 'مستحق الشركة اليوم',
                    value: store.money(companyDue),
                    icon: Icons.apartment_outlined,
                    color: DortmunColors.blue,
                  ),
                  StatCard(
                    label: 'مكسب اليوم',
                    value: store.money(companyDue - workerWages - expTotal),
                    icon: Icons.trending_up_outlined,
                    color: DortmunColors.amberDark,
                  ),
                ],
              ),
              const SectionTitle(
                'من اشتغل اليوم',
                icon: Icons.how_to_reg_outlined,
              ),
              if (att.isEmpty)
                const EmptyState('لا يوجد حضور مسجل في اليوم ده')
              else
                for (final a in att) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(
                          store
                              .workerName(intOf(a, 'workerId'))
                              .characters
                              .first,
                        ),
                      ),
                      title: Text(
                        store.workerName(intOf(a, 'workerId')),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${numOf(a, 'dayWorked') != 0 ? 'يومية' : ''}${numOf(a, 'dayWorked') != 0 && numOf(a, 'nightWorked') != 0 ? ' + ' : ''}${numOf(a, 'nightWorked') != 0 ? 'سهرة' : ''} · ${store.projectName(intOf(a, 'projectId'))}',
                      ),
                      trailing: MoneyText(
                        store,
                        (numOf(a, 'dayWorked') != 0
                                ? numOf(a, 'workerDayRateSnapshot')
                                : 0) +
                            (numOf(a, 'nightWorked') != 0
                                ? numOf(a, 'workerNightRateSnapshot')
                                : 0),
                      ),
                      onTap: () {
                        final w = store.byId('workers', intOf(a, 'workerId'));
                        if (w != null) {
                          openRecordDetail(context, store, 'workers', w);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              const SectionTitle(
                'سلف ومصاريف اليوم',
                icon: Icons.receipt_long_outlined,
              ),
              if (adv.isEmpty && exp.isEmpty)
                const EmptyState('لا سلف ولا مصاريف في اليوم ده')
              else ...[
                for (final a in adv)
                  ListTile(
                    title: Text(
                      'سلفة ${store.workerName(a['workerId'] is num ? (a['workerId'] as num).toInt() : null)}',
                    ),
                    trailing: MoneyText(store, numOf(a, 'amount')),
                  ),
                for (final e in exp)
                  ListTile(
                    title: Text('مصروف ${strOf(e, 'category')}'),
                    trailing: MoneyText(store, numOf(e, 'amount')),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class SyncCenterPage extends StatelessWidget {
  final AppStore store;
  const SyncCenterPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('مركز المزامنة')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'حالة الاتصال الحالية',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          SyncChip(store),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'إصدار المزامنة السحابية: ${store.number(store.cloudVersion)}',
                      ),
                      Text(
                        'آخر جلب من الخادم: ${store.lastSyncAt.isEmpty ? '—' : store.lastSyncAt}',
                      ),
                      Text(
                        'آخر رفع ناجح للخادم: ${store.lastPushAt.isEmpty ? '—' : store.lastPushAt}',
                      ),
                      Text(
                        'آخر عملية: ${store.lastOperation.isEmpty ? '—' : store.lastOperation}',
                      ),
                      Text(
                        store.pendingChanges > 0
                            ? 'تغييرات لسه ما وصلتش الخادم: ${store.number(store.pendingChanges)}'
                            : 'كل البيانات وصلت الخادم ✓ مفيش حاجة معلقة',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: store.pendingChanges > 0
                              ? DortmunColors.amberDark
                              : DortmunColors.green,
                        ),
                      ),
                      if (store.lastSyncError != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: DortmunColors.rose.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: DortmunColors.rose.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: DortmunColors.rose,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  store.lastSyncError!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: DortmunColors.rose,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () async {
                                final ok = await store.retryPushNow();
                                if (context.mounted) {
                                  showSnack(
                                    context,
                                    ok
                                        ? 'اترفعت البيانات للخادم ✓'
                                        : 'تعذر الرفع — هيتحاول تاني تلقائياً',
                                  );
                                }
                              },
                              icon: const Icon(Icons.cloud_upload_outlined),
                              label: const Text('ارفع دلوقتي'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () async {
                                final ok = await store.pullFromCloud();
                                if (context.mounted) {
                                  showSnack(
                                    context,
                                    ok
                                        ? 'اتجلب أحدث ما في قاعدة البيانات ✓'
                                        : 'تعذر الجلب حالياً',
                                  );
                                }
                              },
                              icon: const Icon(Icons.cloud_download_outlined),
                              label: const Text('فحص ما أتى'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SectionTitle(
                'قائمة انتظار الأوفلاين',
                icon: Icons.pending_actions_outlined,
              ),
              if (store.offlineQueue.isEmpty)
                const EmptyState(
                  'لا توجد عمليات بالانتظار — كل شيء وصل الخادم ✓',
                )
              else
                for (final q in store.offlineQueue)
                  ListTile(
                    leading: const Icon(Icons.schedule_outlined),
                    title: Text(strOf(q, 'description')),
                    subtitle: Text(
                      '${strOf(q, 'timestamp')} · لسه ما وصلتش الخادم',
                    ),
                  ),
              const SectionTitle(
                'سجل رسائل المزامنة',
                icon: Icons.history_outlined,
              ),
              if (store.syncLog.isEmpty)
                const EmptyState('لا توجد رسائل مزامنة في الجلسة دي')
              else
                for (final l in store.syncLog)
                  ListTile(
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: DortmunColors.green,
                    ),
                    title: Text(strOf(l, 'title')),
                    subtitle: Text(strOf(l, 'at')),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class NotificationsPage extends StatelessWidget {
  final AppStore store;
  const NotificationsPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final today = todayIso();
        final due = getDueChecksAlerts(store.list('checks'), today, 7);
        final cycle = getPaydayCycleInfo(
          today,
          intOf(store.settings, 'paydayDayOfMonth') == 0
              ? 15
              : intOf(store.settings, 'paydayDayOfMonth'),
        );
        final todayAtt = store
            .list('attendances')
            .where((a) => strOf(a, 'date') == today)
            .length;
        final alerts = <(IconData, Color, String, String)>[
          for (final a in due)
            (
              Icons.account_balance_outlined,
              DortmunColors.rose,
              'شيك ${strOf(a.check, 'number')} يستحق ${strOf(a.check, 'dueDate')}',
              a.daysRemaining < 0
                  ? 'متأخر ${store.number(-a.daysRemaining)} يوم — ${store.money(numOf(a.check, 'amount'))}'
                  : 'بعد ${store.number(a.daysRemaining)} يوم — ${store.money(numOf(a.check, 'amount'))}',
            ),
          if (cycle.isPaydayNear)
            (
              Icons.event_available_outlined,
              DortmunColors.violet,
              'قرب قبض يوم ١٥',
              'الدورة ${cycle.from} إلى ${cycle.to}',
            ),
          if (todayAtt == 0 && store.list('workers').isNotEmpty)
            (
              Icons.how_to_reg_outlined,
              DortmunColors.amberDark,
              'لسه ما سجلتش حضور النهاردة',
              'سجّل العدد اليومي والحضور من الإضافة الجماعية',
            ),
          if (store.offlineQueue.isNotEmpty)
            (
              Icons.cloud_off_outlined,
              DortmunColors.blue,
              '${store.number(store.offlineQueue.length)} عملية بانتظار المزامنة',
              'هتترفع تلقائياً لما النت يرجع',
            ),
        ];
        return Scaffold(
          appBar: AppBar(title: const Text('مركز الإشعارات')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (alerts.isEmpty)
                const EmptyState(
                  'لا توجد تنبيهات حالياً — كل شيء تمام ✓',
                  icon: Icons.notifications_off_outlined,
                )
              else
                for (final a in alerts) ...[
                  Card(
                    child: ListTile(
                      leading: Icon(a.$1, color: a.$2),
                      title: Text(
                        a.$3,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(a.$4),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              const SectionTitle(
                'إعدادات الإشعارات',
                icon: Icons.tune_outlined,
              ),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('إشعارات الأحداث على الجهاز'),
                      subtitle: const Text('سلفة جديدة وحركات مهمة'),
                      value: store.notifEnabled,
                      onChanged: (v) async {
                        store.notifEnabled = v;
                        if (v) await store.notifications.requestPermission();
                        await store.savePrefs();
                      },
                    ),
                    SwitchListTile(
                      title: const Text('تذكير يومي'),
                      subtitle: Text(
                        'كل يوم الساعة ${store.number(store.notifReminderHour)} صباحاً',
                      ),
                      value: store.notifDailyReminder,
                      onChanged: (v) async {
                        store.notifDailyReminder = v;
                        await store.savePrefs();
                        await store.notifications.scheduleDailyReminder(
                          enabled: v,
                          hour: store.notifReminderHour,
                        );
                      },
                    ),
                    ListTile(
                      title: const Text('ساعة التذكير'),
                      trailing: DropdownButton<int>(
                        value: store.notifReminderHour,
                        items: [6, 7, 8, 9, 10]
                            .map(
                              (h) => DropdownMenuItem(
                                value: h,
                                child: Text('${store.number(h)} صباحاً'),
                              ),
                            )
                            .toList(),
                        onChanged: (h) async {
                          if (h == null) return;
                          store.notifReminderHour = h;
                          await store.savePrefs();
                          await store.notifications.scheduleDailyReminder(
                            enabled: store.notifDailyReminder,
                            hour: h,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class SettingsPage extends StatefulWidget {
  final AppStore store;
  const SettingsPage({super.key, required this.store});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final _company = TextEditingController(
    text: strOf(widget.store.settings, 'companyName'),
  );
  late final _cap = TextEditingController(
    text: '${intOf(widget.store.settings, 'monthlyDayCap')}',
  );
  late final _device = TextEditingController(text: widget.store.deviceName);

  @override
  void dispose() {
    _company.dispose();
    _cap.dispose();
    _device.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('الإعدادات')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'الاتصال والمزامنة',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SyncChip(store),
                      const SizedBox(height: 8),
                      Text('الجهاز الحالي: ${store.deviceName}'),
                      Text('الحساب: ${store.supabase.userEmail ?? 'غير مسجل'}'),
                      Text(
                        'إصدار المزامنة: ${store.number(store.cloudVersion)} · آخر مزامنة ${store.lastSyncAt}',
                      ),
                    ],
                  ),
                ),
              ),
              const SectionTitle('المظهر', icon: Icons.palette_outlined),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'system', label: Text('حسب الجهاز')),
                  ButtonSegment(value: 'light', label: Text('فاتح')),
                  ButtonSegment(value: 'dark', label: Text('داكن')),
                ],
                selected: {store.themeMode},
                onSelectionChanged: (s) async {
                  store.themeMode = s.first;
                  await store.savePrefs();
                },
              ),
              const SectionTitle(
                'سطح المكتب',
                icon: Icons.desktop_windows_outlined,
              ),
              const Text(
                'كثافة العرض',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'comfortable',
                    label: Text('مريحة'),
                    icon: Icon(Icons.view_agenda_outlined),
                  ),
                  ButtonSegment(
                    value: 'compact',
                    label: Text('مضغوطة'),
                    icon: Icon(Icons.view_list_outlined),
                  ),
                ],
                selected: {
                  store.density == 'compact' ? 'compact' : 'comfortable',
                },
                onSelectionChanged: (v) async {
                  store.density = v.first;
                  await store.savePrefs();
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue:
                    _startupOptions.any((o) => o.$1 == store.startupPage)
                    ? store.startupPage
                    : 'dashboard',
                decoration: const InputDecoration(
                  labelText: 'صفحة البداية عند فتح التطبيق',
                ),
                items: [
                  for (final o in _startupOptions)
                    DropdownMenuItem(value: o.$1, child: Text(o.$2)),
                ],
                onChanged: (v) async {
                  if (v == null) return;
                  store.startupPage = v;
                  await store.savePrefs();
                  if (context.mounted) {
                    showSnack(context, 'صفحة البداية اتحفظت ✓');
                  }
                },
              ),
              const SectionTitle(
                'إعدادات الشركة',
                icon: Icons.business_outlined,
              ),
              TextField(
                controller: _company,
                decoration: const InputDecoration(labelText: 'اسم الشركة'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _cap,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الحد الأقصى الشهري للعامل (يومية)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _device,
                decoration: const InputDecoration(labelText: 'اسم الجهاز'),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  store.deviceName = _device.text.trim().isEmpty
                      ? store.deviceName
                      : _device.text.trim();
                  await store.savePrefs();
                  await store.updateSettings({
                    'companyName': _company.text.trim(),
                    'monthlyDayCap':
                        int.tryParse(toEnglishDigits(_cap.text)) ?? 30,
                  }, 'تحديث إعدادات الشركة');
                  if (context.mounted) {
                    showSnack(context, 'اتحفظت الإعدادات واتزامنت ✓');
                  }
                },
                icon: const Icon(Icons.save_outlined),
                label: const Text('حفظ الإعدادات'),
              ),
              const SectionTitle(
                'سجل المراجعة',
                icon: Icons.fact_check_outlined,
              ),
              if (store.list('auditLogs').isEmpty)
                const EmptyState('لا توجد عمليات مسجلة بعد')
              else
                for (final log in store.list('auditLogs').take(30))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.history_outlined),
                    title: Text(strOf(log, 'details')),
                    subtitle: Text(
                      '${strOf(log, 'timestamp')} · ${strOf(log, 'deviceName')}',
                    ),
                  ),
              const SectionTitle('عن التطبيق', icon: Icons.info_outline),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strOf(store.settings, 'companyName').isEmpty
                                  ? 'دورتمون للمقاولات'
                                  : strOf(store.settings, 'companyName'),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'نظام إدارة العمالة والفلوس — كل جنيه متتبع بالأمين وفودافون كاش والجيب',
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'الإصدار ${store.number(2)}.${store.number(2)}.${store.number(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () async {
                  await store.signOut();
                },
                icon: const Icon(Icons.logout_outlined),
                label: const Text('تسجيل الخروج'),
              ),
              const SizedBox(height: 12),
              const Text(
                'الحذف ممنوع من التطبيق نهائياً — الحذف من Supabase بس. إشعارات FCM الفورية تحتاج مشروع Firebase من المالك (التفاصيل في README).',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );
  }
}

const _startupOptions = <(String, String)>[
  ('dashboard', 'اللوحة الرئيسية'),
  ('daily-ops', 'تشغيل اليوم'),
  ('custodians', 'الأمناء'),
  ('excel', 'إكسيل مباشر'),
  ('zaki', 'زكي'),
  ('workers', 'العمال'),
  ('advances', 'السلف'),
  ('checks', 'الشيكات'),
  ('expenses', 'المصاريف'),
  ('incoming', 'المقبوضات'),
  ('reports', 'التقارير'),
  ('alerts', 'التنبيهات والمتابعة'),
  ('settings', 'الإعدادات'),
];

/// تقرير نظيف جاهز للطباعة/المشاركة: خلفية بيضاء دايماً، ترويسة شركة
/// باللوجو، جداول إجماليات وأرصدة أمناء ومشاريع. التصدير Excel أو نسخ
/// نص — الطباعة نفسها من نظام التشغيل على الملف المُصدَّر.
class PrintableReportPage extends StatelessWidget {
  final AppStore store;
  const PrintableReportPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final balances = store.custodianBalances;
        final incoming = _sum(store.list('incomingPayments'), 'amount');
        final advances = _sum(store.list('advances'), 'amount');
        final expenses = _sum(store.list('expenses'), 'amount');
        final settlements = _sum(store.list('settlements'), 'netPaid');
        final wages = store
            .list('attendances')
            .fold<double>(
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
        final companyDue = store
            .list('attendances')
            .fold<double>(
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
        final company = strOf(store.settings, 'companyName').isEmpty
            ? 'دورتمون للمقاولات'
            : strOf(store.settings, 'companyName');

        Widget table(
          String title,
          List<String> headers,
          List<List<String>> rows,
        ) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 22),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0B1226),
                ),
              ),
              const SizedBox(height: 8),
              Table(
                border: TableBorder.all(color: const Color(0xFFCBD5E1)),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    decoration: const BoxDecoration(color: Color(0xFF0B1226)),
                    children: [
                      for (final h in headers)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            h,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (var i = 0; i < rows.length; i++)
                    TableRow(
                      decoration: BoxDecoration(
                        color: i.isOdd ? const Color(0xFFF1F5F9) : Colors.white,
                      ),
                      children: [
                        for (final cell in rows[i])
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              cell,
                              style: const TextStyle(
                                color: Color(0xFF0B1226),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('تقرير للطباعة'),
            actions: [
              IconButton(
                tooltip: 'تصدير Excel',
                icon: const Icon(Icons.table_chart_outlined),
                onPressed: () async =>
                    shareXlsx(buildFullWorkbook(store), fullWorkbookFilename()),
              ),
              IconButton(
                tooltip: 'نسخ نص التقرير',
                icon: const Icon(Icons.copy_outlined),
                onPressed: () async {
                  final text =
                      '$company — تقرير ${todayIso()}\n'
                      'إجمالي مع الأمناء: ${store.money(balances.totalBalance)} '
                      '(فودافون ${store.money(balances.totalVodafone)} · جيب ${store.money(balances.totalPocket)})\n'
                      'مقبوضات: ${store.money(incoming)} · سلف: ${store.money(advances)} · '
                      'مصاريف: ${store.money(expenses)} · تسويات: ${store.money(settlements)}\n'
                      'أجور: ${store.money(wages)} · مستحق شركة: ${store.money(companyDue)}';
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) showSnack(context, 'اتنسخ نص التقرير ✓');
                },
              ),
            ],
          ),
          body: Container(
            color: Colors.white,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 60),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                'assets/icon/app_icon.png',
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    company,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF0B1226),
                                    ),
                                  ),
                                  const Text(
                                    'تقرير مالي شامل — العمالة والأمناء والمشاريع',
                                    style: TextStyle(color: Color(0xFF475569)),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'التاريخ: ${todayIso()}',
                                  style: const TextStyle(
                                    color: Color(0xFF0B1226),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'إصدار المزامنة: ${store.number(store.cloudVersion)}',
                                  style: const TextStyle(
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        const Divider(color: Color(0xFFF59E0B), thickness: 3),
                        table(
                          'الإجماليات',
                          ['البند', 'القيمة'],
                          [
                            ['مقبوضات واردة', store.money(incoming)],
                            ['سلف العمال', store.money(advances)],
                            ['مصاريف خارجية', store.money(expenses)],
                            ['تسويات مدفوعة', store.money(settlements)],
                            ['أجور اليوميات', store.money(wages)],
                            ['مستحق الشركة', store.money(companyDue)],
                            [
                              'إجمالي اللي مع الأمناء',
                              store.money(balances.totalBalance),
                            ],
                            [
                              'منها على فودافون كاش',
                              store.money(balances.totalVodafone),
                            ],
                            [
                              'منها في الجيب',
                              store.money(balances.totalPocket),
                            ],
                          ],
                        ),
                        table(
                          'أرصدة أمناء العهدة',
                          [
                            'الأمين',
                            'الواصل',
                            'المنصرف',
                            'فودافون كاش',
                            'الجيب',
                            'الإجمالي',
                          ],
                          [
                            for (final b in balances.all)
                              [
                                b.name,
                                store.money(b.received),
                                store.money(b.paid),
                                store.money(b.vodafoneBalance),
                                store.money(b.pocketBalance),
                                store.money(b.balance),
                              ],
                            [
                              'الإجمالي',
                              '',
                              '',
                              store.money(balances.totalVodafone),
                              store.money(balances.totalPocket),
                              store.money(balances.totalBalance),
                            ],
                          ],
                        ),
                        if (store.list('projects').isNotEmpty)
                          table(
                            'موقف المشاريع',
                            [
                              'المشروع',
                              'مستحق الشركة',
                              'سلف',
                              'مصاريف',
                              'الصافي',
                            ],
                            [
                              for (final p in store.list('projects'))
                                () {
                                  final pid = intOf(p, 'id');
                                  final att = store
                                      .list('attendances')
                                      .where(
                                        (a) => intOf(a, 'projectId') == pid,
                                      );
                                  final due = att.fold<double>(
                                    0,
                                    (s, a) =>
                                        s +
                                        (numOf(a, 'dayWorked') != 0
                                            ? numOf(a, 'companyDayRateSnapshot')
                                            : 0) +
                                        (numOf(a, 'nightWorked') != 0
                                            ? numOf(
                                                a,
                                                'companyNightRateSnapshot',
                                              )
                                            : 0),
                                  );
                                  final adv = store
                                      .list('advances')
                                      .where((a) => a['projectId'] == pid)
                                      .fold<double>(
                                        0,
                                        (s, a) => s + numOf(a, 'amount'),
                                      );
                                  final exp = store
                                      .list('expenses')
                                      .where((a) => a['projectId'] == pid)
                                      .fold<double>(
                                        0,
                                        (s, a) => s + numOf(a, 'amount'),
                                      );
                                  return [
                                    strOf(p, 'name'),
                                    store.money(due),
                                    store.money(adv),
                                    store.money(exp),
                                    store.money(due - adv - exp),
                                  ];
                                }(),
                            ],
                          ),
                        const SizedBox(height: 28),
                        const Divider(color: Color(0xFFCBD5E1)),
                        Text(
                          '$company · تقرير مولّد من التطبيق بتاريخ ${todayIso()} · الحذف ممنوع من التطبيق',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
