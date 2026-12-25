import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'details.dart';

/// تقرير اليوم: اختار يوم وشوف كل اللي اشتغلوا، اللي سهروا،
/// اللي اتخصملهم، والسلف — كل واحد آخد كام — مع الأعداد والإجماليات.
class DayReportPage extends StatefulWidget {
  final AppStore store;
  const DayReportPage({super.key, required this.store});

  @override
  State<DayReportPage> createState() => _DayReportPageState();
}

const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String _isoOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _deductionModeLabel(String mode) => switch (mode) {
  'day' => 'يومية كاملة',
  'half_day' => 'نص يومية',
  'quarter_day' => 'ربع يومية',
  _ => 'مبلغ',
};

/// تجميع حركات شخص واحد في اليوم المختار.
class _Person {
  final int workerId;
  Rec? worker;
  String name = 'عامل غير مسجل';
  String role = '';
  bool worked = false;
  bool night = false;
  double dayWage = 0;
  double nightWage = 0;
  double company = 0;
  double advances = 0;
  double deductions = 0;
  final Set<String> projects = {};

  _Person(this.workerId);

  double get wage => dayWage + nightWage;
  double get net => wage - advances - deductions;
  bool get active => worked || night || advances != 0 || deductions != 0;
}

class _DayReportPageState extends State<DayReportPage> {
  String _date = todayIso();

  AppStore get store => widget.store;

  DateTime get _parsed => DateTime.tryParse(_date) ?? DateTime.now();

  void _shift(int days) =>
      setState(() => _date = _isoOf(_parsed.add(Duration(days: days))));

  void _setDaysAgo(int days) => setState(
    () => _date = _isoOf(DateTime.now().subtract(Duration(days: days))),
  );

  int get _daysAgo {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = _parsed;
    return today.difference(DateTime(d.year, d.month, d.day)).inDays;
  }

  String get _relativeLabel => switch (_daysAgo) {
    0 => 'النهارده',
    1 => 'إمبارح',
    2 => 'أول إمبارح',
    _ => '',
  };

  Future<void> _export() async {
    try {
      await shareXlsx(
        buildDayReport(store, _date),
        'دورتمون_تقرير_يوم_$_date.xlsx',
        text: 'تقرير يوم $_date — دورتمون للمقاولات',
      );
    } catch (_) {
      if (mounted) showSnack(context, 'معرفناش نجهز ملف الإكسل، جرّب تاني');
    }
  }

  void _openWorker(_Person p) {
    final w = p.worker;
    if (w != null) openRecordDetail(context, store, 'workers', w);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        // ── تجميع بيانات اليوم ──────────────────────────────────────
        final people = <int, _Person>{};
        _Person personFor(int workerId) => people.putIfAbsent(workerId, () {
          final p = _Person(workerId);
          p.worker = store.byId('workers', workerId);
          if (p.worker != null) {
            p.name = strOf(p.worker!, 'name');
            p.role = strOf(p.worker!, 'role');
          }
          return p;
        });

        final attendances = store
            .list('attendances')
            .where((a) => strOf(a, 'date') == _date)
            .toList();
        for (final a in attendances) {
          final p = personFor(intOf(a, 'workerId'));
          final project = store.projectName(intOf(a, 'projectId'));
          if (project != '—') p.projects.add(project);
          if (numOf(a, 'dayWorked') != 0) {
            p.worked = true;
            p.dayWage += numOf(a, 'workerDayRateSnapshot');
            p.company += numOf(a, 'companyDayRateSnapshot');
          }
          if (numOf(a, 'nightWorked') != 0) {
            p.night = true;
            p.nightWage += numOf(a, 'workerNightRateSnapshot');
            p.company += numOf(a, 'companyNightRateSnapshot');
          }
        }

        final advances =
            store
                .list('advances')
                .where((a) => strOf(a, 'date') == _date)
                .toList()
              ..sort(
                (a, b) => store
                    .workerName(intOf(a, 'workerId'))
                    .compareTo(store.workerName(intOf(b, 'workerId'))),
              );
        for (final a in advances) {
          personFor(intOf(a, 'workerId')).advances += numOf(a, 'amount');
        }

        final deductions =
            store
                .list('deductions')
                .where((d) => strOf(d, 'date') == _date)
                .toList()
              ..sort(
                (a, b) => store
                    .workerName(intOf(a, 'workerId'))
                    .compareTo(store.workerName(intOf(b, 'workerId'))),
              );
        for (final d in deductions) {
          personFor(intOf(d, 'workerId')).deductions += numOf(d, 'amount');
        }

        final expenses = store
            .list('expenses')
            .where((e) => strOf(e, 'date') == _date)
            .toList();

        final all = people.values.where((p) => p.active).toList();
        final worked = all.where((p) => p.worked).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        final night = all.where((p) => p.night).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        final summary = [...all]
          ..sort((a, b) {
            final byWage = b.wage.compareTo(a.wage);
            return byWage != 0 ? byWage : a.name.compareTo(b.name);
          });

        double sumOf(double Function(_Person) f) =>
            all.fold(0, (s, p) => s + f(p));
        final totalWages = sumOf((p) => p.wage);
        final totalCompany = sumOf((p) => p.company);
        final totalAdvances = advances.fold<double>(
          0,
          (s, a) => s + numOf(a, 'amount'),
        );
        final totalDeductions = deductions.fold<double>(
          0,
          (s, d) => s + numOf(d, 'amount'),
        );
        final totalExpenses = expenses.fold<double>(
          0,
          (s, e) => s + numOf(e, 'amount'),
        );
        final dayNet = totalWages - totalAdvances - totalDeductions;
        final dayProfit = totalCompany - totalWages - totalExpenses;
        final nothingToday = all.isEmpty && expenses.isEmpty;

        return Scaffold(
          appBar: AppBar(
            title: const Text('تقرير اليوم'),
            actions: [
              IconButton(
                tooltip: 'تصدير إكسل',
                icon: const Icon(Icons.file_download_outlined),
                onPressed: _export,
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async => store.pullFromCloud(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                _header(context),
                const SizedBox(height: 14),
                _statsGrid(
                  workedCount: worked.length,
                  nightCount: night.length,
                  totalWages: totalWages,
                  totalAdvances: totalAdvances,
                  totalDeductions: totalDeductions,
                  dayNet: dayNet,
                  totalCompany: totalCompany,
                  dayProfit: dayProfit,
                ),
                if (nothingToday) ...[
                  const SizedBox(height: 16),
                  const EmptyState(
                    'مفيش أي حركة مسجلة في اليوم ده لسه.\nاختار يوم تاني من فوق، أو سجّل حضور وسلف الأول.',
                    icon: Icons.event_busy_outlined,
                  ),
                ],

                // ── اللي اشتغلوا ────────────────────────────────────
                SectionTitle(
                  'اللي اشتغلوا (${store.number(worked.length)})',
                  icon: Icons.construction,
                  trailing: worked.isEmpty
                      ? null
                      : StatusPill(
                          store.money(sumOf((p) => p.dayWage)),
                          DortmunColors.blue,
                          icon: Icons.wb_sunny_outlined,
                        ),
                ),
                if (worked.isEmpty)
                  const _EmptyRow(
                    'محدش اشتغل نهارية في اليوم ده',
                    Icons.construction,
                  )
                else
                  for (final p in worked) _workedRow(p),

                // ── اللي سهروا ──────────────────────────────────────
                SectionTitle(
                  'اللي سهروا (${store.number(night.length)})',
                  icon: Icons.nightlight_round,
                  trailing: night.isEmpty
                      ? null
                      : StatusPill(
                          store.money(sumOf((p) => p.nightWage)),
                          DortmunColors.violet,
                          icon: Icons.bedtime_outlined,
                        ),
                ),
                if (night.isEmpty)
                  const _EmptyRow(
                    'مفيش سهرات في اليوم ده',
                    Icons.bedtime_outlined,
                  )
                else
                  for (final p in night) _nightRow(p),

                // ── السلف ───────────────────────────────────────────
                SectionTitle(
                  'السلف (${store.number(advances.length)})',
                  icon: Icons.payments_outlined,
                  trailing: advances.isEmpty
                      ? null
                      : StatusPill(
                          store.money(totalAdvances),
                          DortmunColors.amberDark,
                          icon: Icons.account_balance_wallet_outlined,
                        ),
                ),
                if (advances.isEmpty)
                  const _EmptyRow(
                    'محدش آخد سلفة في اليوم ده',
                    Icons.payments_outlined,
                  )
                else ...[
                  for (final a in advances) _advanceRow(a),
                  _totalRow(
                    'إجمالي سلف اليوم',
                    totalAdvances,
                    DortmunColors.amberDark,
                  ),
                ],

                // ── الخصومات ────────────────────────────────────────
                SectionTitle(
                  'الخصومات (${store.number(deductions.length)})',
                  icon: Icons.remove_circle_outline,
                  trailing: deductions.isEmpty
                      ? null
                      : StatusPill(
                          store.money(totalDeductions),
                          DortmunColors.rose,
                          icon: Icons.trending_down,
                        ),
                ),
                if (deductions.isEmpty)
                  const _EmptyRow(
                    'مفيش خصومات في اليوم ده، الحمد لله',
                    Icons.verified_outlined,
                  )
                else ...[
                  for (final d in deductions) _deductionRow(d),
                  _totalRow(
                    'إجمالي خصومات اليوم',
                    totalDeductions,
                    DortmunColors.rose,
                  ),
                ],

                // ── مصاريف اليوم ────────────────────────────────────
                SectionTitle(
                  'مصاريف اليوم (${store.number(expenses.length)})',
                  icon: Icons.receipt_long_outlined,
                  trailing: expenses.isEmpty
                      ? null
                      : StatusPill(
                          store.money(totalExpenses),
                          DortmunColors.teal,
                          icon: Icons.shopping_bag_outlined,
                        ),
                ),
                if (expenses.isEmpty)
                  const _EmptyRow(
                    'مفيش مصاريف مسجلة في اليوم ده',
                    Icons.receipt_long_outlined,
                  )
                else ...[
                  for (final e in expenses) _expenseRow(e),
                  _totalRow(
                    'إجمالي مصاريف اليوم',
                    totalExpenses,
                    DortmunColors.teal,
                  ),
                ],

                // ── ملخص كل واحد ────────────────────────────────────
                SectionTitle(
                  'ملخص كل واحد في اليوم (${store.number(summary.length)})',
                  icon: Icons.summarize_outlined,
                ),
                if (summary.isEmpty)
                  const _EmptyRow(
                    'لسه مفيش حد له حركة في اليوم ده',
                    Icons.people_outline,
                  )
                else
                  _summaryTable(
                    summary,
                    totalWages: totalWages,
                    totalAdvances: totalAdvances,
                    totalDeductions: totalDeductions,
                    dayNet: dayNet,
                  ),

                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: _export,
                  icon: const Icon(Icons.file_download_outlined),
                  label: const Text('تصدير تقرير اليوم إكسل ومشاركته'),
                  style: FilledButton.styleFrom(
                    backgroundColor: DortmunColors.amber,
                    foregroundColor: DortmunColors.navy,
                    minimumSize: const Size.fromHeight(56),
                  ),
                ),
                const SizedBox(height: 10),
                Center(child: SyncChip(store)),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── الهيدر: تنقّل بين الأيام ──────────────────────────────────────
  Widget _header(BuildContext context) {
    final d = _parsed;
    final relative = _relativeLabel;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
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
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: DortmunColors.amberGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.calendar_month,
                  color: DortmunColors.navy,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'كشف اليوم كامل',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'مين اشتغل، مين سهر، مين آخد سلفة، ومين اتخصمله',
                      style: TextStyle(
                        color: Color(0xFFBFDBFE),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (relative.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    gradient: DortmunColors.amberGradient,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    relative,
                    style: const TextStyle(
                      color: DortmunColors.navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _arrowButton(
                icon: Icons.chevron_right,
                tooltip: 'اليوم اللي قبله',
                onTap: () => _shift(-1),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final picked = await pickDate(context, _date);
                    if (picked != null) setState(() => _date = picked);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Text(
                          '${_weekdays[d.weekday - 1]} ${store.number(d.day)} ${_months[d.month - 1]} ${store.number(d.year)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _date,
                              style: const TextStyle(
                                color: Color(0xFF93C5FD),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.edit_calendar_outlined,
                              size: 15,
                              color: Color(0xFF93C5FD),
                            ),
                            const SizedBox(width: 3),
                            const Text(
                              'اختار يوم تاني',
                              style: TextStyle(
                                color: Color(0xFF93C5FD),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _arrowButton(
                icon: Icons.chevron_left,
                tooltip: 'اليوم اللي بعده',
                onTap: () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final (label, daysAgo) in [
                ('النهارده', 0),
                ('إمبارح', 1),
                ('أول إمبارح', 2),
              ]) ...[
                Expanded(child: _quickChip(label, daysAgo)),
                if (daysAgo < 2) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _arrowButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }

  Widget _quickChip(String label, int daysAgo) {
    final selected = _daysAgo == daysAgo;
    return Material(
      color: selected
          ? DortmunColors.amber
          : Colors.white.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _setDaysAgo(daysAgo),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? DortmunColors.amber
                  : Colors.white.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? DortmunColors.navy : Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  // ── كروت الملخص ───────────────────────────────────────────────────
  Widget _statsGrid({
    required int workedCount,
    required int nightCount,
    required double totalWages,
    required double totalAdvances,
    required double totalDeductions,
    required double dayNet,
    required double totalCompany,
    required double dayProfit,
  }) {
    final cards = <Widget>[
      StatCard(
        label: 'اللي اشتغلوا',
        value: store.number(workedCount),
        icon: Icons.groups,
        color: DortmunColors.blue,
        subtitle: 'عامل نهارية',
      ),
      StatCard(
        label: 'عدد السهرات',
        value: store.number(nightCount),
        icon: Icons.nightlight_round,
        color: DortmunColors.violet,
        subtitle: 'سهرة الليلة',
      ),
      StatCard(
        label: 'إجمالي أجور اليوم',
        value: store.money(totalWages),
        icon: Icons.payments,
        color: DortmunColors.green,
        subtitle: 'يوميات + سهرات',
      ),
      StatCard(
        label: 'إجمالي السلف',
        value: store.money(totalAdvances),
        icon: Icons.account_balance_wallet_outlined,
        color: DortmunColors.amberDark,
        subtitle: 'اتصرفت في اليوم ده',
      ),
      StatCard(
        label: 'إجمالي الخصومات',
        value: store.money(totalDeductions),
        icon: Icons.trending_down,
        color: DortmunColors.rose,
        subtitle: 'خصومات اليوم',
      ),
      StatCard(
        label: 'صافي اليوم للعمال',
        value: store.money(dayNet),
        icon: Icons.savings_outlined,
        color: dayNet < 0 ? DortmunColors.rose : DortmunColors.teal,
        subtitle: 'أجور − سلف − خصومات',
      ),
      StatCard(
        label: 'مستحق الشركة',
        value: store.money(totalCompany),
        icon: Icons.business_outlined,
        color: DortmunColors.sky,
        subtitle: 'حساب الشركة عن اليوم',
      ),
      StatCard(
        label: 'مكسب اليوم',
        value: store.money(dayProfit),
        icon: Icons.trending_up,
        color: dayProfit < 0 ? DortmunColors.rose : DortmunColors.emerald,
        subtitle: 'مستحق − أجور − مصاريف',
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.22,
      children: cards,
    );
  }

  // ── صفوف الأقسام ──────────────────────────────────────────────────
  Widget _personCard({
    required _Person p,
    required String subtitle,
    required String trailing,
    required Color trailingColor,
    Widget? pill,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: p.worker == null ? null : () => _openWorker(p),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              NameAvatar(p.name, radius: 23),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (p.role.isNotEmpty) ...[
                          const SizedBox(width: 7),
                          StatusPill(p.role, DortmunColors.blue),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    trailing,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      color: trailingColor,
                    ),
                  ),
                  if (pill != null) ...[const SizedBox(height: 4), pill],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _projectsText(_Person p) =>
      p.projects.isEmpty ? '' : ' · ${p.projects.join('، ')}';

  Widget _workedRow(_Person p) {
    final breakdown = p.night
        ? 'يومية ${store.money(p.dayWage)} + سهرة ${store.money(p.nightWage)}'
        : 'يومية ${store.money(p.dayWage)}';
    return _personCard(
      p: p,
      subtitle: '$breakdown${_projectsText(p)}',
      trailing: store.money(p.wage),
      trailingColor: DortmunColors.green,
      pill: p.night
          ? const StatusPill(
              'اشتغل وسهر',
              DortmunColors.violet,
              icon: Icons.nightlight_round,
            )
          : const StatusPill(
              'نهارية',
              DortmunColors.blue,
              icon: Icons.wb_sunny_outlined,
            ),
    );
  }

  Widget _nightRow(_Person p) {
    return _personCard(
      p: p,
      subtitle:
          'سهرة ${store.money(p.nightWage)}${p.worked ? ' · وكمان اشتغل نهارية ${store.money(p.dayWage)}' : ' · سهرة بس من غير نهارية'}${_projectsText(p)}',
      trailing: store.money(p.nightWage),
      trailingColor: DortmunColors.violet,
      pill: const StatusPill(
        'سهرة',
        DortmunColors.violet,
        icon: Icons.bedtime_outlined,
      ),
    );
  }

  Widget _advanceRow(Rec a) {
    final p = _personOf(a);
    final reason = strOf(a, 'reason').trim();
    final from = custodianLabel(strOf(a, 'fundedBy'), strOf(a, 'fundedByName'));
    final paidFrom = switch (strOf(a, 'paidFrom')) {
      'vodafone' => 'فودافون كاش',
      'pocket' => 'من الجيب',
      _ => '',
    };
    final parts = [
      if (reason.isNotEmpty) reason,
      'من حساب $from',
      if (paidFrom.isNotEmpty) paidFrom,
    ];
    return _personCard(
      p: p,
      subtitle: parts.join(' · '),
      trailing: store.money(numOf(a, 'amount')),
      trailingColor: DortmunColors.amberDark,
      pill: const StatusPill(
        'سلفة',
        DortmunColors.amberDark,
        icon: Icons.payments_outlined,
      ),
    );
  }

  Widget _deductionRow(Rec d) {
    final p = _personOf(d);
    final reason = strOf(d, 'reason').trim();
    final notes = strOf(d, 'notes').trim();
    final parts = [
      _deductionModeLabel(strOf(d, 'mode')),
      if (reason.isNotEmpty) reason,
      if (notes.isNotEmpty) notes,
    ];
    return _personCard(
      p: p,
      subtitle: parts.join(' · '),
      trailing: '− ${store.money(numOf(d, 'amount'))}',
      trailingColor: DortmunColors.rose,
      pill: const StatusPill(
        'خصم',
        DortmunColors.rose,
        icon: Icons.remove_circle_outline,
      ),
    );
  }

  _Person _personOf(Rec r) {
    final p = _Person(intOf(r, 'workerId'));
    p.worker = store.byId('workers', p.workerId);
    if (p.worker != null) {
      p.name = strOf(p.worker!, 'name');
      p.role = strOf(p.worker!, 'role');
    }
    return p;
  }

  Widget _expenseRow(Rec e) {
    final category = strOf(e, 'category').trim();
    final note = strOf(e, 'note').trim();
    final project = store.projectName(intOf(e, 'projectId'));
    final from = custodianLabel(strOf(e, 'paidBy'), strOf(e, 'paidByName'));
    final parts = [
      if (note.isNotEmpty) note,
      if (project != '—') project,
      'من حساب $from',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: DortmunColors.teal.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                color: DortmunColors.teal,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.isEmpty ? 'مصروف' : category,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    parts.join(' · '),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              store.money(numOf(e, 'amount')),
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
                color: DortmunColors.teal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, double value, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(Icons.functions, size: 19, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
          Text(
            store.money(value),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ── جدول ملخص كل واحد ─────────────────────────────────────────────
  Widget _summaryTable(
    List<_Person> summary, {
    required double totalWages,
    required double totalAdvances,
    required double totalDeductions,
    required double dayNet,
  }) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget cell(
      String text, {
      int flex = 2,
      Color? color,
      bool bold = false,
      TextAlign align = TextAlign.center,
    }) {
      return Expanded(
        flex: flex,
        child: Text(
          text,
          textAlign: align,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: color,
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          children: [
            Row(
              children: [
                cell(
                  'الاسم (ج.م)',
                  flex: 3,
                  color: muted,
                  bold: true,
                  align: TextAlign.start,
                ),
                cell('الأجر', color: DortmunColors.green, bold: true),
                cell('السلفة', color: DortmunColors.amberDark, bold: true),
                cell('الخصم', color: DortmunColors.rose, bold: true),
                cell('الصافي', color: DortmunColors.teal, bold: true),
              ],
            ),
            const Divider(height: 20),
            for (final p in summary)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: p.worker == null ? null : () => _openWorker(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Row(
                          children: [
                            NameAvatar(p.name, radius: 14),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      cell(store.number(p.wage)),
                      cell(
                        p.advances == 0 ? '—' : store.number(p.advances),
                        color: p.advances == 0
                            ? muted
                            : DortmunColors.amberDark,
                      ),
                      cell(
                        p.deductions == 0 ? '—' : store.number(p.deductions),
                        color: p.deductions == 0 ? muted : DortmunColors.rose,
                      ),
                      cell(
                        store.number(p.net),
                        bold: true,
                        color: p.net < 0
                            ? DortmunColors.rose
                            : DortmunColors.teal,
                      ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: DortmunColors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  cell('الإجمالي', flex: 3, bold: true, align: TextAlign.start),
                  cell(store.number(totalWages), bold: true),
                  cell(store.number(totalAdvances), bold: true),
                  cell(store.number(totalDeductions), bold: true),
                  cell(
                    store.number(dayNet),
                    bold: true,
                    color: dayNet < 0 ? DortmunColors.rose : DortmunColors.teal,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'الصافي = أجر اليوم − سلفة اليوم − خصم اليوم · دوس على أي اسم عشان تفتح صفحته',
              style: TextStyle(fontSize: 11.5, color: muted),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// حالة فاضية مدمجة لقسم واحد.
class _EmptyRow extends StatelessWidget {
  final String message;
  final IconData icon;
  const _EmptyRow(this.message, this.icon);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21, color: DortmunColors.amber),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
