import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/entity_form.dart';
import 'specs.dart';

/// لوحة معلومات سطح المكتب: شريط مؤشرات مدمج، صف إجراءات سريعة،
/// وجداول كثيفة جنب بعض (حضور/مقارنة شهرية | أمناء/تنبيهات/آخر نشاط).
/// لا بطاقات عملاقة ولا تدرجات ضخمة ولا شبكات أيقونات موبايل.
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
        final payday = intOf(store.settings, 'paydayDayOfMonth') == 0
            ? 15
            : intOf(store.settings, 'paydayDayOfMonth');
        final cycle = getPaydayCycleInfo(today, payday);
        final activeWorkers = store
            .list('workers')
            .where((w) => boolOf(w, 'active'))
            .length;
        final sculptors = store
            .list('workers')
            .where((w) => boolOf(w, 'active') && strOf(w, 'role') == 'نحات')
            .length;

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

        final kpis = <Widget>[
          KpiTile(
            label: 'إجمالي اللي مع الأمناء',
            value: store.money(balances.totalBalance),
            icon: Icons.account_balance_wallet_outlined,
            color: DortmunColors.violet,
            onTap: () => openRoute('custodians'),
          ),
          KpiTile(
            label: 'فودافون كاش',
            value: store.money(balances.totalVodafone),
            icon: Icons.phone_android,
            color: DortmunColors.amberDark,
            onTap: () => openRoute('custodians'),
          ),
          KpiTile(
            label: 'الجيب',
            value: store.money(balances.totalPocket),
            icon: Icons.wallet_outlined,
            color: DortmunColors.green,
            onTap: () => openRoute('custodians'),
          ),
          KpiTile(
            label: 'سلف مفتوحة',
            value: store.money(openAdvances),
            icon: Icons.payments_outlined,
            color: DortmunColors.rose,
            subtitle: 'سلف اليوم ${store.money(todayAdvances)}',
            onTap: () => openRoute('advances'),
          ),
          KpiTile(
            label: 'حاضرين اليوم',
            value: store.number(todayAtt.length),
            icon: Icons.how_to_reg_outlined,
            color: DortmunColors.green,
            subtitle:
                'من ${store.number(activeWorkers)} نشط · نحاتية ${store.number(sculptors)}',
            onTap: () => openRoute('attendance'),
          ),
          KpiTile(
            label: 'شيكات معلقة',
            value: store.number(pendingChecks.length),
            icon: Icons.account_balance_outlined,
            color: DortmunColors.blue,
            subtitle: store.money(
              pendingChecks.fold<double>(0, (s, c) => s + numOf(c, 'amount')),
            ),
            onTap: () => openRoute('checks'),
          ),
          KpiTile(
            label: 'قبض يوم ${store.number(payday)}',
            value: cycle.daysUntilPayday >= 0
                ? 'بعد ${store.number(cycle.daysUntilPayday)} يوم'
                : 'من ${store.number(-cycle.daysUntilPayday)} يوم',
            icon: Icons.event_available_outlined,
            color: DortmunColors.violet,
            subtitle: 'الدورة ${cycle.from} إلى ${cycle.to}',
            onTap: () => openRoute('settlements'),
          ),
        ];

        final content = ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          children: [
            if (dueAlerts.isNotEmpty) ...[
              _dueChecksStrip(context, dueAlerts),
              const SizedBox(height: 10),
            ],
            // شريط المؤشرات
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final perRow = w >= 1250
                    ? 7
                    : w >= 850
                    ? 4
                    : 2;
                final tileWidth = (w - (perRow - 1) * 8) / perRow;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final kpi in kpis)
                      SizedBox(width: tileWidth, child: kpi),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            _quickActions(context),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final left = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _attendancePanel(context),
                    const SizedBox(height: 10),
                    _comparisonPanel(context, comparison),
                  ],
                );
                final right = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _custodiansPanel(context, balances),
                    const SizedBox(height: 10),
                    _alertsPanel(
                      context,
                      dueAlerts.length,
                      negativeCustodians,
                      openAdvances,
                    ),
                    const SizedBox(height: 10),
                    _recentPanel(context, recentActivity),
                  ],
                );
                if (constraints.maxWidth < 1050) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [left, const SizedBox(height: 10), right],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: left),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: right),
                  ],
                );
              },
            ),
          ],
        );

        // السحب للتحديث نمط موبايل — على سطح المكتب المزامنة من الشريط.
        if (MediaQuery.sizeOf(context).width >= 900) return content;
        return RefreshIndicator(
          onRefresh: () async {
            await store.pullFromCloud();
            if (store.pendingChanges > 0) await store.retryPushNow();
          },
          child: content,
        );
      },
    );
  }

  Widget _dueChecksStrip(
    BuildContext context,
    List<({Rec check, int daysRemaining})> dueAlerts,
  ) {
    return Card(
      color: DortmunColors.rose.withValues(alpha: 0.09),
      child: InkWell(
        onTap: () => openRoute('checks'),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              const Icon(
                Icons.warning_amber,
                color: DortmunColors.rose,
                size: 18,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'تنبيه استحقاق شيكات: ${store.number(dueAlerts.length)} شيك خلال ٣ أيام أو أقل — '
                  '${dueAlerts.map((a) => 'شيك ${strOf(a.check, 'number')} (${a.daysRemaining < 0 ? 'متأخر ${store.number(-a.daysRemaining)} يوم' : 'بعد ${store.number(a.daysRemaining)} يوم'})').join(' · ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(Icons.chevron_left, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickActions(BuildContext context) {
    Widget btn(
      IconData icon,
      String label,
      Color color,
      VoidCallback onPressed,
    ) => CompactButton(
      icon: icon,
      label: label,
      color: color,
      onPressed: onPressed,
    );
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        btn(
          Icons.payments_outlined,
          'سلفة',
          DortmunColors.amberDark,
          () => _openForm(context, advancesSpec()),
        ),
        btn(
          Icons.receipt_long_outlined,
          'مصروف',
          DortmunColors.rose,
          () => _openForm(context, expensesSpec()),
        ),
        btn(
          Icons.south_west,
          'دفعة وصلتني',
          DortmunColors.green,
          () => _openForm(context, incomingSpec()),
        ),
        btn(
          Icons.swap_horiz,
          'تحويل / سحب جيب',
          DortmunColors.violet,
          () => _openForm(context, transfersSpec()),
        ),
        btn(
          Icons.person_add_alt_outlined,
          'عامل جديد',
          DortmunColors.teal,
          () => _openForm(context, workersSpec()),
        ),
        btn(
          Icons.account_balance_outlined,
          'شيك',
          DortmunColors.blue,
          () => _openForm(context, checksSpec()),
        ),
        btn(
          Icons.groups_outlined,
          'حضور جماعي',
          DortmunColors.green,
          () => openRoute('bulk'),
        ),
        btn(
          Icons.today_outlined,
          'كشف اليوم',
          DortmunColors.rose,
          () => openRoute('daily'),
        ),
        btn(
          Icons.notifications_active_outlined,
          'التنبيهات',
          DortmunColors.amberDark,
          () => openRoute('alerts'),
        ),
        btn(
          Icons.table_chart_outlined,
          'تصدير Excel',
          const Color(0xFF107C41),
          () async =>
              shareXlsx(buildFullWorkbook(store), fullWorkbookFilename()),
        ),
        btn(
          Icons.smart_toy_outlined,
          'زكي',
          DortmunColors.amberDark,
          () => openRoute('zaki'),
        ),
      ],
    );
  }

  Widget _attendancePanel(BuildContext context) {
    final now = DateTime.now();
    final values = <double>[];
    final labels = <String>[];
    const dayNames = ['اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت', 'حد'];
    for (var i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final iso =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      values.add(
        store
            .list('attendances')
            .where((a) => strOf(a, 'date') == iso && numOf(a, 'dayWorked') != 0)
            .length
            .toDouble(),
      );
      labels.add(dayNames[d.weekday - 1]);
    }
    return PanelCard(
      title: 'نشاط آخر ٧ أيام — حضور',
      icon: Icons.bar_chart_outlined,
      trailing: CompactButton(
        icon: Icons.how_to_reg_outlined,
        label: 'تشغيل اليوم',
        onPressed: () => openRoute('daily-ops'),
      ),
      child: MiniBarChart(
        values: values,
        labels: labels,
        height: 128,
        format: (v) => store.number(v),
      ),
    );
  }

  Widget _comparisonPanel(
    BuildContext context,
    List<(String, IconData, Color, double, double)> comparison,
  ) {
    const flexes = [3, 3, 3, 3, 2];
    return PanelCard(
      title: 'الشهر ده مقابل الشهر اللي فات',
      icon: Icons.compare_arrows_outlined,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const DenseTableRow(
            header: true,
            height: 30,
            flexes: flexes,
            cells: [
              TableCellText('البند', bold: true, muted: true),
              TableCellText(
                'الشهر ده',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
              TableCellText(
                'الشهر اللي فات',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
              TableCellText(
                'الفرق',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
              TableCellText(
                'التغير',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
            ],
          ),
          for (var i = 0; i < comparison.length; i++)
            _comparisonRow(comparison[i], zebra: i.isOdd),
        ],
      ),
    );
  }

  Widget _comparisonRow(
    (String, IconData, Color, double, double) c, {
    required bool zebra,
  }) {
    final (label, icon, color, current, previous) = c;
    final delta = current - previous;
    final pct = previous == 0 ? null : delta / previous * 100;
    final up = delta > 0.005;
    final flat = delta.abs() <= 0.005;
    final good = label == 'مقبوضات واردة' ? up : !up;
    return DenseTableRow(
      height: 34,
      zebra: zebra,
      flexes: const [3, 3, 3, 3, 2],
      cells: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 7),
            Flexible(child: TableCellText(label, bold: true)),
          ],
        ),
        TableCellText(store.money(current), bold: true, align: TextAlign.end),
        TableCellText(store.money(previous), muted: true, align: TextAlign.end),
        TableCellText(
          '${delta > 0 ? '+' : ''}${store.money(delta)}',
          color: flat ? null : color,
          align: TextAlign.end,
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: StatusPill(
            flat
                ? 'ثابت'
                : '${up ? '▲' : '▼'} ${pct == null ? 'جديد' : '${store.number(pct.abs())}٪'}',
            flat
                ? DortmunColors.slate
                : (good ? DortmunColors.green : DortmunColors.rose),
          ),
        ),
      ],
    );
  }

  Widget _custodiansPanel(
    BuildContext context,
    CustodianBalancesResult balances,
  ) {
    const flexes = [3, 3, 3, 3];
    return PanelCard(
      title: 'أرصدة الأمناء — مين معاه كام؟',
      icon: Icons.account_balance_wallet_outlined,
      iconColor: DortmunColors.violet,
      trailing: CompactButton(
        icon: Icons.open_in_new_outlined,
        label: 'الأمناء',
        onPressed: () => openRoute('custodians'),
      ),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                DonutChart(
                  a: balances.totalVodafone,
                  b: balances.totalPocket,
                  size: 76,
                  center: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        store.money(balances.totalBalance),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 10.5,
                        ),
                      ),
                      const Text('الإجمالي', style: TextStyle(fontSize: 9.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      DetailRow(
                        'على فودافون كاش',
                        store.money(balances.totalVodafone),
                        icon: Icons.phone_android,
                        valueColor: DortmunColors.amberDark,
                      ),
                      DetailRow(
                        'في الجيب',
                        store.money(balances.totalPocket),
                        icon: Icons.wallet_outlined,
                        valueColor: DortmunColors.green,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const DenseTableRow(
            header: true,
            height: 30,
            flexes: flexes,
            cells: [
              TableCellText('الأمين', bold: true, muted: true),
              TableCellText(
                'فودافون',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
              TableCellText(
                'جيب',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
              TableCellText(
                'الإجمالي',
                bold: true,
                muted: true,
                align: TextAlign.end,
              ),
            ],
          ),
          for (var i = 0; i < balances.all.length; i++)
            DenseTableRow(
              height: 34,
              zebra: i.isOdd,
              flexes: flexes,
              onTap: () =>
                  openRoute('custodian-detail:${balances.all[i].custodian}'),
              cells: [
                Row(
                  children: [
                    NameAvatar(balances.all[i].name, radius: 11),
                    const SizedBox(width: 7),
                    Flexible(
                      child: TableCellText(balances.all[i].name, bold: true),
                    ),
                  ],
                ),
                TableCellText(
                  store.money(balances.all[i].vodafoneBalance),
                  align: TextAlign.end,
                ),
                TableCellText(
                  store.money(balances.all[i].pocketBalance),
                  align: TextAlign.end,
                ),
                TableCellText(
                  store.money(balances.all[i].balance),
                  bold: true,
                  align: TextAlign.end,
                ),
              ],
            ),
          if (balances.unassignedReceived != 0 || balances.unassignedPaid != 0)
            DenseTableRow(
              height: 34,
              flexes: flexes,
              cells: [
                const Row(
                  children: [
                    Icon(Icons.help_outline, size: 16),
                    SizedBox(width: 7),
                    Flexible(child: TableCellText('غير محدد — سجلات قديمة')),
                  ],
                ),
                TableCellText(
                  'وارد ${store.money(balances.unassignedReceived)}',
                  muted: true,
                  align: TextAlign.end,
                ),
                TableCellText(
                  'منصرف ${store.money(balances.unassignedPaid)}',
                  muted: true,
                  align: TextAlign.end,
                ),
                const TableCellText('—', muted: true, align: TextAlign.end),
              ],
            ),
        ],
      ),
    );
  }

  Widget _alertsPanel(
    BuildContext context,
    int dueCount,
    int negativeCustodians,
    double openAdvances,
  ) {
    return PanelCard(
      title: 'ملخص التنبيهات',
      icon: Icons.notifications_active_outlined,
      trailing: CompactButton(
        icon: Icons.open_in_new_outlined,
        label: 'مركز التنبيهات',
        onPressed: () => openRoute('alerts'),
      ),
      child: Column(
        children: [
          DetailRow(
            'شيكات مستحقة قريب',
            store.number(dueCount),
            icon: Icons.account_balance_outlined,
            valueColor: dueCount == 0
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
            valueColor: store.pendingChanges == 0
                ? DortmunColors.green
                : DortmunColors.amberDark,
          ),
        ],
      ),
    );
  }

  Widget _recentPanel(BuildContext context, List<Rec> recentActivity) {
    return PanelCard(
      title: 'آخر نشاط',
      icon: Icons.history_outlined,
      iconColor: DortmunColors.blue,
      padding: EdgeInsets.zero,
      child: recentActivity.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'لا توجد عمليات مسجلة بعد',
                style: TextStyle(fontSize: 12.5),
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < recentActivity.length; i++)
                  DenseTableRow(
                    height: 32,
                    zebra: i.isOdd,
                    flexes: const [5, 3],
                    cells: [
                      Row(
                        children: [
                          const Icon(
                            Icons.bolt_outlined,
                            size: 15,
                            color: DortmunColors.amberDark,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: TableCellText(
                              strOf(recentActivity[i], 'details'),
                            ),
                          ),
                        ],
                      ),
                      TableCellText(
                        '${strOf(recentActivity[i], 'timestamp')} · ${strOf(recentActivity[i], 'deviceName')}',
                        muted: true,
                        align: TextAlign.end,
                      ),
                    ],
                  ),
              ],
            ),
    );
  }

  void _openForm(BuildContext context, EntitySpec spec) {
    openEntityForm(context, store, spec);
  }
}
