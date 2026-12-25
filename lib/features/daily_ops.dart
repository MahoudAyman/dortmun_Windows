import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/entity_form.dart';
import 'details.dart';
import 'specs.dart';

class _Stage {
  bool day = false;
  bool night = false;
  int? projectId;
  Rec? existingAtt;
  Rec? existingAdvance;
  final advanceCtrl = TextEditingController();
  bool dirty = false;
}

/// تشغيل اليوم — نفس صفحة الصورة بكل مميزاتها وأكثر:
/// حضور/سهرة/مشروع داخلي/سلفة لكل عامل، تحديد الكل، حفظ ومزامنة، تصدير إكسيل.
class DailyOpsPage extends StatefulWidget {
  final AppStore store;
  const DailyOpsPage({super.key, required this.store});

  @override
  State<DailyOpsPage> createState() => _DailyOpsPageState();
}

class _DailyOpsPageState extends State<DailyOpsPage> {
  String _date = todayIso();
  int? _mainProjectId;
  String _query = '';
  String _filter = 'all'; // all | worked | absent | advance
  String _fundedBy = 'mahmoud_ayman';
  String _fundedByName = '';
  String _paidFrom = 'pocket';
  final Map<int, _Stage> _stages = {};
  bool _saving = false;

  AppStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final s in _stages.values) {
      s.advanceCtrl.dispose();
    }
    super.dispose();
  }

  void _load() {
    for (final s in _stages.values) {
      s.advanceCtrl.dispose();
    }
    _stages.clear();
    for (final w in store.list('workers')) {
      final wid = intOf(w, 'id');
      final st = _Stage();
      for (final a in store.list('attendances')) {
        if (intOf(a, 'workerId') == wid && strOf(a, 'date') == _date) {
          st.existingAtt = a;
          st.day = numOf(a, 'dayWorked') != 0;
          st.night = numOf(a, 'nightWorked') != 0;
          st.projectId = intOf(a, 'projectId') == 0 ? null : intOf(a, 'projectId');
          break;
        }
      }
      for (final a in store.list('advances')) {
        if (intOf(a, 'workerId') == wid && strOf(a, 'date') == _date) {
          st.existingAdvance = a;
          st.advanceCtrl.text = numOf(a, 'amount').toStringAsFixed(0);
          break;
        }
      }
      st.projectId ??= _mainProjectId;
      _stages[wid] = st;
    }
  }

  List<Rec> get _workers =>
      store.list('workers').where((w) => boolOf(w, 'active')).toList();

  double _advanceOf(_Stage st) =>
      double.tryParse(toEnglishDigits(st.advanceCtrl.text.trim())) ?? 0;

  bool get _anyDirty => _stages.values.any((s) => s.dirty);

  Future<void> _saveDay() async {
    if (_saving) return;
    setState(() => _saving = true);
    var changes = 0;
    try {
      for (final w in _workers) {
        final wid = intOf(w, 'id');
        final st = _stages[wid];
        if (st == null || !st.dirty) continue;
        final projectId = st.projectId ?? _mainProjectId;
        final project = projectId == null ? null : store.byId('projects', projectId);
        if (st.day || st.night || st.existingAtt != null) {
          final rec = {
            ...?st.existingAtt,
            'date': _date,
            'workerId': wid,
            'projectId': projectId ?? 0,
            'dayWorked': st.day ? 1 : 0,
            'nightWorked': st.night ? 1 : 0,
            'workerDayRateSnapshot': st.existingAtt != null
                ? numOf(st.existingAtt!, 'workerDayRateSnapshot')
                : numOf(w, 'workerDayRate'),
            'workerNightRateSnapshot': st.existingAtt != null
                ? numOf(st.existingAtt!, 'workerNightRateSnapshot')
                : numOf(w, 'workerNightRate'),
            'companyDayRateSnapshot': project == null ? 0 : numOf(project, 'companyDayRate'),
            'companyNightRateSnapshot': project == null ? 0 : numOf(project, 'companyNightRate'),
            'note': st.existingAtt == null ? '' : strOf(st.existingAtt!, 'note'),
          };
          if (st.existingAtt == null) {
            st.existingAtt = await store.addRecord('attendances', rec,
                'حضور ${strOf(w, 'name')} يوم $_date');
          } else {
            await store.updateRecord('attendances', rec,
                'تعديل حضور ${strOf(w, 'name')} يوم $_date');
            st.existingAtt = rec;
          }
          changes++;
        }
        final adv = _advanceOf(st);
        if (adv > 0 && (st.day || st.night)) {
          if (st.existingAdvance == null) {
            st.existingAdvance = await store.addRecord('advances', {
              'date': _date,
              'workerId': wid,
              'amount': adv,
              'reason': 'سلفة يوم $_date',
              'settlementId': null,
              'projectId': projectId,
              'fundedBy': _fundedBy,
              'fundedByName': _fundedByName,
              'paidFrom': _paidFrom,
              'withdrawalFee': 0,
              'notes': 'مسجلة من تشغيل اليوم',
            }, 'سلفة ${store.money(adv)} لـ ${strOf(w, 'name')}');
            changes++;
          } else if (numOf(st.existingAdvance!, 'amount') != adv) {
            final rec = {...st.existingAdvance!, 'amount': adv};
            await store.updateRecord('advances', rec,
                'تعديل سلفة ${strOf(w, 'name')} يوم $_date');
            st.existingAdvance = rec;
            changes++;
          }
        }
        st.dirty = false;
      }
      final ok = await store.pushToCloud('حفظ تشغيل يوم $_date');
      if (mounted) {
        showSnack(context,
            changes == 0
                ? 'لا توجد تغييرات للحفظ'
                : ok
                    ? 'اتحفظ اليوم ($changes حركة) واتزامن مع الخادم ✓'
                    : 'اتحفظ محلياً وهيتزامن لما النت يرجع');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'صباح الخير';
    if (h < 18) return 'نهارك سعيد';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final workers = _workers;
        // عمال جدد ظهروا بعد المزامنة
        for (final w in workers) {
          _stages.putIfAbsent(intOf(w, 'id'), () => _Stage()..projectId = _mainProjectId);
        }
        final worked = workers.where((w) => _stages[intOf(w, 'id')]?.day == true).length;
        final nights = workers.where((w) => _stages[intOf(w, 'id')]?.night == true).length;
        final absent = workers.length - workers.where((w) {
          final s = _stages[intOf(w, 'id')];
          return s != null && (s.day || s.night);
        }).length;
        final advTotal = workers.fold<double>(
            0, (s, w) => s + _advanceOf(_stages[intOf(w, 'id')] ?? _Stage()));
        final wages = workers.fold<double>(0, (s, w) {
          final st = _stages[intOf(w, 'id')];
          if (st == null) return s;
          return s + (st.day ? numOf(w, 'workerDayRate') : 0) + (st.night ? numOf(w, 'workerNightRate') : 0);
        });
        final headcount = store.list('dailyHeadcounts').where((h) => strOf(h, 'date') == _date);
        final expected = headcount.fold<double>(0, (s, h) => s + numOf(h, 'expectedDayCount'));

        var visible = workers;
        if (_query.isNotEmpty) {
          visible = visible.where((w) => strOf(w, 'name').contains(_query) || strOf(w, 'role').contains(_query)).toList();
        }
        visible = visible.where((w) {
          final s = _stages[intOf(w, 'id')];
          return switch (_filter) {
            'worked' => s != null && (s.day || s.night),
            'absent' => s == null || (!s.day && !s.night),
            'advance' => s != null && _advanceOf(s) > 0,
            _ => true,
          };
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('تشغيل اليوم'),
            actions: [
              IconButton(
                tooltip: 'تصدير تقرير اليوم Excel',
                icon: const Icon(Icons.download_outlined),
                onPressed: () async {
                  await shareXlsx(buildDayReport(store, _date, projectId: _mainProjectId),
                      'كشف_اليوم_$_date.xlsx');
                },
              ),
              IconButton(
                tooltip: 'تصدير كل البيانات Excel',
                icon: const Icon(Icons.folder_outlined),
                onPressed: () async {
                  await shareXlsx(buildFullWorkbook(store), fullWorkbookFilename());
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: [
              // ترويسة الصورة: تحية + مشروع أساسي + تاريخ
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: DortmunColors.heroGradient,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [BoxShadow(color: DortmunColors.blue.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 12))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('👷', style: TextStyle(fontSize: 26)),
                    const SizedBox(width: 8),
                    Text(_greeting,
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    const Spacer(),
                    SyncChip(store, onDark: true),
                  ]),
                  const SizedBox(height: 4),
                  const Text('سجّل الحضور والسهرات والسلف لكل مشروع داخلي.',
                      style: TextStyle(color: Color(0xFFDBEAFE))),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int?>(
                            value: _mainProjectId,
                            isExpanded: true,
                            hint: const Text('المشروع الأساسي'),
                            items: [
                              const DropdownMenuItem<int?>(value: null, child: Text('المشروع الأساسي')),
                              for (final p in store.list('projects'))
                                DropdownMenuItem<int?>(value: intOf(p, 'id'), child: Text(strOf(p, 'name'))),
                            ],
                            onChanged: (v) => setState(() {
                              _mainProjectId = v;
                              for (final s in _stages.values) {
                                if (!s.dirty) s.projectId = v;
                              }
                            }),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: () async {
                        final d = await pickDate(context, _date);
                        if (d != null && d != _date) {
                          setState(() {
                            _date = d;
                            _load();
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle),
                        child: const Icon(Icons.calendar_month, color: Colors.white),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    IconButton(
                      tooltip: 'اليوم اللي قبله',
                      icon: const Icon(Icons.chevron_right, color: Colors.white),
                      onPressed: () => setState(() {
                        _date = _shiftDate(_date, -1);
                        _load();
                      }),
                    ),
                    Expanded(child: Text('التاريخ: $_date',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16))),
                    IconButton(
                      tooltip: 'اليوم اللي بعده',
                      icon: const Icon(Icons.chevron_left, color: Colors.white),
                      onPressed: () => setState(() {
                        _date = _shiftDate(_date, 1);
                        _load();
                      }),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: 14),
              // عدّادات الصورة الأربعة
              Row(children: [
                _counter(Icons.groups, DortmunColors.green, store.number(worked), 'اشتغلوا'),
                const SizedBox(width: 10),
                _counter(Icons.nightlight_round, DortmunColors.violet, store.number(nights), 'سهرة'),
                const SizedBox(width: 10),
                _counter(Icons.person_off, DortmunColors.rose, store.number(absent), 'غياب'),
                const SizedBox(width: 10),
                _counter(Icons.payments, DortmunColors.amberDark, store.money(advTotal), 'السلف'),
              ]),
              if (expected > 0) ...[
                const SizedBox(height: 12),
                Card(child: ListTile(
                  leading: const Icon(Icons.groups_outlined, color: DortmunColors.blue),
                  title: Text('العدد الإجباري: ${store.number(expected)} — المسجل فعلياً ${store.number(worked)}'),
                  subtitle: Text(worked == expected ? 'نفس العدد ✓' : 'الفرق ${store.number(worked - expected)}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => EntityFormPage(store: store, spec: headcountsSpec()))),
                    child: const Text('العدد الإجباري'),
                  ),
                )),
              ],
              // قائمة العمال + تحديد الكل / إلغاء
              Card(
                margin: const EdgeInsets.only(top: 14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(children: [
                    const Expanded(child: Text('قائمة العمال',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
                    TextButton(
                      onPressed: () => setState(() {
                        for (final w in workers) {
                          final s = _stages[intOf(w, 'id')]!;
                          if (!s.day) { s.day = true; s.dirty = true; }
                        }
                      }),
                      child: const Text('تحديد الكل'),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        for (final s in _stages.values) {
                          if (s.day || s.night) { s.day = false; s.night = false; s.dirty = true; }
                        }
                      }),
                      child: const Text('إلغاء'),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(hintText: 'ابحث عن عامل…', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (key, label) in [('all', 'الكل'), ('worked', 'اشتغلوا'), ('absent', 'غياب'), ('advance', 'معاهم سلفة')]) ...[
                    ChoiceChip(label: Text(label), selected: _filter == key,
                        onSelected: (_) => setState(() => _filter = key)),
                    const SizedBox(width: 8),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              if (store.list('projects').isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(16),
                    child: Text('أضف مشروعًا أساسيًا أو مشروعًا داخليًا من قسم المشاريع أولاً.'))),
              if (workers.isEmpty)
                const EmptyState('لا يوجد عمال نشطون بعد — أضف العمال أولاً من قسم العمال')
              else if (visible.isEmpty)
                const EmptyState('لا يوجد عمال مطابقين للبحث أو الفلتر')
              else
                for (final w in visible) ...[
                  _workerCard(w),
                  const SizedBox(height: 12),
                ],
              // ملخص اليوم
              Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                DetailRow('أجور اليوم (عمال)', store.money(wages), icon: Icons.payments_outlined),
                DetailRow('سلف اليوم', store.money(advTotal), icon: Icons.account_balance_wallet_outlined),
                DetailRow('صافي باقي للعمال عن اليوم', store.money(wages - advTotal),
                    icon: Icons.savings_outlined, valueColor: DortmunColors.green),
              ]))),
              const SizedBox(height: 14),
              CustodianField(
                label: 'السلف اتصرفت من حساب مين؟',
                value: _fundedBy, customName: _fundedByName,
                onChanged: (id, name) => setState(() { _fundedBy = id; _fundedByName = name; }),
              ),
              const SizedBox(height: 10),
              PaidFromField(value: _paidFrom, onChanged: (v) => setState(() => _paidFrom = v)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _saveDay,
                icon: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_upload_outlined),
                label: Text(_anyDirty ? 'حفظ اليوم ومزامنته' : 'حفظ اليوم ومزامنته (لا تغييرات)'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  backgroundColor: _anyDirty ? DortmunColors.blueDeep : null,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await shareXlsx(buildDayReport(store, _date, projectId: _mainProjectId),
                      'كشف_اليوم_$_date.xlsx');
                },
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('تصدير تقرير اليوم Excel'),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15)),
              ),
            ],
          ),
        );
      },
    );
  }

  String _shiftDate(String iso, int days) {
    final d = DateTime.parse(iso).add(Duration(days: days));
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Widget _counter(IconData icon, Color color, String value, String label) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown,
                child: Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
            Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }

  Widget _workerCard(Rec w) {
    final wid = intOf(w, 'id');
    final st = _stages[wid]!;
    final present = st.day || st.night;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            InkWell(
              onTap: () => openRecordDetail(context, store, 'workers', w),
              borderRadius: BorderRadius.circular(999),
              child: NameAvatar(strOf(w, 'name'), radius: 24),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: InkWell(
                onTap: () => openRecordDetail(context, store, 'workers', w),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(strOf(w, 'name'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900)),
                  Text('${strOf(w, 'role')} · أجر ${store.number(numOf(w, 'workerDayRate'))} · سهرة ${store.number(numOf(w, 'workerNightRate'))}',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
                ]),
              ),
            ),
            StatusPill(
              present ? (st.day && st.night ? 'يومية + سهرة' : st.day ? 'حاضر' : 'سهرة بس') : 'غير حاضر',
              present ? DortmunColors.green : DortmunColors.rose,
              icon: present ? Icons.check_circle : Icons.person_off,
            ),
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: st.projectId,
            decoration: const InputDecoration(labelText: 'المشروع الداخلي', isDense: true),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('المشروع الداخلي')),
              for (final p in store.list('projects'))
                DropdownMenuItem<int?>(value: intOf(p, 'id'), child: Text(strOf(p, 'name'))),
            ],
            onChanged: (v) => setState(() { st.projectId = v; st.dirty = true; }),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _toggleButton(
              label: 'اشتغل اليوم', icon: Icons.wb_sunny_outlined, selected: st.day,
              color: DortmunColors.amberDark,
              onTap: () => setState(() { st.day = !st.day; st.dirty = true; }),
            )),
            const SizedBox(width: 10),
            Expanded(child: _toggleButton(
              label: 'سهرة', icon: Icons.nightlight_outlined, selected: st.night,
              color: DortmunColors.violet,
              onTap: () => setState(() { st.night = !st.night; st.dirty = true; }),
            )),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: st.advanceCtrl,
            enabled: present,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              hintText: present ? 'سلفة اليوم (ج.م)' : 'سجّل الحضور لتفعيل السلفة',
              prefixIcon: const Icon(Icons.payments_outlined),
              isDense: true,
            ),
            onChanged: (_) => setState(() => st.dirty = true),
          ),
          if (present) ...[
            const SizedBox(height: 8),
            Text(
              'أجر اليوم ${store.money((st.day ? numOf(w, 'workerDayRate') : 0) + (st.night ? numOf(w, 'workerNightRate') : 0))}'
              '${_advanceOf(st) > 0 ? ' · سلفة ${store.money(_advanceOf(st))} · صافي اليوم ${store.money((st.day ? numOf(w, 'workerDayRate') : 0) + (st.night ? numOf(w, 'workerNightRate') : 0) - _advanceOf(st))}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w800, color: DortmunColors.green),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _toggleButton({required String label, required IconData icon, required bool selected,
      required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          gradient: selected ? LinearGradient(colors: [color, color.withValues(alpha: 0.75)]) : null,
          color: selected ? null : Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? color : Theme.of(context).dividerColor),
          boxShadow: selected
              ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 5))]
              : null,
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: selected ? Colors.white : color, size: 20),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(
              color: selected ? Colors.white : null, fontWeight: FontWeight.w900)),
          if (selected) ...[
            const SizedBox(width: 6),
            const Icon(Icons.check_circle, color: Colors.white, size: 18),
          ],
        ]),
      ),
    );
  }
}
