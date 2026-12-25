import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/entity_form.dart';
import 'details.dart';
import 'specs.dart';

/// الحضور اليومي: تبديل يومية/سهرة لكل عامل + العدد الإجباري.
class AttendancePage extends StatefulWidget {
  final AppStore store;
  const AttendancePage({super.key, required this.store});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  String _date = todayIso();
  int? _projectId;

  Rec? _attFor(int workerId) {
    for (final a in widget.store.list('attendances')) {
      if (intOf(a, 'workerId') == workerId &&
          strOf(a, 'date') == _date &&
          (_projectId == null || intOf(a, 'projectId') == _projectId)) {
        return a;
      }
    }
    return null;
  }

  Future<void> _toggle(Rec worker, {required bool night}) async {
    final store = widget.store;
    final project = _projectId == null
        ? (store.list('projects').isEmpty
            ? null
            : store.list('projects').first)
        : store.byId('projects', _projectId);
    final existing = _attFor(intOf(worker, 'id'));
    if (existing == null) {
      await store.addRecord('attendances', {
        'date': _date,
        'workerId': intOf(worker, 'id'),
        'projectId': project == null ? 0 : intOf(project, 'id'),
        'dayWorked': night ? 0 : 1,
        'nightWorked': night ? 1 : 0,
        'workerDayRateSnapshot': numOf(worker, 'workerDayRate'),
        'workerNightRateSnapshot': numOf(worker, 'workerNightRate'),
        'companyDayRateSnapshot':
            project == null ? 0 : numOf(project, 'companyDayRate'),
        'companyNightRateSnapshot':
            project == null ? 0 : numOf(project, 'companyNightRate'),
        'note': '',
      }, 'تسجيل حضور ${strOf(worker, 'name')} يوم $_date');
    } else {
      final updated = {...existing};
      if (night) {
        updated['nightWorked'] = numOf(existing, 'nightWorked') != 0 ? 0 : 1;
      } else {
        updated['dayWorked'] = numOf(existing, 'dayWorked') != 0 ? 0 : 1;
      }
      await store.updateRecord('attendances', updated,
          'تعديل حضور ${strOf(worker, 'name')} يوم $_date');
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
        final headcount = store.list('dailyHeadcounts').where(
            (h) => strOf(h, 'date') == _date).toList();
        final expectedDay = headcount.fold<double>(
            0, (s, h) => s + numOf(h, 'expectedDayCount'));
        final actualDay = workers
            .where((w) =>
                numOf(_attFor(intOf(w, 'id')) ?? {}, 'dayWorked') != 0)
            .length;
        return Scaffold(
          appBar: AppBar(title: const Text('الحضور واليوميات')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Row(
                children: [
                  Expanded(
                    child: DateField(
                      label: 'اليوم',
                      value: _date,
                      onChanged: (d) => setState(() => _date = d),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _projectId,
                      decoration:
                          const InputDecoration(labelText: 'المشروع للتسجيل'),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('المشروع الرئيسي')),
                        ...store.list('projects').map((p) =>
                            DropdownMenuItem<int?>(
                                value: intOf(p, 'id'),
                                child: Text(strOf(p, 'name')))),
                      ],
                      onChanged: (v) => setState(() => _projectId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.groups_outlined,
                      color: DortmunColors.amberDark),
                  title: Text(
                      'المسجل فعلياً بالأسماء: ${store.number(actualDay)} يومية'),
                  subtitle: Text(expectedDay > 0
                      ? 'العدد الإجباري: ${store.number(expectedDay)} — ${actualDay == expectedDay ? 'نفس العدد ✓' : 'الفرق ${store.number(actualDay - expectedDay)}'}'
                      : 'لسه ما سجلتش العدد اليومي الإجباري لليوم ده'),
                  trailing: FilledButton.tonal(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EntityFormPage(
                            store: store, spec: headcountsSpec()),
                      ),
                    ),
                    child: const Text('العدد الإجباري'),
                  ),
                ),
              ),
              const SectionTitle('العمال — دوس يومية / سهرة',
                  icon: Icons.how_to_reg_outlined),
              if (workers.isEmpty)
                const EmptyState('لا يوجد عمال نشطون بعد — أضف العمال أولاً')
              else
                for (final w in workers) ...[
                  Builder(builder: (context) {
                    final att = _attFor(intOf(w, 'id'));
                    final day = att != null && numOf(att, 'dayWorked') != 0;
                    final night =
                        att != null && numOf(att, 'nightWorked') != 0;
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                            child: Text(strOf(w, 'name').characters.first)),
                        title: Text(strOf(w, 'name'),
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                            '${strOf(w, 'role')} · يومية ${store.money(numOf(w, 'workerDayRate'))}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilterChip(
                              label: const Text('يومية'),
                              selected: day,
                              onSelected: (_) => _toggle(w, night: false),
                            ),
                            const SizedBox(width: 6),
                            FilterChip(
                              label: const Text('سهرة'),
                              selected: night,
                              onSelected: (_) => _toggle(w, night: true),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}

/// الإضافة الجماعية: حضور وسلف وخصومات مجموعة دفعة واحدة.
class BulkPage extends StatefulWidget {
  final AppStore store;
  const BulkPage({super.key, required this.store});

  @override
  State<BulkPage> createState() => _BulkPageState();
}

class _BulkPageState extends State<BulkPage> {
  String _date = todayIso();
  int? _projectId;
  String _fundedBy = 'mahmoud_ayman';
  String _fundedByName = '';
  final Map<int, bool> _day = {};
  final Map<int, bool> _night = {};
  final Map<int, TextEditingController> _advance = {};

  @override
  void dispose() {
    for (final c in _advance.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAll() async {
    final store = widget.store;
    final project = _projectId == null
        ? (store.list('projects').isEmpty
            ? null
            : store.list('projects').first)
        : store.byId('projects', _projectId);
    var count = 0;
    for (final w in store.list('workers').where((w) => boolOf(w, 'active'))) {
      final wid = intOf(w, 'id');
      final day = _day[wid] ?? false;
      final night = _night[wid] ?? false;
      final adv =
          double.tryParse(toEnglishDigits(_advance[wid]?.text ?? '')) ?? 0;
      if (day || night) {
        final exists = store.list('attendances').any((a) =>
            intOf(a, 'workerId') == wid && strOf(a, 'date') == _date);
        if (!exists) {
          await store.addRecord('attendances', {
            'date': _date,
            'workerId': wid,
            'projectId': project == null ? 0 : intOf(project, 'id'),
            'dayWorked': day ? 1 : 0,
            'nightWorked': night ? 1 : 0,
            'workerDayRateSnapshot': numOf(w, 'workerDayRate'),
            'workerNightRateSnapshot': numOf(w, 'workerNightRate'),
            'companyDayRateSnapshot':
                project == null ? 0 : numOf(project, 'companyDayRate'),
            'companyNightRateSnapshot':
                project == null ? 0 : numOf(project, 'companyNightRate'),
            'note': '',
          }, 'حضور جماعي ${strOf(w, 'name')} $_date');
          count++;
        }
      }
      if (adv > 0) {
        await store.addRecord('advances', {
          'date': _date,
          'workerId': wid,
          'amount': adv,
          'reason': 'سلفة جماعية',
          'settlementId': null,
          'projectId': project == null ? null : intOf(project, 'id'),
          'fundedBy': _fundedBy,
          'fundedByName': _fundedByName,
          'paidFrom': 'pocket',
          'withdrawalFee': 0,
          'notes': '',
        }, 'سلفة ${store.money(adv)} لـ ${strOf(w, 'name')}');
        count++;
      }
    }
    if (mounted) {
      showSnack(context,
          count == 0 ? 'ما اخترتش حد — حدد يومية/سهرة أو سلفة الأول' : 'اتحفظت الدفعة ($count حركة) واتزامنت ✓');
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
        final selectedDay = _day.values.where((v) => v).length;
        final selectedNight = _night.values.where((v) => v).length;
        return Scaffold(
          appBar: AppBar(title: const Text('الإضافة الجماعية')),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: _saveAll,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                    'حفظ الكل دفعة واحدة — يوميات ${store.number(selectedDay)} · سهرات ${store.number(selectedNight)}'),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: DateField(
                        label: 'تاريخ التسجيل',
                        value: _date,
                        onChanged: (d) => setState(() => _date = d)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _projectId,
                      decoration: const InputDecoration(labelText: 'المشروع'),
                      items: [
                        const DropdownMenuItem<int?>(
                            value: null, child: Text('المشروع الرئيسي')),
                        ...store.list('projects').map((p) =>
                            DropdownMenuItem<int?>(
                                value: intOf(p, 'id'),
                                child: Text(strOf(p, 'name')))),
                      ],
                      onChanged: (v) => setState(() => _projectId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CustodianField(
                label: 'السلف اتصرفت من حساب مين؟',
                value: _fundedBy,
                customName: _fundedByName,
                onChanged: (id, name) => setState(() {
                  _fundedBy = id;
                  _fundedByName = name;
                }),
              ),
              const SectionTitle('العمال', icon: Icons.groups_outlined),
              if (workers.isEmpty)
                const EmptyState('لا يوجد عمال نشطون بعد')
              else
                for (final w in workers) ...[
                  Builder(builder: (context) {
                    final wid = intOf(w, 'id');
                    _advance.putIfAbsent(wid, () => TextEditingController());
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(strOf(w, 'name'),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800)),
                                  Text(
                                      '${strOf(w, 'role')} · ${store.money(numOf(w, 'workerDayRate'))}'),
                                ],
                              ),
                            ),
                            FilterChip(
                              label: const Text('يومية'),
                              selected: _day[wid] ?? false,
                              onSelected: (v) =>
                                  setState(() => _day[wid] = v),
                            ),
                            const SizedBox(width: 6),
                            FilterChip(
                              label: const Text('سهرة'),
                              selected: _night[wid] ?? false,
                              onSelected: (v) =>
                                  setState(() => _night[wid] = v),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 92,
                              child: TextField(
                                controller: _advance[wid],
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    hintText: 'سلفة (ج.م)', isDense: true),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}

/// حسابات الأمناء بالتفصيل.
class CustodiansPage extends StatelessWidget {
  final AppStore store;
  const CustodiansPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final balances = store.custodianBalances;
        return Scaffold(
          appBar: AppBar(title: const Text('حسابات الأمناء — مين معاه كام؟')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    AdaptiveEntityListPage(store: store, spec: transfersSpec()),
              ),
            ),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('تحويل / سحب جيب'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'كل أمين معاه فلوسه في جيبين: فودافون كاش والجيب (كاش). الفلوس بتوصل على فودافون، وسحب الجيب بينقلها لجيبه، والسلف والمصاريف بتتدفع من الجيب افتراضياً، وكل مصاريف السحب بتخرج من فودافون.'),
                ),
              ),
              const SizedBox(height: 14),
              for (final b in balances.all) ...[
                Card(
                  child: InkWell(
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => CustodianDetailPage(store: store, custodianId: b.custodian))),
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor:
                                  DortmunColors.amber.withValues(alpha: 0.2),
                              child: Text(b.name.characters.first,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(b.name,
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900)),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('الإجمالي معاه',
                                    style: TextStyle(fontSize: 12)),
                                MoneyText(store, b.balance,
                                    style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          children: [
                            Expanded(
                                child: _bucket(context, Icons.phone_android,
                                    'على فودافون كاش', store.money(b.vodafoneBalance),
                                    DortmunColors.blue)),
                            const SizedBox(width: 10),
                            Expanded(
                                child: _bucket(context, Icons.wallet_outlined,
                                    'في الجيب (كاش)', store.money(b.pocketBalance),
                                    DortmunColors.green)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                            'اللي وصله ${store.money(b.received)} · اللي صرفه ${store.money(b.paid)} · سلف ${store.money(b.advancesPaid)} · مصاريف سحب ${store.money(b.withdrawalFees)}'),
                      ],
                    ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _bucket(BuildContext context, IconData icon, String label,
      String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
          const SizedBox(height: 6),
          Text(value,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
