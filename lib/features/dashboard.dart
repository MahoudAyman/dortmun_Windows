import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../core/excel_export.dart';
import '../widgets/entity_form.dart';
import 'details.dart';
import 'specs.dart';

class DashboardPage extends StatelessWidget {
  final AppStore store;
  final void Function(String route) openRoute;
  const DashboardPage({
    super.key,
    required this.store,
    required this.openRoute,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final balances = store.custodianBalances;
        final today = todayIso();
        final todayAtt = store
            .list('attendances')
            .where((a) => strOf(a, 'date') == today)
            .toList();
        final todayAdvances = store
            .list('advances')
            .where((a) => strOf(a, 'date') == today)
            .fold<double>(0, (s, a) => s + numOf(a, 'amount'));
        final openAdvances = store
            .list('advances')
            .where((a) => a['settlementId'] == null)
            .fold<double>(0, (s, a) => s + numOf(a, 'amount'));
        final pendingChecks = store
            .list('checks')
            .where((c) => strOf(c, 'status') == 'معلق')
            .toList();
        final dueAlerts = getDueChecksAlerts(store.list('checks'), today);
        final cycle = getPaydayCycleInfo(
          today,
          intOf(store.settings, 'paydayDayOfMonth') == 0
              ? 15
              : intOf(store.settings, 'paydayDayOfMonth'),
        );
        final activeWorkers = store
            .list('workers')
            .where((w) => boolOf(w, 'active'))
            .length;
        final sculptors = store
            .list('workers')
            .where((w) => boolOf(w, 'active') && strOf(w, 'role') == 'نحات')
            .length;
        final wide = MediaQuery.sizeOf(context).width >= 1000;

        // مقارنة الفترة: الشهر ده مقابل الشهر اللي فات
        final nowD = DateTime.now();
        String monthKey(int y, int m) => '$y-${m.toString().padLeft(2, '0')}';
        final thisMonth = monthKey(nowD.year, nowD.month);
        final lastMonth = nowD.month == 1
            ? monthKey(nowD.year - 1, 12)
            : monthKey(nowD.year, nowD.month - 1);
        double monthSum(String collection, String key, String month) => store
            .list(collection)
            .where((r) => strOf(r, 'date').startsWith(month))
            .fold<double>(0, (sum, r) => sum + numOf(r, key));
        final comparison = <(String, IconData, Color, double, double)>[
          (
            'سلف',
            Icons.payments_outlined,
            DortmunColors.amberDark,
            monthSum('advances', 'amount', thisMonth),
            monthSum('advances', 'amount', lastMonth),
          ),
          (
            'مصاريف',
            Icons.receipt_long_outlined,
            DortmunColors.rose,
            monthSum('expenses', 'amount', thisMonth),
            monthSum('expenses', 'amount', lastMonth),
          ),
          (
            'مقبوضات واردة',
            Icons.south_west,
            DortmunColors.green,
            monthSum('incomingPayments', 'amount', thisMonth),
            monthSum('incomingPayments', 'amount', lastMonth),
          ),
        ];
        final negativeCustodians = balances.all
            .where(
              (b) =>
                  b.balance < -0.01 ||
                  b.vodafoneBalance < -0.01 ||
                  b.pocketBalance < -0.01,
            )
            .length;
        final recentActivity = store.list('auditLogs').take(8).toList();

        return RefreshIndicator(
          onRefresh: () async {
            await store.pullFromCloud();
            if (store.pendingChanges > 0) await store.retryPushNow();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: [
              // ترويسة الهوية
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [DortmunColors.navy, DortmunColors.slate],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: DortmunColors.amber,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'د',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: DortmunColors.navy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strOf(store.settings, 'companyName').isEmpty
                                    ? 'شركة دورتمون للمقاولات'
                                    : strOf(store.settings, 'companyName'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'نظام الإدارة الهندسية والمالية الحديث',
                                style: TextStyle(color: Color(0xFFCBD5E1)),
                              ),
                            ],
                          ),
                        ),
                        SyncChip(store),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'إجمالي اللي مع الأمناء',
                      style: TextStyle(color: Color(0xFFCBD5E1)),
                    ),
                    Text(
                      store.money(balances.totalBalance),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _heroChip(
                          Icons.phone_android,
                          'فودافون كاش',
                          store.money(balances.totalVodafone),
                        ),
                        const SizedBox(width: 10),
                        _heroChip(
                          Icons.wallet_outlined,
                          'الجيب',
                          store.money(balances.totalPocket),
                        ),
                      ],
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
                        a: balances.totalVodafone,
                        b: balances.totalPocket,
                        size: 112,
                        center: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              store.money(balances.totalBalance),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                            const Text(
                              'الإجمالي',
                              style: TextStyle(fontSize: 10),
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
                              store.money(balances.totalVodafone),
                              icon: Icons.phone_android,
                              valueColor: DortmunColors.blue,
                            ),
                            DetailRow(
                              'في الجيب',
                              store.money(balances.totalPocket),
                              icon: Icons.wallet_outlined,
                              valueColor: DortmunColors.green,
                            ),
                            DetailRow(
                              'سلف مفتوحة',
                              store.money(openAdvances),
                              icon: Icons.payments_outlined,
                              valueColor: DortmunColors.rose,
                            ),
                            const SizedBox(height: 6),
                            FilledButton.tonalIcon(
                              onPressed: () async => shareXlsx(
                                buildFullWorkbook(store),
                                fullWorkbookFilename(),
                              ),
                              icon: const Icon(Icons.table_chart_outlined),
                              label: const Text('تصدير كل البيانات Excel'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionTitle(
                'نشاط آخر ٧ أيام — حضور',
                icon: Icons.bar_chart_outlined,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Builder(
                    builder: (context) {
                      final now = DateTime.now();
                      final values = <double>[];
                      final labels = <String>[];
                      const dayNames = [
                        'اتنين',
                        'تلات',
                        'أربع',
                        'خميس',
                        'جمعة',
                        'سبت',
                        'حد',
                      ];
                      for (var i = 6; i >= 0; i--) {
                        final d = now.subtract(Duration(days: i));
                        final iso =
                            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                        values.add(
                          store
                              .list('attendances')
                              .where(
                                (a) =>
                                    strOf(a, 'date') == iso &&
                                    numOf(a, 'dayWorked') != 0,
                              )
                              .length
                              .toDouble(),
                        );
                        labels.add(dayNames[d.weekday - 1]);
                      }
                      return MiniBarChart(
                        values: values,
                        labels: labels,
                        format: (v) => store.number(v),
                      );
                    },
                  ),
                ),
              ),
              if (dueAlerts.isNotEmpty) ...[
                const SizedBox(height: 14),
                Card(
                  color: DortmunColors.rose.withValues(alpha: 0.1),
                  child: ListTile(
                    leading: const Icon(
                      Icons.warning_amber,
                      color: DortmunColors.rose,
                    ),
                    title: Text(
                      'تنبيه استحقاق شيكات: ${store.number(dueAlerts.length)} شيك خلال ٣ أيام أو أقل',
                    ),
                    subtitle: Text(
                      dueAlerts
                          .map(
                            (a) =>
                                'شيك ${strOf(a.check, 'number')} (${a.daysRemaining < 0 ? 'متأخر ${store.number(-a.daysRemaining)} يوم' : 'بعد ${store.number(a.daysRemaining)} يوم'})',
                          )
                          .join(' · '),
                    ),
                    onTap: () => openRoute('checks'),
                  ),
                ),
              ],
              const SectionTitle(
                'الشهر ده مقابل الشهر اللي فات',
                icon: Icons.compare_arrows_outlined,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: wide
                      ? Row(
                          children: [
                            for (var i = 0; i < comparison.length; i++) ...[
                              if (i > 0) const SizedBox(width: 24),
                              Expanded(
                                child: _comparisonCell(context, comparison[i]),
                              ),
                            ],
                          ],
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < comparison.length; i++) ...[
                              if (i > 0) const Divider(height: 24),
                              _comparisonCell(context, comparison[i]),
                            ],
                          ],
                        ),
                ),
              ),
              // ملخص التنبيهات + آخر نشاط (جنب بعض على الواسع)
              LayoutBuilder(
                builder: (context, constraints) {
                  final alertsCard = Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.notifications_active_outlined,
                                color: DortmunColors.amberDark,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'ملخص التنبيهات',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          DetailRow(
                            'شيكات مستحقة قريب',
                            store.number(dueAlerts.length),
                            icon: Icons.account_balance_outlined,
                            valueColor: dueAlerts.isEmpty
                                ? DortmunColors.green
                                : DortmunColors.rose,
                          ),
                          DetailRow(
                            'أرصدة أمناء سالبة',
                            store.number(negativeCustodians),
                            icon: Icons.warning_amber_outlined,
                            valueColor: negativeCustodians == 0
                                ? DortmunColors.green
                                : DortmunColors.rose,
                          ),
                          DetailRow(
                            'سلف مفتوحة',
                            store.money(openAdvances),
                            icon: Icons.payments_outlined,
                          ),
                          DetailRow(
                            'تغييرات مستنية الرفع',
                            store.number(store.pendingChanges),
                            icon: Icons.cloud_upload_outlined,
                          ),
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed: () => openRoute('alerts'),
                            icon: const Icon(Icons.open_in_new_outlined),
                            label: const Text('فتح مركز التنبيهات'),
                          ),
                        ],
                      ),
                    ),
                  );
                  final recentCard = Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.history_outlined,
                                color: DortmunColors.blue,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'آخر نشاط',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (recentActivity.isEmpty)
                            const Text('لا توجد عمليات مسجلة بعد')
                          else
                            for (final log in recentActivity)
                              ListTile(
                                dense: store.density == 'compact',
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.bolt_outlined,
                                  size: 19,
                                  color: DortmunColors.amberDark,
                                ),
                                title: Text(
                                  strOf(log, 'details'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${strOf(log, 'timestamp')} · ${strOf(log, 'deviceName')}',
                                ),
                              ),
                        ],
                      ),
                    ),
                  );
                  if (!wide) {
                    return Column(
                      children: [
                        const SizedBox(height: 14),
                        alertsCard,
                        const SizedBox(height: 12),
                        recentCard,
                      ],
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: alertsCard),
                        const SizedBox(width: 14),
                        Expanded(flex: 2, child: recentCard),
                      ],
                    ),
                  );
                },
              ),
              const SectionTitle('اختصارات سريعة', icon: Icons.bolt_outlined),
              GridView.count(
                crossAxisCount: wide ? 8 : 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: wide ? 1.15 : 0.82,
                children: [
                  _shortcut(
                    context,
                    Icons.payments_outlined,
                    'سلفة',
                    DortmunColors.amberDark,
                    () => _openForm(context, advancesSpec()),
                  ),
                  _shortcut(
                    context,
                    Icons.groups_outlined,
                    'حضور جماعي',
                    DortmunColors.green,
                    () => openRoute('bulk'),
                  ),
                  _shortcut(
                    context,
                    Icons.receipt_long_outlined,
                    'مصروف',
                    DortmunColors.blue,
                    () => _openForm(context, expensesSpec()),
                  ),
                  _shortcut(
                    context,
                    Icons.swap_horiz,
                    'تحويل أمين',
                    DortmunColors.violet,
                    () => _openForm(context, transfersSpec()),
                  ),
                  _shortcut(
                    context,
                    Icons.south_west,
                    'دفعة وصلتني',
                    DortmunColors.green,
                    () => _openForm(context, incomingSpec()),
                  ),
                  _shortcut(
                    context,
                    Icons.account_balance_outlined,
                    'شيك',
                    DortmunColors.blue,
                    () => openRoute('checks'),
                  ),
                  _shortcut(
                    context,
                    Icons.smart_toy_outlined,
                    'زكي',
                    DortmunColors.amberDark,
                    () => openRoute('zaki'),
                  ),
                  _shortcut(
                    context,
                    Icons.today_outlined,
                    'كشف اليوم',
                    DortmunColors.rose,
                    () => openRoute('daily'),
                  ),
                  _shortcut(
                    context,
                    Icons.notifications_active_outlined,
                    'التنبيهات',
                    DortmunColors.amberDark,
                    () => openRoute('alerts'),
                  ),
                  _shortcut(
                    context,
                    Icons.person_add_alt_outlined,
                    'عامل جديد',
                    DortmunColors.teal,
                    () => _openForm(context, workersSpec()),
                  ),
                  _shortcut(
                    context,
                    Icons.search,
                    'بحث شامل',
                    DortmunColors.sky,
                    () => openRoute('search'),
                  ),
                  _shortcut(
                    context,
                    Icons.cloud_upload_outlined,
                    'رفع للخادم',
                    DortmunColors.green,
                    () => openRoute('sync'),
                  ),
                ],
              ),
              const SectionTitle('ملخص اليوم', icon: Icons.today_outlined),
              GridView.count(
                crossAxisCount: wide ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: wide ? 1.5 : 1.25,
                children: [
                  StatCard(
                    label: 'حاضرين اليوم',
                    value: store.number(todayAtt.length),
                    icon: Icons.how_to_reg_outlined,
                    color: DortmunColors.green,
                    subtitle:
                        'من ${store.number(activeWorkers)} عامل نشط · نحاتية ${store.number(sculptors)}',
                    onTap: () => openRoute('attendance'),
                  ),
                  StatCard(
                    label: 'سلف اليوم',
                    value: store.money(todayAdvances),
                    icon: Icons.payments_outlined,
                    color: DortmunColors.amberDark,
                    subtitle: 'المفتوحة كلها ${store.money(openAdvances)}',
                    onTap: () => openRoute('advances'),
                  ),
                  StatCard(
                    label: 'شيكات معلقة',
                    value: store.number(pendingChecks.length),
                    icon: Icons.account_balance_outlined,
                    color: DortmunColors.blue,
                    subtitle: store.money(
                      pendingChecks.fold<double>(
                        0,
                        (s, c) => s + numOf(c, 'amount'),
                      ),
                    ),
                    onTap: () => openRoute('checks'),
                  ),
                  StatCard(
                    label:
                        'قبض يوم ${store.number(intOf(store.settings, 'paydayDayOfMonth') == 0 ? 15 : intOf(store.settings, 'paydayDayOfMonth'))}',
                    value: cycle.daysUntilPayday >= 0
                        ? 'بعد ${store.number(cycle.daysUntilPayday)} يوم'
                        : 'من ${store.number(-cycle.daysUntilPayday)} يوم',
                    icon: Icons.event_available_outlined,
                    color: DortmunColors.violet,
                    subtitle: 'الدورة ${cycle.from} إلى ${cycle.to}',
                    onTap: () => openRoute('settlements'),
                  ),
                ],
              ),
              const SectionTitle(
                'أرصدة الأمناء — مين معاه كام؟',
                icon: Icons.account_balance_wallet_outlined,
              ),
              for (final b in balances.all) ...[
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: DortmunColors.amber.withValues(
                        alpha: 0.2,
                      ),
                      child: Text(
                        b.name.characters.first,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    title: Text(
                      b.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      'فودافون ${store.money(b.vodafoneBalance)} · جيب ${store.money(b.pocketBalance)}',
                    ),
                    trailing: MoneyText(
                      store,
                      b.balance,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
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
              if (balances.unassignedReceived != 0 ||
                  balances.unassignedPaid != 0)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: const Text('غير محدد — سجلات قديمة مفيهاش أمين'),
                    subtitle: Text(
                      'وارد ${store.money(balances.unassignedReceived)} · منصرف ${store.money(balances.unassignedPaid)}',
                    ),
                  ),
                ),
              const SectionTitle('كل الأقسام', icon: Icons.grid_view_outlined),
              GridView.count(
                crossAxisCount: wide ? 6 : 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: [
                  for (var i = 0; i < _sections.length; i++)
                    Card(
                      child: InkWell(
                        onTap: () => openRoute(_sections[i].$1),
                        borderRadius: BorderRadius.circular(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    DortmunColors.forIndex(i),
                                    DortmunColors.forIndex(i)
                                        .withValues(alpha: 0.7),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                _sections[i].$3,
                                color: Colors.white,
                                size: 23,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                _sections[i].$2,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _comparisonCell(
    BuildContext context,
    (String, IconData, Color, double, double) c,
  ) {
    final (label, icon, color, current, previous) = c;
    final delta = current - previous;
    final pct = previous == 0 ? null : delta / previous * 100;
    final up = delta > 0.005;
    final flat = delta.abs() <= 0.005;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            StatusPill(
              flat
                  ? 'زي الشهر اللي فات'
                  : '${up ? '▲' : '▼'} ${pct == null ? 'جديد' : '${store.number(pct.abs())}٪'}',
              flat
                  ? DortmunColors.slate
                  : (label == 'مقبوضات واردة'
                        ? (up ? DortmunColors.green : DortmunColors.rose)
                        : (up ? DortmunColors.rose : DortmunColors.green)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DetailRow('الشهر ده', store.money(current)),
        DetailRow('الشهر اللي فات', store.money(previous)),
        DetailRow(
          'الفرق',
          '${delta > 0 ? '+' : ''}${store.money(delta)}',
          valueColor: flat ? null : color,
        ),
      ],
    );
  }

  Widget _heroChip(IconData icon, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: DortmunColors.amber, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shortcut(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  void _openForm(BuildContext context, EntitySpec spec) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EntityFormPage(store: store, spec: spec),
      ),
    );
  }
}

const _sections = <(String, String, IconData)>[
  ('workers', 'العمال', Icons.engineering_outlined),
  ('projects', 'المشاريع', Icons.apartment_outlined),
  ('daily-ops', 'تشغيل اليوم', Icons.how_to_reg_outlined),
  ('attendance', 'الحضور', Icons.fact_check_outlined),
  ('bulk', 'إضافة جماعية', Icons.groups_outlined),
  ('advances', 'السلف', Icons.payments_outlined),
  ('checks', 'الشيكات', Icons.account_balance_outlined),
  ('custodians', 'الأمناء', Icons.account_balance_wallet_outlined),
  ('expenses', 'المصاريف', Icons.receipt_long_outlined),
  ('incoming', 'المقبوضات', Icons.south_west),
  ('extracts', 'المستخلصات', Icons.description_outlined),
  ('extras', 'الإضافي والناش', Icons.add_task_outlined),
  ('deductions', 'الخصومات', Icons.remove_circle_outline),
  ('settlements', 'قبض يوم ١٥', Icons.event_available_outlined),
  ('reports', 'التقارير', Icons.bar_chart_outlined),
  ('ledger', 'حسابي الشامل', Icons.account_balance),
  ('daily', 'كشف اليوم بالتفصيل', Icons.today_outlined),
  ('alerts', 'التنبيهات والمتابعة', Icons.notifications_active_outlined),
  ('excel', 'إكسيل مباشر', Icons.table_chart_outlined),
  ('sync', 'مركز المزامنة', Icons.sync_outlined),
  ('notifications', 'الإشعارات', Icons.notifications_outlined),
  ('zaki', 'زكي', Icons.smart_toy_outlined),
  ('settings', 'الإعدادات', Icons.settings_outlined),
];
