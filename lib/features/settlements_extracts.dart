import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'details.dart';

/// قبض يوم ١٥ والتسويات.
class SettlementsPage extends StatefulWidget {
  final AppStore store;
  const SettlementsPage({super.key, required this.store});

  @override
  State<SettlementsPage> createState() => _SettlementsPageState();
}

class _SettlementsPageState extends State<SettlementsPage> {
  late String _from;
  late String _to;
  String _paidBy = 'mahmoud_ayman';
  String _paidByName = '';
  final _fee = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    final cycle = getPaydayCycleInfo(todayIso(),
        intOf(widget.store.settings, 'paydayDayOfMonth') == 0
            ? 15
            : intOf(widget.store.settings, 'paydayDayOfMonth'));
    _from = cycle.from;
    _to = cycle.to;
  }

  @override
  void dispose() {
    _fee.dispose();
    super.dispose();
  }

  SettlementCalc _calc(Rec worker) => calculateSettlement(
        worker: worker,
        from: _from,
        to: _to,
        attendances: widget.store.list('attendances'),
        advances: widget.store.list('advances'),
        extraCashes: widget.store.list('extraCashes'),
        extras: widget.store.list('extras'),
        deductions: widget.store.list('deductions'),
      );

  Future<void> _payWorker(Rec worker) async {
    final store = widget.store;
    final calc = _calc(worker);
    final fee = double.tryParse(toEnglishDigits(_fee.text)) ?? 0;
    final settlement = await store.addRecord('settlements', {
      'workerId': intOf(worker, 'id'),
      'from': _from,
      'to': _to,
      'days': calc.days,
      'nights': calc.nights,
      'grossWages': calc.grossWages,
      'advancesDeducted': calc.advancesDeducted,
      'deductionsDeducted': calc.deductionsDeducted,
      'netPaid': calc.netPaid,
      'date': todayIso(),
      'paidBy': _paidBy,
      'paidByName': _paidByName,
      'withdrawalFee': fee,
      'paidFrom': 'pocket',
      'notes': 'قبض دورة $_from إلى $_to',
    }, 'تسوية وقبض ${strOf(worker, 'name')} ${store.money(calc.netPaid)}');
    // قفل السلف والخصومات المخصومة بربطها بالتسوية
    for (final id in calc.unsettledAdvanceIds) {
      final adv = store.byId('advances', id);
      if (adv != null) {
        await store.updateRecord('advances',
            {...adv, 'settlementId': intOf(settlement, 'id')},
            'قفل سلفة في تسوية ${strOf(worker, 'name')}');
      }
    }
    for (final id in calc.unsettledDeductionIds) {
      final ded = store.byId('deductions', id);
      if (ded != null) {
        await store.updateRecord('deductions',
            {...ded, 'settlementId': intOf(settlement, 'id')},
            'قفل خصم في تسوية ${strOf(worker, 'name')}');
      }
    }
    if (mounted) {
      showSnack(context, 'اتصرف قبض ${strOf(worker, 'name')} واتقفلت سلفه وخصوماته ✓');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final workers =
            store.list('workers').where((w) => boolOf(w, 'active')).toList();
        final calcs = {for (final w in workers) intOf(w, 'id'): _calc(w)};
        final totalNet =
            calcs.values.fold<double>(0, (s, c) => s + c.netPaid);
        final history = [...store.list('settlements')]
          ..sort((a, b) => strOf(b, 'date').compareTo(strOf(a, 'date')));
        return Scaffold(
          appBar: AppBar(title: const Text('قبض يوم ١٥ والتسويات')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Row(
                children: [
                  Expanded(
                      child: DateField(
                          label: 'من تاريخ',
                          value: _from,
                          onChanged: (d) => setState(() => _from = d))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: DateField(
                          label: 'إلى تاريخ',
                          value: _to,
                          onChanged: (d) => setState(() => _to = d))),
                ],
              ),
              const SizedBox(height: 12),
              CustodianField(
                label: 'القبض اتصرف من حساب مين؟',
                value: _paidBy,
                customName: _paidByName,
                onChanged: (id, name) => setState(() {
                  _paidBy = id;
                  _paidByName = name;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _fee,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'مصاريف سحب القبض (ج.م)'),
              ),
              const SizedBox(height: 14),
              Card(
                color: DortmunColors.amber.withValues(alpha: 0.12),
                child: ListTile(
                  leading: const Icon(Icons.event_available_outlined,
                      color: DortmunColors.amberDark),
                  title: const Text('إجمالي الصافي المطلوب صرفه لكل العمال'),
                  trailing: MoneyText(store, totalNet,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w900)),
                ),
              ),
              const SectionTitle('كشف قبض الفترة', icon: Icons.groups_outlined),
              if (workers.isEmpty)
                const EmptyState('لا يوجد عمال نشطون بعد')
              else
                for (final w in workers) ...[
                  Builder(builder: (context) {
                    final c = calcs[intOf(w, 'id')]!;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => openRecordDetail(context, store, 'workers', w),
                                    child: Text(
                                        '${strOf(w, 'name')} — ${strOf(w, 'role')}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900)),
                                  ),
                                ),
                                MoneyText(store, c.netPaid,
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900,
                                        color: c.netPaid < 0
                                            ? DortmunColors.rose
                                            : DortmunColors.green)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                                'أيام ${store.number(c.days)} · سهرات ${store.number(c.nights)} · إجمالي أجر ${store.money(c.grossWages)} · سلف ${store.money(c.advancesDeducted)} · خصومات ${store.money(c.deductionsDeducted)}'),
                            const SizedBox(height: 10),
                            FilledButton.tonalIcon(
                              onPressed: () => _payWorker(w),
                              icon: const Icon(Icons.payments_outlined),
                              label: const Text('معاينة وصرف وقفل السلف'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                ],
              const SectionTitle('سجل التسويات المحفوظ',
                  icon: Icons.history_outlined),
              if (history.isEmpty)
                const EmptyState('لا توجد تسويات محفوظة بعد')
              else
                for (final s in history) ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.receipt_outlined),
                      title: Text(store.workerName(s['workerId'] is num
                          ? (s['workerId'] as num).toInt()
                          : null)),
                      subtitle: Text(
                          '${strOf(s, 'from')} إلى ${strOf(s, 'to')} · أيام ${store.number(numOf(s, 'days'))} · سهرات ${store.number(numOf(s, 'nights'))}'),
                      trailing: MoneyText(store, numOf(s, 'netPaid')),
                      onTap: () => openRecordDetail(context, store, 'settlements', s),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}

/// المستخلصات وبنودها.
class ExtractsPage extends StatefulWidget {
  final AppStore store;
  const ExtractsPage({super.key, required this.store});

  @override
  State<ExtractsPage> createState() => _ExtractsPageState();
}

class _ExtractsPageState extends State<ExtractsPage> {
  int? _selectedId;

  Future<void> _createExtract() async {
    final store = widget.store;
    if (store.list('projects').isEmpty) {
      showSnack(context, 'أضف مشروع الأول');
      return;
    }
    final project = store.list('projects').first;
    final number = store.list('extracts').length + 1;
    final cycle = getPaydayCycleInfo(todayIso());
    final extract = await store.addRecord('extracts', {
      'projectId': intOf(project, 'id'),
      'number': number,
      'from': cycle.from,
      'to': cycle.to,
      'receivedBy': 'mahmoud_ayman',
      'notes': '',
    }, 'إنشاء مستخلص #$number');
    // توليد بنود العمال من الحضور بأسعار الشركة
    for (final w in store.list('workers').where((w) => boolOf(w, 'active'))) {
      var calculated = 0.0;
      for (final a in store.list('attendances')) {
        if (intOf(a, 'workerId') != intOf(w, 'id')) continue;
        if (intOf(a, 'projectId') != intOf(project, 'id')) continue;
        if (!inRange(strOf(a, 'date'), cycle.from, cycle.to)) continue;
        if (numOf(a, 'dayWorked') != 0) {
          calculated += numOf(a, 'companyDayRateSnapshot') != 0
              ? numOf(a, 'companyDayRateSnapshot')
              : numOf(project, 'companyDayRate');
        }
        if (numOf(a, 'nightWorked') != 0) {
          calculated += numOf(a, 'companyNightRateSnapshot') != 0
              ? numOf(a, 'companyNightRateSnapshot')
              : numOf(project, 'companyNightRate');
        }
      }
      await store.addRecord('extractLines', {
        'extractId': intOf(extract, 'id'),
        'workerId': intOf(w, 'id'),
        'calculated': calculated,
        'claimed': calculated,
        'taxRate': 0,
        'taxAmount': 0,
        'collected': 0,
        'collectedDate': '',
        'method': 'تحويل',
        'checkId': null,
        'collectedBy': 'mahmoud_ayman',
        'status': 'لم يُحصّل',
        'notes': '',
      }, 'بند مستخلص ${strOf(w, 'name')}');
    }
    setState(() => _selectedId = intOf(extract, 'id'));
    if (mounted) showSnack(context, 'اتولد المستخلص وبنود العمال ✓');
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final extracts = store.list('extracts');
        final selected = _selectedId == null
            ? (extracts.isEmpty ? null : extracts.last)
            : store.byId('extracts', _selectedId);
        final lines = selected == null
            ? <Rec>[]
            : store
                .list('extractLines')
                .where((l) => intOf(l, 'extractId') == intOf(selected, 'id'))
                .toList();
        final totals = calculateExtractTotals(lines);
        return Scaffold(
          appBar: AppBar(title: const Text('المستخلصات')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _createExtract,
            icon: const Icon(Icons.add),
            label: const Text('مستخلص جديد'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (extracts.isEmpty)
                const EmptyState(
                    'لا توجد مستخلصات بعد — أنشئ أول مستخلص وسيتولد من الحضور بأسعار الشركة')
              else ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final e in extracts)
                      ChoiceChip(
                        label: Text('مستخلص #${store.number(numOf(e, 'number'))}'),
                        selected: selected != null &&
                            intOf(e, 'id') == intOf(selected, 'id'),
                        onSelected: (_) =>
                            setState(() => _selectedId = intOf(e, 'id')),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonalIcon(
                    onPressed: selected == null ? null : () => openRecordDetail(context, store, 'extracts', selected),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('تفاصيل المستخلص'),
                  ),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    StatCard(label: 'إجمالي المحسوب', value: store.money(totals.calculated), icon: Icons.calculate_outlined, color: DortmunColors.blue),
                    StatCard(label: 'إجمالي المطالب', value: store.money(totals.claimed), icon: Icons.request_quote_outlined, color: DortmunColors.amberDark),
                    StatCard(label: 'الصافي المستحق', value: store.money(totals.netDue), icon: Icons.account_balance_wallet_outlined, color: DortmunColors.green),
                    StatCard(label: 'إجمالي الضرائب', value: store.money(totals.taxAmount), icon: Icons.percent_outlined, color: DortmunColors.rose),
                    StatCard(label: 'إجمالي المحصّل', value: store.money(totals.collected), icon: Icons.south_west, color: DortmunColors.green),
                    StatCard(label: 'إجمالي المتبقي', value: store.money(totals.remaining), icon: Icons.hourglass_bottom_outlined, color: DortmunColors.violet),
                  ],
                ),
                const SectionTitle('بنود العمال', icon: Icons.groups_outlined),
                if (lines.isEmpty)
                  const EmptyState('لا توجد بنود في المستخلص ده')
                else
                  for (final l in lines) ...[
                    Builder(builder: (context) {
                      final m = calculateExtractLineMetrics(l);
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                              child: Text(store
                                  .workerName(intOf(l, 'workerId'))
                                  .characters
                                  .first)),
                          title: Text(store.workerName(intOf(l, 'workerId')),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(
                              'محسوب ${store.money(numOf(l, 'calculated'))} · مطالب ${store.money(numOf(l, 'claimed'))} · ضريبة ${store.money(m.taxAmount)} · محصّل ${store.money(numOf(l, 'collected'))} · ${m.status}'),
                          trailing: MoneyText(store, m.remaining),
                          onTap: () => _editLine(l),
                        ),
                      );
                    }),
                    const SizedBox(height: 10),
                  ],
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _editLine(Rec line) async {
    final store = widget.store;
    final claimed = TextEditingController(text: '${numOf(line, 'claimed')}');
    final tax = TextEditingController(text: '${numOf(line, 'taxRate')}');
    final collected =
        TextEditingController(text: '${numOf(line, 'collected')}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('بند ${store.workerName(intOf(line, 'workerId'))}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: claimed, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المطالب من الشركة (ج.م)')),
            const SizedBox(height: 10),
            TextField(controller: tax, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'نسبة الضريبة %')),
            const SizedBox(height: 10),
            TextField(controller: collected, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المحصّل (ج.م)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true) {
      final updated = {
        ...line,
        'claimed': double.tryParse(toEnglishDigits(claimed.text)) ?? 0,
        'taxRate': double.tryParse(toEnglishDigits(tax.text)) ?? 0,
        'collected': double.tryParse(toEnglishDigits(collected.text)) ?? 0,
        'collectedDate': todayIso(),
      };
      final m = calculateExtractLineMetrics(updated);
      updated['taxAmount'] = m.taxAmount;
      updated['status'] = m.status;
      await store.updateRecord('extractLines', updated,
          'تحديث بند مستخلص ${store.workerName(intOf(line, 'workerId'))}');
    }
  }
}
