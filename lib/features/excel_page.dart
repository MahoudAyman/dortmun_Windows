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

/// إكسيل مباشر حقيقي: شيتات كل الأقسام، تحرير خلايا فوري مرتبط بالخادم،
/// إضافة صفوف، بحث، إجماليات، وتصدير XLSX للقسم أو لكل البيانات.
class LiveExcelPage extends StatefulWidget {
  final AppStore store;
  const LiveExcelPage({super.key, required this.store});

  @override
  State<LiveExcelPage> createState() => _LiveExcelPageState();
}

class _LiveExcelPageState extends State<LiveExcelPage> {
  String _sheet = 'workers';
  String _query = '';
  String _month = '';
  bool _sortAsc = false;
  // سطح المكتب: ترتيب بعمود، فلتر قيمة، hover وتحديد صف
  String? _sortColumnKey;
  bool _sortColumnAsc = true;
  String _filterValue = '';
  int? _hoverRow;
  int? _selectedRowId;

  AppStore get store => widget.store;
  SheetDef get def => sheetDefFor(_sheet);

  /// أول عمود اختيار في الشيت — بيتبني عليه فلتر القيم.
  SheetColumn? get _filterColumn => def.columns
      .where((c) => c.type == ColType.select && c.options.isNotEmpty)
      .firstOrNull;

  List<Rec> get _rows {
    var rows = [...store.list(_sheet)];
    final sortCol = _sortColumnKey == null
        ? null
        : def.columns.where((c) => c.key == _sortColumnKey).firstOrNull;
    if (sortCol != null) {
      rows.sort((a, b) {
        final va = cellRawValue(store, sortCol, a);
        final vb = cellRawValue(store, sortCol, b);
        final cmp = (va is num && vb is num)
            ? va.compareTo(vb)
            : cellDisplay(
                store,
                sortCol,
                a,
              ).compareTo(cellDisplay(store, sortCol, b));
        final byId = cmp != 0 ? cmp : intOf(a, 'id').compareTo(intOf(b, 'id'));
        return _sortColumnAsc ? byId : -byId;
      });
    } else {
      rows.sort((a, b) {
        final cmp = strOf(a, 'date').compareTo(strOf(b, 'date'));
        final byDate = cmp != 0
            ? cmp
            : intOf(a, 'id').compareTo(intOf(b, 'id'));
        return _sortAsc ? byDate : -byDate;
      });
    }
    final fc = _filterColumn;
    if (fc != null && _filterValue.isNotEmpty) {
      rows = rows
          .where((r) => cellRawValue(store, fc, r)?.toString() == _filterValue)
          .toList();
    }
    if (_month.isNotEmpty) {
      rows = rows.where((r) => strOf(r, 'date').startsWith(_month)).toList();
    }
    if (_query.isNotEmpty) {
      rows = rows
          .where(
            (r) => def.columns
                .map((c) => cellDisplay(store, c, r))
                .join(' ')
                .contains(_query),
          )
          .toList();
    }
    return rows;
  }

  Future<void> _editCell(Rec record, SheetColumn col) async {
    if (!col.editable) {
      showSnack(context, 'الخلية دي محسوبة تلقائياً — للقراءة فقط');
      return;
    }
    final current = record[col.key];
    Object? newValue;
    var cancelled = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final ctrl = TextEditingController(
          text: current == null ? '' : current.toString(),
        );
        Object? picked = current;
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            Widget editor;
            switch (col.type) {
              case ColType.select:
                editor = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final o in col.options)
                      ChoiceChip(
                        label: Text(
                          o == 'pocket'
                              ? 'من الجيب'
                              : o == 'vodafone'
                              ? 'فودافون كاش'
                              : o == 'transfer'
                              ? 'تحويل بين أمناء'
                              : o == 'pocket_withdrawal'
                              ? 'سحب جيب'
                              : o,
                        ),
                        selected: picked == o,
                        onSelected: (_) => setSheet(() => picked = o),
                      ),
                  ],
                );
              case ColType.boolean:
                editor = SwitchListTile(
                  title: Text(col.label),
                  value: picked == true,
                  onChanged: (v) => setSheet(() => picked = v),
                );
              case ColType.worker:
              case ColType.project:
              case ColType.check:
                final collection = col.type == ColType.worker
                    ? 'workers'
                    : col.type == ColType.project
                    ? 'projects'
                    : 'checks';
                editor = DropdownButtonFormField<int?>(
                  initialValue: picked is num ? (picked as num).toInt() : null,
                  decoration: InputDecoration(labelText: col.label),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('بدون'),
                    ),
                    for (final r in store.list(collection))
                      DropdownMenuItem<int?>(
                        value: intOf(r, 'id'),
                        child: Text(
                          col.type == ColType.worker
                              ? strOf(r, 'name')
                              : col.type == ColType.project
                              ? strOf(r, 'name')
                              : 'شيك ${strOf(r, 'number')}',
                        ),
                      ),
                  ],
                  onChanged: (v) => picked = v,
                );
              case ColType.custodian:
                editor = CustodianField(
                  label: col.label,
                  value: picked?.toString() ?? 'mahmoud_ayman',
                  customName: col.nameKey == null
                      ? ''
                      : strOf(record, col.nameKey!),
                  onChanged: (id, name) {
                    picked = id;
                    if (col.nameKey != null) record[col.nameKey!] = name;
                  },
                );
              case ColType.date:
                editor = DateField(
                  label: col.label,
                  value: picked?.toString() ?? todayIso(),
                  onChanged: (d) => setSheet(() => picked = d),
                );
              default:
                editor = TextField(
                  controller: ctrl,
                  autofocus: true,
                  keyboardType:
                      col.type == ColType.number || col.type == ColType.money
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,
                  decoration: InputDecoration(labelText: col.label),
                );
            }
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تحرير خلية — ${col.label}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'التعديل بيتحفظ فوراً وبيتزامن مع الخادم والموقع.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 16),
                  editor,
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.check),
                          label: const Text('حفظ الخلية'),
                          onPressed: () {
                            if (col.type == ColType.number ||
                                col.type == ColType.money) {
                              newValue =
                                  double.tryParse(
                                    toEnglishDigits(ctrl.text.trim()),
                                  ) ??
                                  0;
                            } else if (col.type == ColType.text) {
                              newValue = ctrl.text.trim();
                            } else {
                              newValue = picked;
                            }
                            Navigator.pop(ctx);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () {
                          cancelled = true;
                          Navigator.pop(ctx);
                        },
                        child: const Text('إلغاء'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (cancelled || newValue == current) return;
    final updated = {...record, col.key: newValue};
    await store.updateRecord(
      _sheet,
      updated,
      'تعديل إكسيل مباشر: ${def.label} — ${col.label}',
    );
    if (mounted) showSnack(context, 'اتعدلت الخلية واتزامنت ✓');
  }

  Future<void> _addRow() async {
    final spec = specForCollection(_sheet);
    if (spec != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EntityFormPage(store: store, spec: spec),
        ),
      );
      return;
    }
    // أقسام بدون نموذج: صف افتراضي قابل للتحرير من الخلايا
    final defaults = <String, Rec>{
      'attendances': {
        'date': todayIso(),
        'workerId': store.list('workers').isEmpty
            ? 0
            : intOf(store.list('workers').first, 'id'),
        'projectId': store.list('projects').isEmpty
            ? 0
            : intOf(store.list('projects').first, 'id'),
        'dayWorked': 1,
        'nightWorked': 0,
        'workerDayRateSnapshot': 0,
        'workerNightRateSnapshot': 0,
        'companyDayRateSnapshot': 0,
        'companyNightRateSnapshot': 0,
        'note': '',
      },
      'settlements': {
        'date': todayIso(),
        'workerId': 0,
        'from': todayIso(),
        'to': todayIso(),
        'days': 0,
        'nights': 0,
        'grossWages': 0,
        'advancesDeducted': 0,
        'deductionsDeducted': 0,
        'netPaid': 0,
        'paidBy': 'mahmoud_ayman',
        'paidFrom': 'pocket',
        'withdrawalFee': 0,
        'notes': '',
      },
      'extracts': {
        'number': store.list('extracts').length + 1,
        'projectId': 0,
        'from': todayIso(),
        'to': todayIso(),
        'claimedAmount': 0,
        'paidAmount': 0,
        'receivedBy': 'mahmoud_ayman',
        'notes': '',
      },
      'extractLines': {
        'extractId': 0,
        'workerId': 0,
        'calculated': 0,
        'claimed': 0,
        'taxRate': 0,
        'collected': 0,
        'collectedBy': 'mahmoud_ayman',
        'notes': '',
      },
      'extraCashes': {
        'extraId': 0,
        'workerId': 0,
        'amount': 0,
        'days': 0,
        'paidCash': 0,
        'paidBy': 'mahmoud_ayman',
        'paidFrom': 'pocket',
        'withdrawalFee': 0,
        'notes': '',
      },
    };
    final rec = defaults[_sheet];
    if (rec == null) return;
    await store.addRecord(_sheet, rec, 'إضافة صف من إكسيل مباشر: ${def.label}');
    if (mounted) showSnack(context, 'اتضاف صف جديد — عدّل خلاياه بالضغط عليها');
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final rows = _rows;
        final defs = sheetDefs();
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Scaffold(
          appBar: AppBar(
            title: const Text('إكسيل مباشر'),
            actions: [
              IconButton(
                tooltip: 'تصدير هذا الشيت Excel',
                icon: const Icon(Icons.download_outlined),
                onPressed: () async {
                  await shareXlsx(
                    buildSheetWorkbook(store, _sheet, rows),
                    '${def.label}_${todayIso()}.xlsx',
                  );
                },
              ),
              IconButton(
                tooltip: 'تصدير كل البيانات Excel',
                icon: const Icon(Icons.folder_zip_outlined),
                onPressed: () async {
                  await shareXlsx(
                    buildFullWorkbook(store),
                    fullWorkbookFilename(),
                  );
                },
              ),
            ],
          ),
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 92),
            child: FloatingActionButton.extended(
              onPressed: _addRow,
              icon: const Icon(Icons.add),
              label: const Text('صف جديد'),
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SyncChip(store),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${store.number(rows.length)} صف · دوس على أي خلية للتعديل',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _sortAsc ? 'الأحدث أولاً' : 'الأقدم أولاً',
                          icon: Icon(
                            _sortAsc
                                ? Icons.arrow_upward
                                : Icons.arrow_downward,
                          ),
                          onPressed: () => setState(() => _sortAsc = !_sortAsc),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final d in defs) ...[
                            ChoiceChip(
                              label: Text(d.label),
                              selected: _sheet == d.collection,
                              onSelected: (_) => setState(() {
                                _sheet = d.collection;
                                _sortColumnKey = null;
                                _filterValue = '';
                                _selectedRowId = null;
                              }),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'بحث في كل الخلايا…',
                              prefixIcon: Icon(Icons.search),
                              isDense: true,
                            ),
                            onChanged: (v) => setState(() => _query = v.trim()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'شهر YYYY-MM',
                              prefixIcon: Icon(Icons.calendar_month_outlined),
                              isDense: true,
                            ),
                            onChanged: (v) => setState(
                              () => _month = toEnglishDigits(v.trim()),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_filterColumn != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.filter_alt_outlined, size: 19),
                          const SizedBox(width: 8),
                          Text(
                            'فلتر ${_filterColumn!.label}:',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ChoiceChip(
                                    label: const Text('الكل'),
                                    selected: _filterValue.isEmpty,
                                    onSelected: (_) =>
                                        setState(() => _filterValue = ''),
                                  ),
                                  for (final o in _filterColumn!.options) ...[
                                    const SizedBox(width: 8),
                                    ChoiceChip(
                                      label: Text(
                                        o == 'pocket'
                                            ? 'من الجيب'
                                            : o == 'vodafone'
                                            ? 'فودافون كاش'
                                            : o == 'transfer'
                                            ? 'تحويل بين أمناء'
                                            : o == 'pocket_withdrawal'
                                            ? 'سحب جيب'
                                            : o,
                                      ),
                                      selected: _filterValue == o,
                                      onSelected: (_) =>
                                          setState(() => _filterValue = o),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                  ],
                ),
              ),
              Expanded(
                child: rows.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: EmptyState(
                          'الشيت فارغ — أضف صفاً جديداً من الزر تحت',
                          icon: Icons.table_chart_outlined,
                        ),
                      )
                    : _grid(rows, dark),
              ),
              _statusBar(rows),
              const SizedBox(height: 92),
            ],
          ),
        );
      },
    );
  }

  Widget _statusBar(List<Rec> rows) {
    final numericCols = def.columns
        .where((c) => c.type == ColType.money || c.type == ColType.number)
        .toList();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF107C41).withValues(alpha: 0.12),
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Icon(Icons.table_chart, color: Color(0xFF107C41), size: 18),
            const SizedBox(width: 7),
            Text(
              'جاهز · ${store.number(rows.length)} من ${store.number(store.list(_sheet).length)} صف'
              '${_sortColumnKey == null ? '' : ' · مرتب بـ ${def.columns.where((c) => c.key == _sortColumnKey).firstOrNull?.label ?? ''} ${_sortColumnAsc ? 'تصاعدي' : 'تنازلي'}'}',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
              ),
            ),
            if (numericCols.isNotEmpty && rows.isNotEmpty) ...[
              const SizedBox(width: 16),
              Text(
                'متوسط ${numericCols.first.label}: ${store.money(rows.fold<double>(0, (s, r) => s + ((cellRawValue(store, numericCols.first, r) as num?)?.toDouble() ?? 0)) / rows.length)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            for (final c in numericCols.take(4)) ...[
              const SizedBox(width: 16),
              Text(
                '${c.label}: ${store.money(rows.fold<double>(0, (s, r) => s + ((cellRawValue(store, c, r) as num?)?.toDouble() ?? 0)))}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _rowMenu(Rec r, Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(
          value: 'open',
          child: ListTile(
            leading: Icon(Icons.open_in_new_outlined),
            title: Text('فتح تفاصيل السجل'),
          ),
        ),
        PopupMenuItem(
          value: 'export',
          child: ListTile(
            leading: Icon(Icons.table_chart_outlined),
            title: Text('تصدير السجل Excel'),
          ),
        ),
        // لا حذف — قرار إنتاج.
      ],
    );
    if (!mounted || action == null) return;
    if (action == 'open') {
      openRecordDetail(context, store, _sheet, r);
    } else {
      await shareXlsx(
        buildSheetWorkbook(store, _sheet, [r]),
        '${def.label}_سجل.xlsx',
      );
    }
  }

  Widget _grid(List<Rec> rows, bool dark) {
    final headerColor = const Color(0xFF107C41);
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final colWidths = [
      for (final c in def.columns) c.width * (wide ? 8.8 : 7.2),
    ];
    final totalWidth = 52 + colWidths.fold<double>(0, (s, w) => s + w);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: totalWidth,
        child: Column(
          children: [
            // رأس الأعمدة — ثابت (frozen) أثناء التمرير، والدوس عليه يرتب
            Container(
              color: headerColor,
              child: Row(
                children: [
                  _cellBox(52, '#', header: true),
                  for (var i = 0; i < def.columns.length; i++)
                    InkWell(
                      onTap: () => setState(() {
                        if (_sortColumnKey == def.columns[i].key) {
                          _sortColumnAsc = !_sortColumnAsc;
                        } else {
                          _sortColumnKey = def.columns[i].key;
                          _sortColumnAsc = true;
                        }
                      }),
                      child: _cellBox(
                        colWidths[i],
                        '${def.columns[i].label}'
                        '${_sortColumnKey == def.columns[i].key ? (_sortColumnAsc ? ' ▲' : ' ▼') : ''}',
                        header: true,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: rows.length,
                itemBuilder: (context, ri) {
                  final r = rows[ri];
                  final zebra = ri.isOdd;
                  final isSelected = intOf(r, 'id') == _selectedRowId;
                  return MouseRegion(
                    onEnter: (_) => setState(() => _hoverRow = ri),
                    onExit: (_) => setState(() => _hoverRow = null),
                    child: GestureDetector(
                      onSecondaryTapDown: (d) {
                        setState(() => _selectedRowId = intOf(r, 'id'));
                        _rowMenu(r, d.globalPosition);
                      },
                      child: Container(
                        color: isSelected
                            ? DortmunColors.blue.withValues(alpha: 0.14)
                            : _hoverRow == ri
                            ? DortmunColors.blue.withValues(alpha: 0.07)
                            : zebra
                            ? (dark
                                  ? const Color(0xFF13203A)
                                  : const Color(0xFFF1F7F3))
                            : null,
                        child: Row(
                          children: [
                            InkWell(
                              onTap: () =>
                                  openRecordDetail(context, store, _sheet, r),
                              child: _cellBox(
                                52,
                                store.number(ri + 1),
                                bold: true,
                              ),
                            ),
                            for (var ci = 0; ci < def.columns.length; ci++)
                              InkWell(
                                onTap: () {
                                  setState(
                                    () => _selectedRowId = intOf(r, 'id'),
                                  );
                                  _editCell(r, def.columns[ci]);
                                },
                                onLongPress: () =>
                                    openRecordDetail(context, store, _sheet, r),
                                child: _cellBox(
                                  colWidths[ci],
                                  cellDisplay(store, def.columns[ci], r),
                                  computed: !def.columns[ci].editable,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // صف الإجمالي
            Container(
              color: const Color(0xFFFEF3C7),
              child: Row(
                children: [
                  _cellBox(52, 'Σ', bold: true),
                  for (var ci = 0; ci < def.columns.length; ci++)
                    _cellBox(
                      colWidths[ci],
                      ci == 0
                          ? 'الإجمالي'
                          : (def.columns[ci].type == ColType.money ||
                                def.columns[ci].type == ColType.number)
                          ? store.money(
                              rows.fold<double>(
                                0,
                                (s, r) =>
                                    s +
                                    ((cellRawValue(
                                          store,
                                          def.columns[ci],
                                          r,
                                        ) as num?)?.toDouble() ??
                                        0),
                              ),
                            )
                          : '',
                      bold: true,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cellBox(
    double width,
    String text, {
    bool header = false,
    bool bold = false,
    bool computed = false,
  }) {
    return Container(
      width: width,
      height: header ? 46 : (store.density == 'compact' ? 34 : 44),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
          ),
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: header ? Colors.white : (computed ? DortmunColors.blue : null),
          fontWeight: header || bold || computed
              ? FontWeight.w900
              : FontWeight.w600,
          fontSize: header ? 12.5 : 13,
        ),
      ),
    );
  }
}
