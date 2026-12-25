import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'details.dart';
import 'grid_logic.dart';
import 'specs.dart';

/// إكسيل مباشر — شبكة سطح مكتب حقيقية على طراز Excel:
/// تبويبات شيتات تحت، شريط أدوات مدمج، شريط صيغة، هيدر مجمّد وأول عمود
/// مجمّد، تحديد نطاقات وتنقّل كامل بالكيبورد، تحرير داخل الخلية نفسها
/// (لا نوافذ منبثقة)، قوائم منسدلة ملتصقة بالخلية، نسخ/لصق TSV، تعبئة
/// لأسفل، تراجع عن تعديلات الخلايا، بحث واستبدال، فلاتر وفرز من الهيدر،
/// صف شبحي للإدخال، ووضع «تسجيل يوم سريع». لا حذف سجلات إطلاقاً —
/// Delete يفرّغ قيمة الخلية فقط.
class LiveExcelPage extends StatefulWidget {
  final AppStore store;
  const LiveExcelPage({super.key, required this.store});

  @override
  State<LiveExcelPage> createState() => _LiveExcelPageState();
}

const _excelGreen = Color(0xFF107C41);
const _rowNumWidth = 46.0;
const _headerHeight = 42.0;

class _BulkRow {
  bool day = false;
  bool night = false;
  double advance = 0;
  double deduction = 0;
  bool dirty = false;
  Rec? att;
  Rec? adv;
  Rec? ded;
}

class _LiveExcelPageState extends State<LiveExcelPage> {
  String _sheet = 'workers';
  bool _bulkMode = false;

  // بحث/فلترة/فرز
  String _query = '';
  String _month = '';
  String? _sortKey;
  bool _sortAsc = true;
  final Map<String, Set<String>> _colFilters = {}; // مفتاح العمود ← قيم معروضة

  // تحديد وتحرير
  GridSelection _sel = const GridSelection.single(CellPos(0, 0));
  CellPos? _editing;
  bool _editingNameKey = false;
  final _editCtrl = TextEditingController();
  final _editFocus = FocusNode();
  final _gridFocus = FocusNode();
  final _formulaCtrl = TextEditingController();
  final _formulaFocus = FocusNode();
  final _activeCellKey = GlobalKey();
  final _gridBodyKey = GlobalKey();
  bool _dragging = false;

  // صف شبحي: قيم مجمّعة قبل إنشاء السجل مرة واحدة
  final Map<String, Object?> _ghost = {};

  final _undo = UndoStack();

  // بحث واستبدال
  bool _findOpen = false;
  bool _replaceMode = false;
  final _findCtrl = TextEditingController();
  final _replaceCtrl = TextEditingController();
  final _findFocus = FocusNode();
  List<CellPos> _matches = const [];

  // تمرير وعروض أعمدة
  final _vScroll = ScrollController();
  final _vFrozen = ScrollController();
  final _hScroll = ScrollController();
  final _hHeader = ScrollController();
  final _hTotals = ScrollController();
  bool _syncingScroll = false;
  final Map<String, double> _widths = {}; // 'collection:key' ← عرض

  // تسجيل يوم سريع
  String _bulkDate = todayIso();
  int? _bulkProjectId;
  String _bulkFundedBy = 'mahmoud_ayman';
  String _bulkPaidFrom = 'pocket';
  final Map<int, _BulkRow> _bulkRows = {};
  GridSelection _bulkSel = const GridSelection.single(CellPos(0, 1));
  CellPos? _bulkEditing;
  final _bulkEditCtrl = TextEditingController();
  final _bulkEditFocus = FocusNode();
  final _bulkFocus = FocusNode();
  bool _bulkSaving = false;

  AppStore get store => widget.store;
  SheetDef get def => sheetDefFor(_sheet);
  double get _rowH => store.density == 'compact' ? 24 : 27;

  @override
  void initState() {
    super.initState();
    _syncFormula();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _gridFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final c in [
      _editCtrl,
      _formulaCtrl,
      _findCtrl,
      _replaceCtrl,
      _bulkEditCtrl,
    ]) {
      c.dispose();
    }
    for (final f in [
      _editFocus,
      _gridFocus,
      _formulaFocus,
      _findFocus,
      _bulkEditFocus,
      _bulkFocus,
    ]) {
      f.dispose();
    }
    for (final s in [_vScroll, _vFrozen, _hScroll, _hHeader, _hTotals]) {
      s.dispose();
    }
    super.dispose();
  }

  // ── بيانات الشيت ──────────────────────────────────────────────────

  String _dateOf(Rec r) {
    final d = strOf(r, 'date');
    if (d.isNotEmpty) return d;
    final due = strOf(r, 'dueDate');
    return due.isNotEmpty ? due : strOf(r, 'from');
  }

  List<Rec> get _rows {
    var rows = [...store.list(_sheet)];
    if (_month.isNotEmpty) {
      rows = rows.where((r) => _dateOf(r).startsWith(_month)).toList();
    }
    for (final entry in _colFilters.entries) {
      final col = def.columns.where((c) => c.key == entry.key).firstOrNull;
      if (col == null || entry.value.isEmpty) continue;
      rows = rows.where((r) => entry.value.contains(_display(col, r))).toList();
    }
    if (_query.isNotEmpty) {
      final q = normalizeForMatch(_query);
      rows = rows
          .where(
            (r) => def.columns.any(
              (c) => normalizeForMatch(_display(c, r)).contains(q),
            ),
          )
          .toList();
    }
    final sortCol = _sortKey == null
        ? null
        : def.columns.where((c) => c.key == _sortKey).firstOrNull;
    rows.sort((a, b) {
      final cmp = sortCol != null
          ? compareCellValues(_sortValue(sortCol, a), _sortValue(sortCol, b))
          : _dateOf(a).compareTo(_dateOf(b));
      final byId = cmp != 0 ? cmp : intOf(a, 'id').compareTo(intOf(b, 'id'));
      // الافتراضي: الأحدث أولاً (نفس سلوك الشاشة القديمة)
      return (sortCol != null ? _sortAsc : false) ? byId : -byId;
    });
    return rows;
  }

  Object? _sortValue(SheetColumn col, Rec r) =>
      (col.type == ColType.number || col.type == ColType.money)
      ? cellRawValue(store, col, r)
      : _display(col, r);

  static const _selectLabels = {
    'pocket': 'من الجيب',
    'vodafone': 'فودافون كاش',
    'transfer': 'تحويل بين أمناء',
    'pocket_withdrawal': 'سحب جيب',
    'half_day': 'نص يومية',
    'day': 'يومية كاملة',
    'quarter_day': 'ربع يومية',
    'money': 'مبلغ',
    'workers': 'العمال',
    'self': 'بنفسي',
    'days': 'يوميات',
    'note': 'ملاحظة',
  };

  String _display(SheetColumn col, Rec r) {
    final d = cellDisplay(store, col, r);
    if (col.type == ColType.select) return _selectLabels[d] ?? d;
    return d;
  }

  GridValueKind _kindOf(SheetColumn col) {
    if (!col.editable) return GridValueKind.computed;
    return switch (col.type) {
      ColType.number => GridValueKind.number,
      ColType.money => GridValueKind.money,
      ColType.date => GridValueKind.date,
      ColType.boolean => GridValueKind.boolean,
      ColType.text => GridValueKind.text,
      _ => GridValueKind.choice,
    };
  }

  bool _isDropdown(SheetColumn col) =>
      col.editable &&
      (col.type == ColType.select ||
          col.type == ColType.worker ||
          col.type == ColType.project ||
          col.type == ColType.check ||
          col.type == ColType.custodian ||
          col.type == ColType.boolean);

  bool _choiceNullable(SheetColumn col) =>
      col.type == ColType.worker ||
      col.type == ColType.project ||
      col.type == ColType.check;

  List<ChoiceOption> _optionsOf(SheetColumn col, {Rec? record}) {
    switch (col.type) {
      case ColType.worker:
        return [
          const ChoiceOption('بدون', null),
          for (final w in store.list('workers'))
            ChoiceOption(strOf(w, 'name'), intOf(w, 'id')),
        ];
      case ColType.project:
        return [
          const ChoiceOption('بدون', null),
          for (final p in store.list('projects'))
            ChoiceOption(strOf(p, 'name'), intOf(p, 'id')),
        ];
      case ColType.check:
        return [
          const ChoiceOption('بدون', null),
          for (final c in store.list('checks'))
            ChoiceOption('شيك ${strOf(c, 'number')}', intOf(c, 'id')),
        ];
      case ColType.custodian:
        return [
          for (final id in custodianIds)
            ChoiceOption(
              id == 'other' &&
                      record != null &&
                      col.nameKey != null &&
                      strOf(record, col.nameKey!).isNotEmpty
                  ? strOf(record, col.nameKey!)
                  : custodianNames[id]!,
              id,
            ),
        ];
      case ColType.boolean:
        return const [
          ChoiceOption('نشط', true),
          ChoiceOption('غير نشط', false),
        ];
      case ColType.select:
        return [
          for (final o in col.options) ChoiceOption(_selectLabels[o] ?? o, o),
        ];
      default:
        return const [];
    }
  }

  /// نص التحرير/شريط الصيغة لخلية: الخام القابل للكتابة، لا المعروض المزخرف.
  String _editText(SheetColumn col, Rec? r, Object? ghostValue) {
    if (r == null) {
      if (ghostValue == null) return '';
      return _valueEditText(col, ghostValue, null);
    }
    return _valueEditText(col, r[col.key], r);
  }

  String _valueEditText(SheetColumn col, Object? v, Rec? r) {
    if (v == null) return '';
    return switch (col.type) {
      ColType.worker => store.workerName(v is num ? v.toInt() : null),
      ColType.project => store.projectName(v is num ? v.toInt() : null),
      ColType.check => _display(col, r ?? {'checkId': v, col.key: v}),
      ColType.custodian => custodianLabel(
        v.toString(),
        col.nameKey == null || r == null ? null : strOf(r, col.nameKey!),
      ),
      ColType.boolean => v == true ? 'نشط' : 'غير نشط',
      ColType.select => _selectLabels[v.toString()] ?? v.toString(),
      ColType.money || ColType.number =>
        v is num ? (v == v.roundToDouble() ? '${v.toInt()}' : '$v') : '$v',
      _ => v.toString(),
    };
  }

  double _colWidth(SheetColumn col) =>
      _widths['$_sheet:${col.key}'] ?? (col.width * 8.2).clamp(64, 320);

  // ── تحديد ─────────────────────────────────────────────────────────

  int _gridRowCount(List<Rec> rows) => rows.length + 1; // + الصف الشبحي

  void _setSelection(
    GridSelection sel,
    List<Rec> rows, {
    bool ensureVisible = true,
  }) {
    setState(() {
      _sel = GridSelection(
        sel.anchor.clampTo(_gridRowCount(rows), def.columns.length),
        sel.active.clampTo(_gridRowCount(rows), def.columns.length),
      );
    });
    _syncFormula(rows: rows);
    if (ensureVisible) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _ensureVisible(_sel.active),
      );
    }
  }

  void _syncFormula({List<Rec>? rows}) {
    if (_formulaFocus.hasFocus) return;
    final r = rows ?? _rows;
    final pos = _sel.active;
    final col = def.columns[pos.col.clamp(0, def.columns.length - 1)];
    final text = pos.row < r.length
        ? _editText(col, r[pos.row], null)
        : _editText(col, null, _ghost[col.key]);
    if (_formulaCtrl.text != text) _formulaCtrl.text = text;
  }

  void _ensureVisible(CellPos pos) {
    if (_vScroll.hasClients) {
      final p = _vScroll.position;
      final top = pos.row * _rowH;
      if (top < p.pixels) {
        _vScroll.jumpTo(top);
      } else if (top + _rowH > p.pixels + p.viewportDimension) {
        _vScroll.jumpTo(top + _rowH - p.viewportDimension);
      }
    }
    if (pos.col >= 1 && _hScroll.hasClients) {
      final p = _hScroll.position;
      var dist = 0.0;
      for (var c = 1; c < pos.col; c++) {
        dist += _colWidth(def.columns[c]);
      }
      final w = _colWidth(def.columns[pos.col]);
      if (dist < p.pixels) {
        _hScroll.jumpTo(dist);
      } else if (dist + w > p.pixels + p.viewportDimension) {
        _hScroll.jumpTo(dist + w - p.viewportDimension);
      }
    }
  }

  void _switchSheet(String collection) {
    if (_editing != null) _cancelEdit();
    setState(() {
      _sheet = collection;
      _bulkMode = false;
      _query = '';
      _month = '';
      _sortKey = null;
      _colFilters.clear();
      _ghost.clear();
      _matches = const [];
      _sel = const GridSelection.single(CellPos(0, 0));
    });
    _syncFormula();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _gridFocus.requestFocus(),
    );
  }

  // ── تطبيق تغييرات (تعديل/لصق/تعبئة/مسح/تراجع) ────────────────────

  Future<void> _applyChanges(
    List<CellChange> changes,
    String label, {
    bool recordUndo = true,
    int? selectRecordId,
  }) async {
    final effective = changes.where((c) => c.oldValue != c.newValue).toList();
    if (effective.isEmpty) return;
    // تجميع حسب السجل: updateRecord واحدة لكل سجل مهما تعددت خلاياه.
    final byRecord = <String, List<CellChange>>{};
    for (final c in effective) {
      byRecord.putIfAbsent('${c.collection}:${c.recordId}', () => []).add(c);
    }
    try {
      for (final group in byRecord.values) {
        final first = group.first;
        final rec = store.byId(first.collection, first.recordId);
        if (rec == null) continue;
        await store.updateRecord(first.collection, {
          ...rec,
          for (final c in group) c.key: c.newValue,
        }, label);
      }
      if (recordUndo) _undo.push(UndoEntry(label, effective));
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر الحفظ: $e');
      return;
    }
    if (!mounted) return;
    setState(() {});
    if (selectRecordId != null) {
      final idx = _rows.indexWhere((r) => intOf(r, 'id') == selectRecordId);
      if (idx >= 0) {
        _setSelection(
          GridSelection.single(CellPos(idx, _sel.active.col)),
          _rows,
        );
        return;
      }
    }
    _syncFormula();
  }

  Future<void> _undoLast() async {
    final entry = _undo.undo();
    if (entry == null) {
      showSnack(context, 'لا يوجد تعديل للتراجع عنه');
      return;
    }
    final inverse = [
      for (final c in entry.changes)
        CellChange(
          collection: c.collection,
          recordId: c.recordId,
          key: c.key,
          oldValue: c.newValue,
          newValue: c.oldValue,
        ),
    ];
    final targetSheet = entry.changes.first.collection;
    if (targetSheet != _sheet &&
        sheetDefs().any((d) => d.collection == targetSheet)) {
      _switchSheet(targetSheet);
    }
    await _applyChanges(inverse, 'تراجع: ${entry.label}', recordUndo: false);
    if (mounted) {
      showSnack(context, 'اتتراجع عن: ${entry.label}');
      _gridFocus.requestFocus();
    }
  }

  /// تغيير خلية واحدة من قيمة محللة، مع مراعاة الصف الشبحي وnameKey للأمين.
  Future<bool> _commitValue(
    CellPos pos,
    SheetColumn col,
    Object? value,
    List<Rec> rows, {
    String label = 'تعديل خلية',
  }) async {
    if (pos.row >= rows.length) {
      setState(() => _ghost[col.key] = value);
      _syncFormula(rows: rows);
      return true;
    }
    final rec = rows[pos.row];
    final changes = <CellChange>[
      CellChange(
        collection: _sheet,
        recordId: intOf(rec, 'id'),
        key: col.key,
        oldValue: rec[col.key],
        newValue: value,
      ),
    ];
    // أمين «أخرى»: الاسم الحر يفضل زي ما هو إلا لو اتحرر صراحة.
    await _applyChanges(
      changes,
      '$label: ${def.label} — ${col.label}',
      selectRecordId: intOf(rec, 'id'),
    );
    return true;
  }

  // ── تحرير داخل الخلية ─────────────────────────────────────────────

  void _startEdit(CellPos pos, List<Rec> rows, {String? initial}) {
    final col = def.columns[pos.col];
    if (!col.editable) {
      showSnack(context, 'الخلية دي محسوبة تلقائياً — للقراءة فقط');
      return;
    }
    if (_isDropdown(col) && initial == null) {
      _openDropdown(pos, rows);
      return;
    }
    final rec = pos.row < rows.length ? rows[pos.row] : null;
    setState(() {
      _editing = pos;
      _editingNameKey = false;
      _editCtrl.text = initial ?? _editText(col, rec, _ghost[col.key]);
      _editCtrl.selection = TextSelection(
        baseOffset: initial == null ? 0 : _editCtrl.text.length,
        extentOffset: _editCtrl.text.length,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _editFocus.requestFocus();
    });
  }

  void _cancelEdit() {
    setState(() {
      _editing = null;
      _editingNameKey = false;
    });
    _gridFocus.requestFocus();
    _syncFormula();
  }

  /// اعتماد التحرير الحالي. move: down/tab/back/up/none.
  Future<void> _commitEdit(String move) async {
    final pos = _editing;
    if (pos == null) return;
    final rows = _rows;
    final col = def.columns[pos.col];
    final text = _editCtrl.text;

    if (_editingNameKey && col.nameKey != null && pos.row < rows.length) {
      final rec = rows[pos.row];
      setState(() {
        _editing = null;
        _editingNameKey = false;
      });
      await _applyChanges(
        [
          CellChange(
            collection: _sheet,
            recordId: intOf(rec, 'id'),
            key: col.nameKey!,
            oldValue: rec[col.nameKey!],
            newValue: text.trim(),
          ),
        ],
        'تعديل اسم الأمين: ${def.label}',
        selectRecordId: intOf(rec, 'id'),
      );
      _afterCommitMove(pos, move);
      return;
    }

    final parsed = parseCellInput(
      text,
      _kindOf(col),
      options: _optionsOf(
        col,
        record: pos.row < rows.length ? rows[pos.row] : null,
      ),
    );
    if (!parsed.ok) {
      showSnack(context, parsed.error ?? 'قيمة غير صالحة');
      _editFocus.requestFocus();
      _editCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _editCtrl.text.length,
      );
      return;
    }
    final isGhost = pos.row >= rows.length;
    setState(() => _editing = null);
    await _commitValue(pos, col, parsed.value, rows);
    if (!mounted) return;
    if (isGhost && move == 'enter') {
      await _createFromGhost(selectNew: false);
      return;
    }
    _afterCommitMove(pos, move, ghostTabPastEnd: isGhost);
  }

  void _afterCommitMove(
    CellPos pos,
    String move, {
    bool ghostTabPastEnd = false,
  }) {
    final rows = _rows;
    final rc = _gridRowCount(rows);
    final cc = def.columns.length;
    final base = GridSelection.single(pos);
    switch (move) {
      case 'down':
        _setSelection(base.move(1, 0, rc, cc), rows);
      case 'up':
        _setSelection(base.move(-1, 0, rc, cc), rows);
      case 'tab':
        if (ghostTabPastEnd && pos.col == cc - 1 && _ghostHasValues) {
          unawaited(_createFromGhost(selectNew: false));
          return;
        }
        _setSelection(base.tab(rc, cc), rows);
      case 'back':
        _setSelection(base.tab(rc, cc, backwards: true), rows);
      default:
        _setSelection(base, rows);
    }
    _gridFocus.requestFocus();
  }

  /// قائمة منسدلة صغيرة ملتصقة بالخلية (مش نافذة تحرير).
  Future<void> _openDropdown(CellPos pos, List<Rec> rows) async {
    final col = def.columns[pos.col];
    final rec = pos.row < rows.length ? rows[pos.row] : null;
    final current = rec != null ? rec[col.key] : _ghost[col.key];
    final options = _optionsOf(col, record: rec);
    final box = _activeCellKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final rect = box == null
        ? Rect.fromLTWH(overlay.size.width / 2 - 110, 120, 220, 30)
        : box.localToGlobal(Offset.zero) & box.size;
    final picked = await showMenu<int>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(rect.left, rect.bottom, math.max(rect.width, 190), 1),
        Offset.zero & overlay.size,
      ),
      constraints: const BoxConstraints(maxHeight: 360, minWidth: 190),
      items: [
        for (var i = 0; i < options.length; i++)
          PopupMenuItem<int>(
            value: i,
            height: 34,
            child: Row(
              children: [
                Icon(
                  options[i].value == current
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  size: 16,
                  color: options[i].value == current ? _excelGreen : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    options[i].display,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (!mounted || picked == null) {
      _gridFocus.requestFocus();
      return;
    }
    final value = options[picked].value;
    await _commitValue(pos, col, value, _rows);
    if (!mounted) return;
    // أمين «أخرى»: كمّل بكتابة الاسم الحر داخل نفس الخلية.
    if (col.type == ColType.custodian &&
        value == 'other' &&
        col.nameKey != null) {
      final freshRows = _rows;
      final fresh = pos.row < freshRows.length ? freshRows[pos.row] : null;
      setState(() {
        _editing = pos;
        _editingNameKey = true;
        _editCtrl.text = fresh == null ? '' : strOf(fresh, col.nameKey!);
        _editCtrl.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _editCtrl.text.length,
        );
      });
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _editFocus.requestFocus(),
      );
      return;
    }
    _gridFocus.requestFocus();
  }

  // ── الصف الشبحي وإنشاء سجل ────────────────────────────────────────

  bool get _ghostHasValues =>
      _ghost.values.any((v) => v != null && v != '' && v != 0 && v != false);

  Map<String, dynamic> _defaultsFor(String collection) {
    final spec = specForCollection(collection);
    if (spec != null) {
      return {...spec.defaults(store)};
    }
    final today = todayIso();
    return switch (collection) {
      'attendances' => {
        'date': today,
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
      'settlements' => {
        'date': today,
        'workerId': 0,
        'from': today,
        'to': today,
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
      'extracts' => {
        'number': store.list('extracts').length + 1,
        'projectId': 0,
        'from': today,
        'to': today,
        'claimedAmount': 0,
        'paidAmount': 0,
        'receivedBy': 'mahmoud_ayman',
        'notes': '',
      },
      'extractLines' => {
        'extractId': 0,
        'workerId': 0,
        'calculated': 0,
        'claimed': 0,
        'taxRate': 0,
        'collected': 0,
        'collectedBy': 'mahmoud_ayman',
        'notes': '',
      },
      'extraCashes' => {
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
      _ => <String, dynamic>{},
    };
  }

  /// إثراء سجل جديد قبل الحفظ: snapshots أسعار الحضور من العامل/المشروع،
  /// وسبب خصم افتراضي — نفس أشكال السجلات الحالية.
  Map<String, dynamic> _enrichNew(String collection, Map<String, dynamic> rec) {
    final out = {...rec};
    if (collection == 'attendances') {
      final w = store.byId('workers', (out['workerId'] as num?)?.toInt());
      final p = store.byId('projects', (out['projectId'] as num?)?.toInt());
      if (numOf(out, 'workerDayRateSnapshot') == 0 && w != null) {
        out['workerDayRateSnapshot'] = numOf(w, 'workerDayRate');
      }
      if (numOf(out, 'workerNightRateSnapshot') == 0 && w != null) {
        out['workerNightRateSnapshot'] = numOf(w, 'workerNightRate');
      }
      if (numOf(out, 'companyDayRateSnapshot') == 0 && p != null) {
        out['companyDayRateSnapshot'] = numOf(p, 'companyDayRate');
      }
      if (numOf(out, 'companyNightRateSnapshot') == 0 && p != null) {
        out['companyNightRateSnapshot'] = numOf(p, 'companyNightRate');
      }
    }
    if (collection == 'deductions' &&
        (out['reason'] == null || out['reason'] == '')) {
      out['reason'] = 'خصم إداري آخر';
    }
    return out;
  }

  Future<void> _createFromGhost({required bool selectNew}) async {
    if (!_ghostHasValues) {
      showSnack(context, 'اكتب في الصف الشبحي الأول وبعدين Enter لحفظه');
      return;
    }
    final rec = _enrichNew(_sheet, {..._defaultsFor(_sheet), ..._ghost});
    try {
      final created = await store.addRecord(
        _sheet,
        rec,
        'إضافة صف من إكسيل مباشر: ${def.label}',
      );
      if (!mounted) return;
      setState(() => _ghost.clear());
      final rows = _rows;
      final idx = rows.indexWhere(
        (r) => intOf(r, 'id') == intOf(created, 'id'),
      );
      if (selectNew && idx >= 0) {
        _setSelection(GridSelection.single(CellPos(idx, 0)), rows);
      } else {
        // جاهز للصف اللي بعده على طول — إدخال متسلسل بالكيبورد.
        _setSelection(
          GridSelection.single(CellPos(rows.length, _firstEditableCol())),
          rows,
        );
      }
      showSnack(
        context,
        idx >= 0
            ? 'اتحفظ الصف الجديد في ${def.label} ✓'
            : 'اتحفظ الصف الجديد ✓ (مش ظاهر بسبب الفلتر الحالي)',
      );
      _gridFocus.requestFocus();
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر إضافة الصف: $e');
    }
  }

  int _firstEditableCol() {
    final i = def.columns.indexWhere((c) => c.editable);
    return i < 0 ? 0 : i;
  }

  void _goGhostRow() {
    final rows = _rows;
    _setSelection(
      GridSelection.single(CellPos(rows.length, _firstEditableCol())),
      rows,
    );
    _gridFocus.requestFocus();
  }

  // ── حافظة: نسخ/لصق/قص/تعبئة/مسح ──────────────────────────────────

  String _copyText(SheetColumn col, Rec? rec, Object? ghostValue) {
    if (rec == null) {
      return ghostValue == null ? '' : _valueEditText(col, ghostValue, null);
    }
    return switch (col.type) {
      ColType.number ||
      ColType.money ||
      ColType.date => _valueEditText(col, rec[col.key], rec),
      _ => _display(col, rec),
    };
  }

  Future<void> _copySelection(List<Rec> rows) async {
    final lines = <List<String>>[];
    for (var r = _sel.minRow; r <= _sel.maxRow; r++) {
      lines.add([
        for (var c = _sel.minCol; c <= _sel.maxCol; c++)
          _copyText(
            def.columns[c],
            r < rows.length ? rows[r] : null,
            _ghost[def.columns[c].key],
          ),
      ]);
    }
    await Clipboard.setData(ClipboardData(text: serializeTsv(lines)));
    if (mounted) {
      showSnack(context, 'اتنسخ ${_sel.cellCount} خلية (TSV — يتلصق في Excel)');
    }
  }

  Future<void> _paste(List<Rec> rows) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty) {
      if (mounted) showSnack(context, 'الحافظة فارغة');
      return;
    }
    final grid = parseTsv(text);
    if (grid.isEmpty) return;
    final startRow = _sel.active.row;
    final startCol = _sel.active.col;

    // لصق متعدد الصفوف على الصف الشبحي = إنشاء سجلات جديدة (صف لكل سطر).
    if (startRow >= rows.length && grid.length > 1) {
      var created = 0;
      var skipped = 0;
      for (final line in grid) {
        if (line.every((v) => v.trim().isEmpty)) continue;
        final values = <String, Object?>{};
        var bad = false;
        for (var i = 0; i < line.length; i++) {
          final c = startCol + i;
          if (c >= def.columns.length) break;
          final col = def.columns[c];
          if (!col.editable || line[i].trim().isEmpty) continue;
          final parsed = parseCellInput(
            line[i],
            _kindOf(col),
            options: _optionsOf(col),
          );
          if (!parsed.ok) {
            bad = true;
            break;
          }
          values[col.key] = parsed.value;
        }
        if (bad || values.isEmpty) {
          skipped++;
          continue;
        }
        await store.addRecord(
          _sheet,
          _enrichNew(_sheet, {..._defaultsFor(_sheet), ...values}),
          'لصق صف جديد في إكسيل مباشر: ${def.label}',
        );
        created++;
      }
      if (!mounted) return;
      setState(() {});
      _setSelection(
        GridSelection.single(CellPos(_rows.length, _firstEditableCol())),
        _rows,
      );
      showSnack(
        context,
        'اتلصق واتنشأ $created صف${skipped > 0 ? ' واتخطى $skipped (قيم غير صالحة)' : ''}',
      );
      _gridFocus.requestFocus();
      return;
    }

    final changes = <CellChange>[];
    var skipped = 0;
    for (var i = 0; i < grid.length; i++) {
      final r = startRow + i;
      for (var j = 0; j < grid[i].length; j++) {
        final c = startCol + j;
        if (c >= def.columns.length) break;
        final col = def.columns[c];
        if (!col.editable) {
          skipped++;
          continue;
        }
        final parsed = parseCellInput(
          grid[i][j],
          _kindOf(col),
          options: _optionsOf(col, record: r < rows.length ? rows[r] : null),
        );
        if (!parsed.ok) {
          skipped++;
          continue;
        }
        if (r >= rows.length) {
          _ghost[col.key] = parsed.value;
        } else {
          changes.add(
            CellChange(
              collection: _sheet,
              recordId: intOf(rows[r], 'id'),
              key: col.key,
              oldValue: rows[r][col.key],
              newValue: parsed.value,
            ),
          );
        }
      }
    }
    setState(() {});
    await _applyChanges(changes, 'لصق في إكسيل مباشر: ${def.label}');
    if (!mounted) return;
    showSnack(
      context,
      'اتلصق ${changes.length} خلية${skipped > 0 ? ' واتخطى $skipped (محسوبة أو غير صالحة)' : ''}',
    );
    _gridFocus.requestFocus();
  }

  Future<void> _fillDown(List<Rec> rows) async {
    final fills = fillDownValues(_sel, (r, c) {
      final col = def.columns[c];
      return r < rows.length ? rows[r][col.key] : _ghost[col.key];
    });
    if (fills.isEmpty) {
      showSnack(context, 'حدّد نطاقاً أو خلية تحت صف مصدر للتعبئة لأسفل');
      return;
    }
    final changes = <CellChange>[];
    for (final f in fills) {
      final col = def.columns[f.pos.col];
      if (!col.editable) continue;
      if (f.pos.row >= rows.length) {
        setState(() => _ghost[col.key] = f.value);
      } else {
        changes.add(
          CellChange(
            collection: _sheet,
            recordId: intOf(rows[f.pos.row], 'id'),
            key: col.key,
            oldValue: rows[f.pos.row][col.key],
            newValue: f.value,
          ),
        );
      }
    }
    await _applyChanges(changes, 'تعبئة لأسفل: ${def.label}');
    if (mounted) _gridFocus.requestFocus();
  }

  Future<void> _clearSelection(List<Rec> rows) async {
    final changes = <CellChange>[];
    for (final pos in _sel.cells) {
      final col = def.columns[pos.col];
      if (!col.editable) continue;
      final cleared = clearedValue(
        _kindOf(col),
        choiceNullable: _choiceNullable(col),
      );
      if (pos.row >= rows.length) {
        setState(() => _ghost.remove(col.key));
      } else {
        changes.add(
          CellChange(
            collection: _sheet,
            recordId: intOf(rows[pos.row], 'id'),
            key: col.key,
            oldValue: rows[pos.row][col.key],
            newValue: cleared,
          ),
        );
      }
    }
    await _applyChanges(changes, 'تفريغ خلايا: ${def.label}');
    if (mounted) _gridFocus.requestFocus();
  }

  // ── بحث واستبدال ──────────────────────────────────────────────────

  void _refreshMatches(List<Rec> rows) {
    final grid = [
      for (final r in rows) [for (final c in def.columns) _display(c, r)],
    ];
    _matches = findMatches(grid, _findCtrl.text);
  }

  void _gotoMatch({bool backwards = false}) {
    final rows = _rows;
    _refreshMatches(rows);
    if (_matches.isEmpty) {
      showSnack(context, 'لا توجد نتائج لـ «${_findCtrl.text}»');
      return;
    }
    final next =
        nextMatch(_matches, _sel.active, backwards: backwards) ??
        _matches.first;
    _setSelection(GridSelection.single(next), rows);
    setState(() {});
  }

  Future<void> _replace({required bool all}) async {
    final rows = _rows;
    _refreshMatches(rows);
    if (_matches.isEmpty) {
      showSnack(context, 'لا توجد نتائج للاستبدال');
      return;
    }
    final targets = all
        ? _matches
        : [
            _matches.contains(_sel.active)
                ? _sel.active
                : (nextMatch(_matches, _sel.active) ?? _matches.first),
          ];
    final changes = <CellChange>[];
    var skipped = 0;
    for (final pos in targets) {
      final col = def.columns[pos.col];
      final rec = rows[pos.row];
      if (!col.editable) {
        skipped++;
        continue;
      }
      Object? newValue;
      if (col.type == ColType.text) {
        newValue = replaceInText(
          strOf(rec, col.key),
          _findCtrl.text,
          _replaceCtrl.text,
        );
        if (newValue == null) {
          skipped++;
          continue;
        }
      } else {
        // غير النصي: استبدال خلية كاملة فقط لو البديل صالح لنوع العمود.
        if (normalizeForMatch(_display(col, rec)) !=
            normalizeForMatch(_findCtrl.text)) {
          skipped++;
          continue;
        }
        final parsed = parseCellInput(
          _replaceCtrl.text,
          _kindOf(col),
          options: _optionsOf(col, record: rec),
        );
        if (!parsed.ok) {
          skipped++;
          continue;
        }
        newValue = parsed.value;
      }
      changes.add(
        CellChange(
          collection: _sheet,
          recordId: intOf(rec, 'id'),
          key: col.key,
          oldValue: rec[col.key],
          newValue: newValue,
        ),
      );
    }
    await _applyChanges(
      changes,
      'بحث واستبدال في ${def.label} (${changes.length} خلية)',
    );
    if (!mounted) return;
    setState(() => _refreshMatches(_rows));
    showSnack(
      context,
      'اتستبدل ${changes.length} خلية${skipped > 0 ? ' واتخطى $skipped (محسوبة/غير قابلة)' : ''}',
    );
  }

  // ── كيبورد الشبكة ─────────────────────────────────────────────────

  KeyEventResult _onGridKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_editing != null || FocusManager.instance.primaryFocus != _gridFocus) {
      return KeyEventResult.ignored;
    }
    final rows = _rows;
    final rc = _gridRowCount(rows);
    final cc = def.columns.length;
    final key = event.logicalKey;
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final pos = _sel.active;
    final col = def.columns[pos.col];

    if (ctrl) {
      switch (key) {
        case LogicalKeyboardKey.keyC:
          unawaited(_copySelection(rows));
        case LogicalKeyboardKey.keyX:
          unawaited(() async {
            await _copySelection(rows);
            await _clearSelection(rows);
          }());
        case LogicalKeyboardKey.keyV:
          unawaited(_paste(rows));
        case LogicalKeyboardKey.keyD:
          unawaited(_fillDown(rows));
        case LogicalKeyboardKey.keyZ:
          unawaited(_undoLast());
        case LogicalKeyboardKey.keyF:
          _openFind(replace: false);
        case LogicalKeyboardKey.keyH:
          _openFind(replace: true);
        case LogicalKeyboardKey.keyN:
          _goGhostRow();
        case LogicalKeyboardKey.keyS:
          unawaited(_syncNow());
        case LogicalKeyboardKey.keyA:
          _setSelection(_sel.selectAll(rows.length, cc), rows);
        case LogicalKeyboardKey.home:
          _setSelection(_sel.ctrlHome(rc, cc, extend: shift), rows);
        case LogicalKeyboardKey.end:
          _setSelection(_sel.ctrlEnd(rc, cc, extend: shift), rows);
        default:
          return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }

    switch (key) {
      case LogicalKeyboardKey.arrowDown:
        _setSelection(_sel.move(1, 0, rc, cc, extend: shift), rows);
      case LogicalKeyboardKey.arrowUp:
        _setSelection(_sel.move(-1, 0, rc, cc, extend: shift), rows);
      // RTL: الشمال بصرياً هو العمود التالي منطقياً.
      case LogicalKeyboardKey.arrowLeft:
        _setSelection(_sel.move(0, 1, rc, cc, extend: shift), rows);
      case LogicalKeyboardKey.arrowRight:
        _setSelection(_sel.move(0, -1, rc, cc, extend: shift), rows);
      case LogicalKeyboardKey.tab:
        _setSelection(_sel.tab(rc, cc, backwards: shift), rows);
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        if (pos.row >= rows.length && _ghostHasValues) {
          unawaited(_createFromGhost(selectNew: false));
        } else {
          _setSelection(_sel.move(shift ? -1 : 1, 0, rc, cc), rows);
        }
      case LogicalKeyboardKey.home:
        _setSelection(_sel.home(rc, cc, extend: shift), rows);
      case LogicalKeyboardKey.end:
        _setSelection(_sel.end(rc, cc, extend: shift), rows);
      case LogicalKeyboardKey.pageDown:
        _setSelection(_sel.page(rc, cc, down: true, extend: shift), rows);
      case LogicalKeyboardKey.pageUp:
        _setSelection(_sel.page(rc, cc, down: false, extend: shift), rows);
      case LogicalKeyboardKey.f2:
        _startEdit(pos, rows);
      case LogicalKeyboardKey.delete:
        unawaited(_clearSelection(rows));
      case LogicalKeyboardKey.backspace:
        if (_isDropdown(col)) {
          unawaited(_clearSelection(rows));
        } else {
          _startEdit(pos, rows, initial: '');
        }
      case LogicalKeyboardKey.escape:
        if (_findOpen) {
          setState(() => _findOpen = false);
        } else {
          _setSelection(GridSelection.single(pos), rows);
        }
      case LogicalKeyboardKey.space:
        if (col.type == ColType.boolean && col.editable) {
          final rec = pos.row < rows.length ? rows[pos.row] : null;
          final cur = rec != null
              ? rec[col.key] == true
              : _ghost[col.key] == true;
          unawaited(_commitValue(pos, col, !cur, rows));
        } else if (_isDropdown(col)) {
          _openDropdown(pos, rows);
        } else {
          _startEdit(pos, rows, initial: ' ');
        }
      default:
        final ch = event.character;
        if (!alt &&
            ch != null &&
            ch.isNotEmpty &&
            ch.codeUnitAt(0) >= 32 &&
            col.editable) {
          if (_isDropdown(col)) {
            _openDropdown(pos, rows);
          } else {
            _startEdit(pos, rows, initial: ch);
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _onEditKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        unawaited(
          _commitEdit(
            _editing != null && _editing!.row >= _rows.length
                ? 'enter'
                : 'down',
          ),
        );
        return KeyEventResult.handled;
      case LogicalKeyboardKey.tab:
        unawaited(_commitEdit(shift ? 'back' : 'tab'));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape:
        _cancelEdit();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        unawaited(_commitEdit('down'));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        unawaited(_commitEdit('up'));
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _openFind({required bool replace}) {
    setState(() {
      _findOpen = true;
      _replaceMode = replace;
      _refreshMatches(_rows);
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _findFocus.requestFocus(),
    );
  }

  Future<void> _syncNow() async {
    final ok = await store.retryPushNow();
    if (mounted) {
      showSnack(
        context,
        ok
            ? 'اتزامنت البيانات مع الخادم ✓'
            : 'لسه ما اتزامنتش — هتتحاول تاني تلقائياً',
      );
      _gridFocus.requestFocus();
    }
  }

  // ── تصدير وقوائم سياق ─────────────────────────────────────────────

  Future<void> _exportSheet(List<Rec> rows) async {
    try {
      await shareXlsx(
        buildSheetWorkbook(store, _sheet, rows),
        '${def.label}_${todayIso()}.xlsx',
      );
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر التصدير: $e');
    }
  }

  Future<void> _exportAll() async {
    try {
      await shareXlsx(buildFullWorkbook(store), fullWorkbookFilename());
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر التصدير: $e');
    }
  }

  Future<void> _contextMenu(CellPos pos, Offset global, List<Rec> rows) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final rec = pos.row < rows.length ? rows[pos.row] : null;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        global & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(
          value: 'edit',
          child: ListTile(
            leading: Icon(Icons.edit_outlined, size: 19),
            title: Text('تحرير الخلية (F2)'),
            dense: true,
          ),
        ),
        PopupMenuItem(
          value: 'copy',
          child: ListTile(
            leading: Icon(Icons.content_copy_outlined, size: 19),
            title: Text('نسخ (Ctrl+C)'),
            dense: true,
          ),
        ),
        PopupMenuItem(
          value: 'paste',
          child: ListTile(
            leading: Icon(Icons.content_paste_outlined, size: 19),
            title: Text('لصق (Ctrl+V)'),
            dense: true,
          ),
        ),
        PopupMenuItem(
          value: 'fill',
          child: ListTile(
            leading: Icon(Icons.vertical_align_bottom_outlined, size: 19),
            title: Text('تعبئة لأسفل (Ctrl+D)'),
            dense: true,
          ),
        ),
        PopupMenuItem(
          value: 'clear',
          child: ListTile(
            leading: Icon(Icons.backspace_outlined, size: 19),
            title: Text('تفريغ قيمة الخلية (Delete)'),
            dense: true,
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: 'open',
          child: ListTile(
            leading: Icon(Icons.open_in_new_outlined, size: 19),
            title: Text('فتح تفاصيل السجل'),
            dense: true,
          ),
        ),
        PopupMenuItem(
          value: 'exportRow',
          child: ListTile(
            leading: Icon(Icons.table_chart_outlined, size: 19),
            title: Text('تصدير الصف Excel'),
            dense: true,
          ),
        ),
        // لا حذف سجل هنا ولا في أي مكان — قرار إنتاج.
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'edit':
        _startEdit(pos, rows);
      case 'copy':
        await _copySelection(rows);
      case 'paste':
        await _paste(rows);
      case 'fill':
        await _fillDown(rows);
      case 'clear':
        await _clearSelection(rows);
      case 'open':
        if (rec != null) openRecordDetail(context, store, _sheet, rec);
      case 'exportRow':
        if (rec != null) {
          try {
            await shareXlsx(
              buildSheetWorkbook(store, _sheet, [rec]),
              '${def.label}_سجل_${intOf(rec, 'id')}.xlsx',
            );
          } catch (e) {
            if (mounted) showSnack(context, 'تعذر التصدير: $e');
          }
        }
    }
    if (mounted && _editing == null) _gridFocus.requestFocus();
  }

  /// قائمة هيدر العمود: فرز + فلتر قيم (checklist) + ضبط العرض.
  Future<void> _headerMenu(SheetColumn col) async {
    final distinct = distinctValues(
      store.list(_sheet).map((r) => _display(col, r)),
    );
    var search = '';
    final selected = {...?_colFilters[col.key]};
    var filtering = _colFilters.containsKey(col.key);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final visible = distinct
              .where(
                (d) =>
                    search.isEmpty ||
                    normalizeForMatch(d.value)
                        .contains(normalizeForMatch(search)),
              )
              .take(200)
              .toList();
          return AlertDialog(
            title: Text(
              '${col.label} — فرز وفلترة',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_upward, size: 16),
                          label: const Text('تصاعدي'),
                          onPressed: () {
                            setState(() {
                              _sortKey = col.key;
                              _sortAsc = true;
                            });
                            Navigator.pop(ctx);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.arrow_downward, size: 16),
                          label: const Text('تنازلي'),
                          onPressed: () {
                            setState(() {
                              _sortKey = col.key;
                              _sortAsc = false;
                            });
                            Navigator.pop(ctx);
                          },
                        ),
                      ),
                      IconButton(
                        tooltip: 'ضبط العرض تلقائياً',
                        icon: const Icon(Icons.width_normal_outlined),
                        onPressed: () {
                          _autoFit(col);
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                  const Divider(),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث في القيم…',
                      isDense: true,
                      prefixIcon: Icon(Icons.search, size: 18),
                    ),
                    onChanged: (v) => setLocal(() => search = v.trim()),
                  ),
                  const SizedBox(height: 6),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final d in visible)
                          CheckboxListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text(
                              d.value.isEmpty ? '(فارغ)' : d.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${d.count} صف',
                              style: const TextStyle(fontSize: 11),
                            ),
                            value: !filtering || selected.contains(d.value),
                            onChanged: (v) => setLocal(() {
                              if (!filtering) {
                                filtering = true;
                                selected
                                  ..clear()
                                  ..addAll(distinct.map((x) => x.value));
                              }
                              if (v == true) {
                                selected.add(d.value);
                              } else {
                                selected.remove(d.value);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() => _colFilters.remove(col.key));
                  Navigator.pop(ctx);
                },
                child: const Text('مسح الفلتر'),
              ),
              FilledButton(
                onPressed: () {
                  setState(() {
                    if (!filtering || selected.length >= distinct.length) {
                      _colFilters.remove(col.key);
                    } else {
                      _colFilters[col.key] = selected;
                    }
                    _sel = const GridSelection.single(CellPos(0, 0));
                  });
                  _syncFormula();
                  Navigator.pop(ctx);
                },
                child: const Text('تطبيق'),
              ),
            ],
          );
        },
      ),
    );
    if (mounted) _gridFocus.requestFocus();
  }

  void _autoFit(SheetColumn col) {
    final texts = [
      col.label,
      for (final r in store.list(_sheet).take(300)) _display(col, r),
    ];
    setState(() => _widths['$_sheet:${col.key}'] = autoFitWidth(texts));
  }

  // ── تسجيل يوم سريع ────────────────────────────────────────────────

  List<Rec> get _bulkWorkers =>
      store.list('workers').where((w) => boolOf(w, 'active')).toList();

  bool get _bulkDirty => _bulkRows.values.any((r) => r.dirty);

  void _loadBulk() {
    _bulkRows.clear();
    for (final w in _bulkWorkers) {
      final wid = intOf(w, 'id');
      final row = _BulkRow();
      row.att = store
          .list('attendances')
          .where(
            (a) => intOf(a, 'workerId') == wid && strOf(a, 'date') == _bulkDate,
          )
          .firstOrNull;
      if (row.att != null) {
        row.day = numOf(row.att!, 'dayWorked') != 0;
        row.night = numOf(row.att!, 'nightWorked') != 0;
      }
      row.adv = store
          .list('advances')
          .where(
            (a) => intOf(a, 'workerId') == wid && strOf(a, 'date') == _bulkDate,
          )
          .firstOrNull;
      if (row.adv != null) row.advance = numOf(row.adv!, 'amount');
      row.ded = store
          .list('deductions')
          .where(
            (d) => intOf(d, 'workerId') == wid && strOf(d, 'date') == _bulkDate,
          )
          .firstOrNull;
      if (row.ded != null) row.deduction = numOf(row.ded!, 'amount');
      _bulkRows[wid] = row;
    }
    _bulkSel = const GridSelection.single(CellPos(0, 1));
    _bulkEditing = null;
  }

  void _enterBulk() {
    if (_editing != null) _cancelEdit();
    setState(() {
      _bulkMode = true;
      _bulkProjectId ??= store.list('projects').isEmpty
          ? null
          : intOf(store.list('projects').first, 'id');
      _loadBulk();
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _bulkFocus.requestFocus(),
    );
  }

  Future<void> _saveBulk() async {
    if (_bulkSaving) return;
    if (!_bulkDirty) {
      showSnack(context, 'لا توجد تغييرات للحفظ في تسجيل اليوم');
      return;
    }
    setState(() => _bulkSaving = true);
    var ops = 0;
    try {
      final project = _bulkProjectId == null
          ? null
          : store.byId('projects', _bulkProjectId);
      for (final w in _bulkWorkers) {
        final wid = intOf(w, 'id');
        final row = _bulkRows[wid];
        if (row == null || !row.dirty) continue;
        final planned = planBulkDayRow(
          BulkDayInput(
            workerId: wid,
            workerName: strOf(w, 'name'),
            workerDayRate: numOf(w, 'workerDayRate'),
            workerNightRate: numOf(w, 'workerNightRate'),
            day: row.day,
            night: row.night,
            advance: row.advance,
            deduction: row.deduction,
          ),
          date: _bulkDate,
          projectId: _bulkProjectId,
          companyDayRate: project == null
              ? 0
              : numOf(project, 'companyDayRate'),
          companyNightRate: project == null
              ? 0
              : numOf(project, 'companyNightRate'),
          fundedBy: _bulkFundedBy,
          paidFrom: _bulkPaidFrom,
          existingAttendance: row.att,
          existingAdvance: row.adv,
          existingDeduction: row.ded,
        );
        for (final op in planned) {
          if (op.isUpdate) {
            await store.updateRecord(op.collection, op.record, op.description);
          } else {
            await store.addRecord(op.collection, op.record, op.description);
          }
          ops++;
        }
        row.dirty = false;
      }
      final ok = await store.pushToCloud('حفظ تسجيل يوم سريع $_bulkDate');
      if (!mounted) return;
      setState(_loadBulk);
      showSnack(
        context,
        ops == 0
            ? 'لا توجد تغييرات للحفظ'
            : ok
            ? 'اتحفظ اليوم ($ops حركة) واتزامن مع الخادم ✓'
            : 'اتحفظ محلياً ($ops حركة) وهيتزامن لما النت يرجع',
      );
      _bulkFocus.requestFocus();
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر حفظ اليوم: $e');
    } finally {
      if (mounted) setState(() => _bulkSaving = false);
    }
  }

  // أعمدة اليوم السريع: 0 عامل، 1 نهارية، 2 سهرة، 3 سلفة، 4 خصم، 5 أجر، 6 حالة
  static const _bulkColWidths = [210.0, 90.0, 90.0, 130.0, 130.0, 130.0, 150.0];
  static const _bulkColLabels = [
    'العامل',
    'نهارية',
    'سهرة',
    'سلفة (ج.م)',
    'خصم (ج.م)',
    'أجر اليوم',
    'الحالة',
  ];

  String _bulkCellText(int row, int col) {
    final workers = _bulkWorkers;
    if (row >= workers.length) return '';
    final w = workers[row];
    final st = _bulkRows[intOf(w, 'id')] ?? _BulkRow();
    return switch (col) {
      0 => '${strOf(w, 'name')} · ${strOf(w, 'role')}',
      1 => st.day ? '✓ 1' : '—',
      2 => st.night ? '✓ 1' : '—',
      3 => st.advance == 0 ? '' : store.number(st.advance),
      4 => st.deduction == 0 ? '' : store.number(st.deduction),
      5 => store.money(
        (st.day ? numOf(w, 'workerDayRate') : 0) +
            (st.night ? numOf(w, 'workerNightRate') : 0),
      ),
      _ =>
        st.dirty
            ? 'معدّل — لسه ما اتحفظش'
            : (st.att != null || st.adv != null || st.ded != null
                  ? 'مسجل ✓'
                  : ''),
    };
  }

  void _bulkToggle(int row, int col) {
    final workers = _bulkWorkers;
    if (row >= workers.length) return;
    final st = _bulkRows[intOf(workers[row], 'id')];
    if (st == null) return;
    setState(() {
      if (col == 1) st.day = !st.day;
      if (col == 2) st.night = !st.night;
      st.dirty = true;
    });
  }

  void _bulkStartEdit(CellPos pos, {String? initial}) {
    if (pos.col == 1 || pos.col == 2) {
      if (initial == null || initial == ' ') {
        _bulkToggle(pos.row, pos.col);
        return;
      }
    }
    if (pos.col < 1 || pos.col > 4) return;
    final workers = _bulkWorkers;
    if (pos.row >= workers.length) return;
    final st = _bulkRows[intOf(workers[pos.row], 'id')] ?? _BulkRow();
    final current = switch (pos.col) {
      1 => st.day ? '1' : '0',
      2 => st.night ? '1' : '0',
      3 => st.advance == 0 ? '' : '${st.advance.toInt()}',
      _ => st.deduction == 0 ? '' : '${st.deduction.toInt()}',
    };
    setState(() {
      _bulkEditing = pos;
      _bulkEditCtrl.text = initial ?? current;
      _bulkEditCtrl.selection = TextSelection(
        baseOffset: initial == null ? 0 : _bulkEditCtrl.text.length,
        extentOffset: _bulkEditCtrl.text.length,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _bulkEditFocus.requestFocus(),
    );
  }

  void _bulkCommitEdit(String move) {
    final pos = _bulkEditing;
    if (pos == null) return;
    final workers = _bulkWorkers;
    final st = pos.row < workers.length
        ? _bulkRows[intOf(workers[pos.row], 'id')]
        : null;
    final v = parseNumberText(_bulkEditCtrl.text.trim());
    if (st != null) {
      if (_bulkEditCtrl.text.trim().isNotEmpty && v == null) {
        showSnack(context, '«${_bulkEditCtrl.text}» مش رقم صالح');
        _bulkEditFocus.requestFocus();
        return;
      }
      setState(() {
        switch (pos.col) {
          case 1:
            st.day = (v ?? 0) != 0;
          case 2:
            st.night = (v ?? 0) != 0;
          case 3:
            st.advance = v ?? 0;
          case 4:
            st.deduction = v ?? 0;
        }
        st.dirty = true;
        _bulkEditing = null;
      });
    } else {
      setState(() => _bulkEditing = null);
    }
    final rc = math.max(1, workers.length);
    final base = GridSelection.single(pos);
    setState(() {
      _bulkSel = switch (move) {
        'down' => base.move(1, 0, rc, 7),
        'up' => base.move(-1, 0, rc, 7),
        'tab' => base.tab(rc, 7),
        'back' => base.tab(rc, 7, backwards: true),
        _ => base,
      };
    });
    _bulkFocus.requestFocus();
  }

  KeyEventResult _onBulkKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_bulkEditing != null ||
        FocusManager.instance.primaryFocus != _bulkFocus) {
      return KeyEventResult.ignored;
    }
    final rc = math.max(1, _bulkWorkers.length);
    const cc = 7;
    final key = event.logicalKey;
    final ctrl =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (ctrl && key == LogicalKeyboardKey.keyS) {
      unawaited(_saveBulk());
      return KeyEventResult.handled;
    }
    void move(GridSelection s) => setState(() => _bulkSel = s);
    switch (key) {
      case LogicalKeyboardKey.arrowDown:
        move(_bulkSel.move(1, 0, rc, cc, extend: shift));
      case LogicalKeyboardKey.arrowUp:
        move(_bulkSel.move(-1, 0, rc, cc, extend: shift));
      case LogicalKeyboardKey.arrowLeft:
        move(_bulkSel.move(0, 1, rc, cc, extend: shift));
      case LogicalKeyboardKey.arrowRight:
        move(_bulkSel.move(0, -1, rc, cc, extend: shift));
      case LogicalKeyboardKey.tab:
        move(_bulkSel.tab(rc, cc, backwards: shift));
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        move(_bulkSel.move(shift ? -1 : 1, 0, rc, cc));
      case LogicalKeyboardKey.home:
        move(_bulkSel.home(rc, cc, extend: shift));
      case LogicalKeyboardKey.end:
        move(_bulkSel.end(rc, cc, extend: shift));
      case LogicalKeyboardKey.pageDown:
        move(_bulkSel.page(rc, cc, down: true, extend: shift));
      case LogicalKeyboardKey.pageUp:
        move(_bulkSel.page(rc, cc, down: false, extend: shift));
      case LogicalKeyboardKey.f2:
        _bulkStartEdit(_bulkSel.active);
      case LogicalKeyboardKey.space:
        _bulkStartEdit(_bulkSel.active, initial: ' ');
      case LogicalKeyboardKey.delete:
        final pos = _bulkSel.active;
        final workers = _bulkWorkers;
        if (pos.row < workers.length && pos.col >= 1 && pos.col <= 4) {
          final st = _bulkRows[intOf(workers[pos.row], 'id')];
          if (st != null) {
            setState(() {
              switch (pos.col) {
                case 1:
                  st.day = false;
                case 2:
                  st.night = false;
                case 3:
                  st.advance = 0;
                case 4:
                  st.deduction = 0;
              }
              st.dirty = true;
            });
          }
        }
      default:
        final ch = event.character;
        if (!ctrl &&
            ch != null &&
            ch.isNotEmpty &&
            ch.codeUnitAt(0) >= 32 &&
            _bulkSel.active.col >= 1 &&
            _bulkSel.active.col <= 4) {
          _bulkStartEdit(_bulkSel.active, initial: ch);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _onBulkEditKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        _bulkCommitEdit('down');
        return KeyEventResult.handled;
      case LogicalKeyboardKey.tab:
        _bulkCommitEdit(shift ? 'back' : 'tab');
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        _bulkCommitEdit('down');
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        _bulkCommitEdit('up');
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape:
        setState(() => _bulkEditing = null);
        _bulkFocus.requestFocus();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  // ── الواجهة ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final rows = _rows;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Material(
            color: dark ? const Color(0xFF0E1830) : const Color(0xFFF3F6F3),
            child: Focus(
              focusNode: _bulkMode ? _bulkFocus : _gridFocus,
              autofocus: true,
              onKeyEvent: _bulkMode ? _onBulkKey : _onGridKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_bulkMode) ...[
                    _bulkHeader(dark),
                    Expanded(child: _bulkGrid(dark)),
                    _bulkStatusBar(dark),
                  ] else ...[
                    _toolbar(rows, dark),
                    _formulaBar(rows, dark),
                    if (_findOpen) _findBar(dark),
                    Expanded(child: _grid(rows, dark)),
                    _statusBar(rows, dark),
                  ],
                  _sheetTabs(dark),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _toolBtn(
    IconData icon,
    String label,
    String tooltip,
    VoidCallback? onPressed, {
    bool active = false,
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: TextButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 17),
          label: Text(label, style: const TextStyle(fontSize: 12)),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: active
                ? _excelGreen.withValues(alpha: 0.16)
                : null,
            foregroundColor: active ? _excelGreen : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
    );
  }

  (String, IconData, Color) get _syncInfo {
    final pending = store.pendingChanges;
    return switch (store.syncStatus) {
      SyncStatus.connected when pending > 0 => (
        'بيترفع ${store.number(pending)}…',
        Icons.cloud_upload_outlined,
        DortmunColors.amberDark,
      ),
      SyncStatus.connected => (
        'متصل ✓',
        Icons.cloud_done_outlined,
        _excelGreen,
      ),
      SyncStatus.syncing => ('جارٍ الرفع…', Icons.sync, DortmunColors.blue),
      SyncStatus.offline => (
        pending > 0 ? 'أوفلاين — ${store.number(pending)} مستني' : 'أوفلاين',
        Icons.cloud_off_outlined,
        DortmunColors.amberDark,
      ),
      SyncStatus.error => (
        pending > 0
            ? 'خطأ رفع — ${store.number(pending)} ما وصلش'
            : 'خطأ مزامنة',
        Icons.cloud_off_outlined,
        DortmunColors.rose,
      ),
      SyncStatus.localOnly => (
        'محلي فقط',
        Icons.phone_android_outlined,
        DortmunColors.slate,
      ),
    };
  }

  Widget _toolbar(List<Rec> rows, bool dark) {
    final (syncLabel, syncIcon, syncColor) = _syncInfo;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF12203C) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: dark ? const Color(0xFF2A3A5C) : const Color(0xFFD9E3D9),
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Icon(Icons.table_chart, color: _excelGreen, size: 19),
            const SizedBox(width: 5),
            Text(
              def.label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            const SizedBox(width: 10),
            _toolBtn(
              Icons.playlist_add_outlined,
              'صف جديد',
              'الانتقال للصف الشبحي للإدخال (Ctrl+N)',
              _goGhostRow,
            ),
            _toolBtn(
              Icons.bolt_outlined,
              'تسجيل يوم سريع',
              'حضور وسهرة وسلفة وخصم لكل عامل في شاشة واحدة',
              _enterBulk,
            ),
            const VerticalDivider(width: 14, indent: 8, endIndent: 8),
            _toolBtn(
              Icons.undo_outlined,
              'تراجع',
              'التراجع عن آخر تعديل خلايا (Ctrl+Z)${_undo.nextLabel == null ? '' : ' — ${_undo.nextLabel}'}',
              _undo.canUndo ? () => unawaited(_undoLast()) : null,
            ),
            _toolBtn(
              Icons.content_copy_outlined,
              'نسخ',
              'نسخ التحديد TSV (Ctrl+C)',
              () => unawaited(_copySelection(rows)),
            ),
            _toolBtn(
              Icons.content_paste_outlined,
              'لصق',
              'لصق TSV من Excel أو من هنا (Ctrl+V)',
              () => unawaited(_paste(rows)),
            ),
            _toolBtn(
              Icons.vertical_align_bottom_outlined,
              'تعبئة لأسفل',
              'نسخ الصف الأعلى لباقي التحديد (Ctrl+D)',
              () => unawaited(_fillDown(rows)),
            ),
            const VerticalDivider(width: 14, indent: 8, endIndent: 8),
            _toolBtn(
              Icons.search_outlined,
              'بحث',
              'بحث داخل الشيت (Ctrl+F)',
              () => _openFind(replace: false),
            ),
            _toolBtn(
              Icons.find_replace_outlined,
              'استبدال',
              'بحث واستبدال (Ctrl+H)',
              () => _openFind(replace: true),
            ),
            const VerticalDivider(width: 14, indent: 8, endIndent: 8),
            _toolBtn(
              Icons.download_outlined,
              'تصدير الشيت',
              'تصدير الصفوف الظاهرة Excel',
              () => unawaited(_exportSheet(rows)),
            ),
            _toolBtn(
              Icons.folder_zip_outlined,
              'تصدير الكل',
              'تصدير كل البيانات Excel',
              () => unawaited(_exportAll()),
            ),
            const VerticalDivider(width: 14, indent: 8, endIndent: 8),
            Tooltip(
              message: 'حالة المزامنة — دوس للمزامنة دلوقتي (Ctrl+S)',
              child: TextButton.icon(
                onPressed: () => unawaited(_syncNow()),
                icon: Icon(syncIcon, size: 17, color: syncColor),
                label: Text(
                  syncLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: syncColor,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formulaBar(List<Rec> rows, bool dark) {
    final pos = _sel.active;
    final col = def.columns[pos.col.clamp(0, def.columns.length - 1)];
    final months = <String>{
      for (final r in store.list(_sheet))
        if (_dateOf(r).length >= 7) _dateOf(r).substring(0, 7),
    }.toList()..sort((a, b) => b.compareTo(a));
    final border = dark ? const Color(0xFF2A3A5C) : const Color(0xFFD9E3D9);
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF101D36) : const Color(0xFFFAFCFA),
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(4),
              color: dark ? const Color(0xFF0A1428) : Colors.white,
            ),
            child: Text(
              pos.address,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
              textDirection: TextDirection.ltr,
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'fx',
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w700,
              color: _excelGreen,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is! KeyDownEvent) return KeyEventResult.ignored;
                if (event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter) {
                  unawaited(_commitFormula(rows));
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.escape) {
                  _formulaFocus.unfocus();
                  _syncFormula();
                  _gridFocus.requestFocus();
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.tab) {
                  unawaited(_commitFormula(rows, moveTab: true));
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _formulaCtrl,
                focusNode: _formulaFocus,
                enabled: col.editable,
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: col.editable
                      ? 'قيمة ${col.label} — Enter للحفظ'
                      : '${col.label} — محسوبة، للقراءة فقط',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: BorderSide(color: border),
                  ),
                ),
                onSubmitted: (_) => unawaited(_commitFormula(rows)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 180,
            child: TextField(
              style: const TextStyle(fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'بحث في كل الخلايا…',
                prefixIcon: const Icon(Icons.search, size: 17),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide(color: border),
                ),
              ),
              onChanged: (v) => setState(() {
                _query = v.trim();
                _sel = const GridSelection.single(CellPos(0, 0));
                if (_findOpen) _refreshMatches(_rows);
              }),
            ),
          ),
          const SizedBox(width: 8),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: months.contains(_month) ? _month : '',
              isDense: true,
              style: TextStyle(
                fontSize: 12.5,
                color: dark ? Colors.white : Colors.black87,
              ),
              items: [
                const DropdownMenuItem(value: '', child: Text('كل الشهور')),
                for (final m in months)
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
              onChanged: (v) => setState(() {
                _month = v ?? '';
                _sel = const GridSelection.single(CellPos(0, 0));
              }),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _commitFormula(List<Rec> rows, {bool moveTab = false}) async {
    final pos = _sel.active;
    final col = def.columns[pos.col];
    if (!col.editable) return;
    final parsed = parseCellInput(
      _formulaCtrl.text,
      _kindOf(col),
      options: _optionsOf(
        col,
        record: pos.row < rows.length ? rows[pos.row] : null,
      ),
    );
    if (!parsed.ok) {
      showSnack(context, parsed.error ?? 'قيمة غير صالحة');
      _formulaFocus.requestFocus();
      return;
    }
    await _commitValue(pos, col, parsed.value, rows);
    if (!mounted) return;
    if (moveTab) {
      _setSelection(
        GridSelection.single(pos).tab(_gridRowCount(_rows), def.columns.length),
        _rows,
      );
    }
    _gridFocus.requestFocus();
  }

  Widget _findBar(bool dark) {
    final border = dark ? const Color(0xFF2A3A5C) : const Color(0xFFD9E3D9);
    InputDecoration deco(String hint) => InputDecoration(
      isDense: true,
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: border),
      ),
    );
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF16263F) : const Color(0xFFFFF8E1),
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 17, color: _excelGreen),
          const SizedBox(width: 6),
          SizedBox(
            width: 200,
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    HardwareKeyboard.instance.isControlPressed &&
                    event.logicalKey == LogicalKeyboardKey.keyH) {
                  setState(() => _replaceMode = true);
                  return KeyEventResult.handled;
                }
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  setState(() => _findOpen = false);
                  _gridFocus.requestFocus();
                  return KeyEventResult.handled;
                }
                if (event is KeyDownEvent &&
                    (event.logicalKey == LogicalKeyboardKey.enter ||
                        event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
                  _gotoMatch(
                    backwards: HardwareKeyboard.instance.isShiftPressed,
                  );
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _findCtrl,
                focusNode: _findFocus,
                style: const TextStyle(fontSize: 12.5),
                decoration: deco('ابحث عن…'),
                onChanged: (_) => setState(() => _refreshMatches(_rows)),
                onSubmitted: (_) => _gotoMatch(),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _findCtrl.text.isEmpty
                ? ''
                : '${store.number(_matches.length)} نتيجة',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          IconButton(
            tooltip: 'النتيجة اللي قبلها',
            icon: const Icon(Icons.keyboard_arrow_up, size: 19),
            visualDensity: VisualDensity.compact,
            onPressed: () => _gotoMatch(backwards: true),
          ),
          IconButton(
            tooltip: 'النتيجة اللي بعدها (Enter)',
            icon: const Icon(Icons.keyboard_arrow_down, size: 19),
            visualDensity: VisualDensity.compact,
            onPressed: () => _gotoMatch(),
          ),
          if (_replaceMode) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 200,
              child: TextField(
                controller: _replaceCtrl,
                style: const TextStyle(fontSize: 12.5),
                decoration: deco('استبدل بـ…'),
                onSubmitted: (_) => unawaited(_replace(all: false)),
              ),
            ),
            TextButton(
              onPressed: () => unawaited(_replace(all: false)),
              child: const Text('استبدال', style: TextStyle(fontSize: 12.5)),
            ),
            TextButton(
              onPressed: () => unawaited(_replace(all: true)),
              child: const Text(
                'استبدال الكل',
                style: TextStyle(fontSize: 12.5),
              ),
            ),
          ],
          const Spacer(),
          IconButton(
            tooltip: 'إغلاق (Esc)',
            icon: const Icon(Icons.close, size: 18),
            visualDensity: VisualDensity.compact,
            onPressed: () {
              setState(() => _findOpen = false);
              _gridFocus.requestFocus();
            },
          ),
        ],
      ),
    );
  }

  // ── الشبكة ────────────────────────────────────────────────────────

  bool _onScrollSync(ScrollNotification n, ScrollController other) {
    if (_syncingScroll || n is! ScrollUpdateNotification) return false;
    if (!other.hasClients) return false;
    _syncingScroll = true;
    other.jumpTo(
      n.metrics.pixels.clamp(
        other.position.minScrollExtent,
        other.position.maxScrollExtent,
      ),
    );
    _syncingScroll = false;
    return false;
  }

  Widget _grid(List<Rec> rows, bool dark) {
    final cols = def.columns;
    final widths = [for (final c in cols) _colWidth(c)];
    final frozenW = _rowNumWidth + widths.first;
    final restW = widths.skip(1).fold<double>(0, (s, w) => s + w);
    final line = dark ? const Color(0xFF24365A) : const Color(0xFFDCE5DC);
    final matchSet = _findOpen ? _matches.toSet() : const <CellPos>{};

    Widget headerCell(int ci) {
      final col = cols[ci];
      final isActiveCol = _sel.minCol <= ci && ci <= _sel.maxCol;
      final filtered = _colFilters.containsKey(col.key);
      return Stack(
        children: [
          GestureDetector(
            onTap: () {
              _setSelection(_sel.selectColumn(ci, rows.length), rows);
              _gridFocus.requestFocus();
            },
            onDoubleTap: () => _autoFit(col),
            child: Container(
              width: widths[ci],
              height: _headerHeight,
              padding: const EdgeInsets.fromLTRB(10, 2, 6, 2),
              decoration: BoxDecoration(
                color: isActiveCol
                    ? _excelGreen
                    : _excelGreen.withValues(alpha: dark ? 0.75 : 0.88),
                border: Border(
                  left: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                  bottom: BorderSide(color: line),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    columnLetter(ci),
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w700,
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${col.label}${_sortKey == col.key ? (_sortAsc ? ' ▲' : ' ▼') : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.15,
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => unawaited(_headerMenu(col)),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            filtered
                                ? Icons.filter_alt
                                : Icons.filter_alt_outlined,
                            size: 14,
                            color: filtered
                                ? const Color(0xFFFFD54F)
                                : Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // مقبض تغيير العرض على الحافة الشمال (آخر العمود في RTL)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 8,
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) => setState(() {
                  final w = (_colWidth(col) - d.delta.dx).clamp(48.0, 460.0);
                  _widths['$_sheet:${col.key}'] = w;
                }),
                onDoubleTap: () => _autoFit(col),
              ),
            ),
          ),
        ],
      );
    }

    Widget cornerAndFirstHeader() => Row(
      children: [
        GestureDetector(
          onTap: () {
            _setSelection(_sel.selectAll(rows.length, cols.length), rows);
            _gridFocus.requestFocus();
          },
          child: Container(
            width: _rowNumWidth,
            height: _headerHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _excelGreen.withValues(alpha: dark ? 0.6 : 0.75),
              border: Border(
                left: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                bottom: BorderSide(color: line),
              ),
            ),
            child: const Icon(Icons.select_all, size: 16, color: Colors.white),
          ),
        ),
        headerCell(0),
      ],
    );

    Widget dataCell(int r, int ci) {
      final col = cols[ci];
      final pos = CellPos(r, ci);
      final isGhost = r >= rows.length;
      final rec = isGhost ? null : rows[r];
      final isActive = pos == _sel.active;
      final inSel = _sel.contains(r, ci);
      final isMatch = matchSet.contains(pos);
      final zebra = r.isOdd;
      Color? bg;
      if (isMatch) {
        bg = const Color(0xFFFFF59D).withValues(alpha: dark ? 0.35 : 0.9);
      } else if (inSel && !isActive) {
        bg = _excelGreen.withValues(alpha: dark ? 0.28 : 0.16);
      } else if (isGhost) {
        bg = _excelGreen.withValues(alpha: dark ? 0.10 : 0.06);
      } else if (zebra) {
        bg = dark ? const Color(0xFF12203C) : const Color(0xFFF1F7F1);
      }
      final editing = _editing == pos;
      Widget content;
      if (editing) {
        content = Row(
          children: [
            Expanded(
              child: Focus(
                onKeyEvent: _onEditKey,
                child: TextField(
                  controller: _editCtrl,
                  focusNode: _editFocus,
                  style: const TextStyle(fontSize: 12.5),
                  keyboardType:
                      (col.type == ColType.number || col.type == ColType.money)
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: dark ? const Color(0xFF0A1428) : Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    border: InputBorder.none,
                  ),
                  onSubmitted: (_) => unawaited(_commitEdit('down')),
                  onTapOutside: (_) => unawaited(_commitEdit('none')),
                ),
              ),
            ),
            if (col.type == ColType.date)
              InkWell(
                onTap: () async {
                  final d = await pickDate(
                    context,
                    parseDateText(_editCtrl.text) ?? todayIso(),
                  );
                  if (d != null && mounted) {
                    _editCtrl.text = d;
                    await _commitEdit('down');
                  }
                },
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(
                    Icons.calendar_month_outlined,
                    size: 16,
                    color: _excelGreen,
                  ),
                ),
              ),
          ],
        );
      } else {
        var text = isGhost
            ? (_ghost[col.key] == null
                  ? (ci == _firstEditableCol() && !_ghostHasValues
                        ? 'صف جديد — اكتب هنا وTab للتنقل، Enter للحفظ'
                        : '')
                  : _valueEditText(col, _ghost[col.key], null))
            : _display(col, rec!);
        if (isGhost &&
            col.type == ColType.date &&
            _ghost[col.key] == null &&
            ci != _firstEditableCol()) {
          text = todayIso();
        }
        final numeric = col.type == ColType.money || col.type == ColType.number;
        content = Row(
          children: [
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: numeric ? TextAlign.left : TextAlign.right,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.1,
                  fontStyle: isGhost ? FontStyle.italic : null,
                  color: !col.editable
                      ? DortmunColors.blue
                      : isGhost && _ghost[col.key] == null
                      ? (dark ? Colors.white38 : Colors.black38)
                      : null,
                  fontWeight: !col.editable ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
            if (isActive && _isDropdown(col))
              InkWell(
                onTap: () => unawaited(_openDropdown(pos, rows)),
                child: const Icon(
                  Icons.arrow_drop_down,
                  size: 17,
                  color: _excelGreen,
                ),
              ),
          ],
        );
      }
      return GestureDetector(
        onDoubleTap: () {
          _setSelection(GridSelection.single(pos), rows, ensureVisible: false);
          _startEdit(pos, rows);
        },
        onSecondaryTapDown: (d) {
          if (!_sel.contains(r, ci)) {
            _setSelection(
              GridSelection.single(pos),
              rows,
              ensureVisible: false,
            );
          }
          unawaited(_contextMenu(pos, d.globalPosition, rows));
        },
        child: Container(
          key: isActive ? _activeCellKey : null,
          width: widths[ci],
          height: _rowH,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(
            color: bg,
            border: isActive
                ? Border.all(color: _excelGreen, width: 2)
                : Border(
                    left: BorderSide(color: line),
                    bottom: BorderSide(color: line),
                    top: isGhost
                        ? const BorderSide(color: _excelGreen, width: 1.4)
                        : BorderSide.none,
                  ),
          ),
          child: content,
        ),
      );
    }

    Widget rowNumberCell(int r) {
      final isGhost = r >= rows.length;
      final inSel = r >= _sel.minRow && r <= _sel.maxRow;
      return GestureDetector(
        onDoubleTap: () {
          if (!isGhost) openRecordDetail(context, store, _sheet, rows[r]);
        },
        onSecondaryTapDown: (d) {
          _setSelection(
            GridSelection.single(CellPos(r, _sel.active.col)),
            rows,
            ensureVisible: false,
          );
          unawaited(
            _contextMenu(CellPos(r, _sel.active.col), d.globalPosition, rows),
          );
        },
        child: Container(
          width: _rowNumWidth,
          height: _rowH,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: inSel
                ? _excelGreen.withValues(alpha: dark ? 0.45 : 0.30)
                : (dark ? const Color(0xFF16263F) : const Color(0xFFE8F0E8)),
            border: Border(
              left: BorderSide(color: line),
              bottom: BorderSide(color: line),
            ),
          ),
          child: isGhost
              ? (_ghostHasValues
                    ? InkWell(
                        onTap: () =>
                            unawaited(_createFromGhost(selectNew: true)),
                        child: const Tooltip(
                          message: 'حفظ الصف الجديد',
                          child: Icon(
                            Icons.check_circle,
                            size: 18,
                            color: _excelGreen,
                          ),
                        ),
                      )
                    : const Icon(Icons.add, size: 16, color: _excelGreen))
              : Text(
                  store.number(r + 1),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      );
    }

    final itemCount = rows.length + 1;
    return Column(
      children: [
        // الهيدر المجمّد
        Row(
          children: [
            SizedBox(width: frozenW, child: cornerAndFirstHeader()),
            Expanded(
              child: SingleChildScrollView(
                controller: _hHeader,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  width: restW,
                  child: Row(
                    children: [
                      for (var ci = 1; ci < cols.length; ci++) headerCell(ci),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        // الجسم: عمود أول مجمّد + باقي الأعمدة بتمرير أفقي، وعمودي متزامن
        Expanded(
          child: Listener(
            key: _gridBodyKey,
            onPointerDown: (e) => _onBodyPointerDown(e, rows),
            onPointerMove: (e) => _onBodyPointerMove(e, rows),
            onPointerUp: (_) => _dragging = false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: frozenW,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) => _onScrollSync(n, _vScroll),
                    child: ListView.builder(
                      controller: _vFrozen,
                      itemExtent: _rowH,
                      itemCount: itemCount,
                      itemBuilder: (_, r) =>
                          Row(children: [rowNumberCell(r), dataCell(r, 0)]),
                    ),
                  ),
                ),
                Expanded(
                  child: Scrollbar(
                    controller: _hScroll,
                    thumbVisibility: true,
                    scrollbarOrientation: ScrollbarOrientation.bottom,
                    child: SingleChildScrollView(
                      controller: _hScroll,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: restW,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (n) {
                            _onScrollSync(n, _hHeader);
                            _onScrollSync(n, _hTotals);
                            return false;
                          },
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (n) => _onScrollSync(n, _vFrozen),
                            child: ListView.builder(
                              controller: _vScroll,
                              itemExtent: _rowH,
                              itemCount: itemCount,
                              itemBuilder: (_, r) => Row(
                                children: [
                                  for (var ci = 1; ci < cols.length; ci++)
                                    dataCell(r, ci),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _totalsRow(rows, widths, frozenW, restW, dark, line),
      ],
    );
  }

  Widget _totalsRow(
    List<Rec> rows,
    List<double> widths,
    double frozenW,
    double restW,
    bool dark,
    Color line,
  ) {
    final cols = def.columns;
    Widget totalCell(int ci) {
      final col = cols[ci];
      final numeric = col.type == ColType.money || col.type == ColType.number;
      final text = numeric
          ? store.money(
              rows.fold<double>(
                0,
                (s, r) =>
                    s +
                    ((cellRawValue(store, col, r) as num?)?.toDouble() ?? 0),
              ),
            )
          : (ci == 0 ? 'الإجمالي' : '');
      return Container(
        width: widths[ci],
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF2A2410) : const Color(0xFFFEF3C7),
          border: Border(
            left: BorderSide(color: line),
            top: const BorderSide(color: _excelGreen, width: 1.6),
          ),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: numeric ? TextAlign.left : TextAlign.right,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900),
        ),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: frozenW,
          child: Row(
            children: [
              Container(
                width: _rowNumWidth,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF2A2410)
                      : const Color(0xFFFEF3C7),
                  border: Border(
                    left: BorderSide(color: line),
                    top: const BorderSide(color: _excelGreen, width: 1.6),
                  ),
                ),
                child: const Text(
                  'Σ',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                ),
              ),
              totalCell(0),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _hTotals,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: SizedBox(
              width: restW,
              child: Row(
                children: [
                  for (var ci = 1; ci < cols.length; ci++) totalCell(ci),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// الخلية تحت مؤشر الفأرة (col = -1 لرقم الصف). RTL: من الحافة اليمين.
  CellPos? _cellAt(Offset global, List<Rec> rows) {
    final box = _gridBodyKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final local = box.globalToLocal(global);
    final vOff = _vScroll.hasClients ? _vScroll.offset : 0.0;
    final row = ((local.dy + vOff) / _rowH).floor();
    if (row < 0 || row > rows.length) return null;
    final fromRight = box.size.width - local.dx;
    if (fromRight < _rowNumWidth) return CellPos(row, -1);
    final w0 = _colWidth(def.columns[0]);
    if (fromRight < _rowNumWidth + w0) return CellPos(row, 0);
    var dist =
        fromRight -
        _rowNumWidth -
        w0 +
        (_hScroll.hasClients ? _hScroll.offset : 0.0);
    for (var ci = 1; ci < def.columns.length; ci++) {
      final w = _colWidth(def.columns[ci]);
      if (dist < w) return CellPos(row, ci);
      dist -= w;
    }
    return CellPos(row, def.columns.length - 1);
  }

  void _onBodyPointerDown(PointerDownEvent e, List<Rec> rows) {
    if (e.buttons & kSecondaryMouseButton != 0) return;
    final cell = _cellAt(e.position, rows);
    if (cell == null) return;
    if (_editing != null) {
      if (cell == _editing) return;
      unawaited(_commitEdit('none'));
    }
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (cell.col < 0) {
      _setSelection(
        _sel.selectRow(cell.row, def.columns.length),
        rows,
        ensureVisible: false,
      );
    } else if (shift) {
      _setSelection(
        GridSelection(_sel.anchor, cell),
        rows,
        ensureVisible: false,
      );
    } else {
      _setSelection(GridSelection.single(cell), rows, ensureVisible: false);
    }
    _dragging = cell.col >= 0;
    _gridFocus.requestFocus();
  }

  void _onBodyPointerMove(PointerMoveEvent e, List<Rec> rows) {
    if (!_dragging || e.buttons & kPrimaryMouseButton == 0) return;
    final cell = _cellAt(e.position, rows);
    if (cell == null || cell.col < 0 || cell == _sel.active) return;
    _setSelection(GridSelection(_sel.anchor, cell), rows, ensureVisible: false);
  }

  Widget _statusBar(List<Rec> rows, bool dark) {
    final values = <Object?>[
      for (final pos in _sel.cells)
        if (pos.row < rows.length)
          cellRawValue(store, def.columns[pos.col], rows[pos.row])
        else
          _ghost[def.columns[pos.col].key],
    ];
    final stats = selectionStats(values);
    final (syncLabel, syncIcon, syncColor) = _syncInfo;
    final style = const TextStyle(fontSize: 12, fontWeight: FontWeight.w800);
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(color: _excelGreen),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Icon(Icons.table_chart, color: Colors.white, size: 15),
            const SizedBox(width: 6),
            Text(
              'جاهز · ${_sel.active.address} · ${store.number(rows.length)} من ${store.number(store.list(_sheet).length)} صف',
              style: style.copyWith(color: Colors.white),
            ),
            if (_sel.cellCount > 1) ...[
              const SizedBox(width: 16),
              Text(
                'محدد ${store.number(_sel.cellCount)} خلية',
                style: style.copyWith(color: Colors.white),
              ),
            ],
            if (stats.hasNumeric) ...[
              const SizedBox(width: 16),
              Text(
                'المجموع: ${store.money(stats.sum)}',
                style: style.copyWith(color: Colors.white),
              ),
              const SizedBox(width: 16),
              Text(
                'المتوسط: ${store.money(stats.average)}',
                style: style.copyWith(color: Colors.white),
              ),
              const SizedBox(width: 16),
              Text(
                'عدد الأرقام: ${store.number(stats.numericCount)}',
                style: style.copyWith(color: Colors.white),
              ),
            ],
            if (_ghostHasValues) ...[
              const SizedBox(width: 16),
              TextButton.icon(
                onPressed: () => unawaited(_createFromGhost(selectNew: true)),
                icon: const Icon(
                  Icons.check_circle,
                  size: 15,
                  color: Colors.white,
                ),
                label: const Text(
                  'حفظ الصف الجديد',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
            const SizedBox(width: 16),
            Icon(syncIcon, size: 15, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              store.pendingChanges > 0
                  ? '$syncLabel — ${store.number(store.pendingChanges)} تغيير معلّق'
                  : syncLabel,
              style: style.copyWith(color: Colors.white),
            ),
            if (syncColor == DortmunColors.rose &&
                store.lastSyncError != null) ...[
              const SizedBox(width: 10),
              Text(
                store.lastSyncError!,
                style: style.copyWith(color: const Color(0xFFFFCDD2)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sheetTabs(bool dark) {
    final defs = sheetDefs();
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0A1428) : const Color(0xFFE4EDE4),
        border: Border(
          top: BorderSide(
            color: dark ? const Color(0xFF2A3A5C) : const Color(0xFFC8D8C8),
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final d in defs) _sheetTab(d, dark),
            const SizedBox(width: 6),
            _bulkTab(dark),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }

  Widget _sheetTab(SheetDef d, bool dark) {
    final active = !_bulkMode && _sheet == d.collection;
    final count = store.list(d.collection).length;
    return InkWell(
      onTap: () => _switchSheet(d.collection),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? (dark ? const Color(0xFF12203C) : Colors.white)
              : Colors.transparent,
          border: Border(
            top: BorderSide(
              color: active ? _excelGreen : Colors.transparent,
              width: 3,
            ),
            left: BorderSide(
              color: dark ? const Color(0xFF24365A) : const Color(0xFFC8D8C8),
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              d.label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                color: active ? _excelGreen : null,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 5),
              Text(
                store.number(count),
                style: TextStyle(
                  fontSize: 10.5,
                  color: dark ? Colors.white54 : Colors.black45,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bulkTab(bool dark) {
    return InkWell(
      onTap: _enterBulk,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _bulkMode
              ? (dark ? const Color(0xFF12203C) : Colors.white)
              : DortmunColors.amber.withValues(alpha: 0.18),
          border: Border(
            top: BorderSide(
              color: _bulkMode ? DortmunColors.amberDark : Colors.transparent,
              width: 3,
            ),
            left: BorderSide(
              color: dark ? const Color(0xFF24365A) : const Color(0xFFC8D8C8),
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt, size: 15, color: DortmunColors.amberDark),
            const SizedBox(width: 4),
            Text(
              'تسجيل يوم سريع',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: _bulkMode ? DortmunColors.amberDark : null,
              ),
            ),
            if (_bulkDirty) ...[
              const SizedBox(width: 5),
              const Icon(Icons.circle, size: 8, color: DortmunColors.rose),
            ],
          ],
        ),
      ),
    );
  }

  // ── واجهة تسجيل يوم سريع ──────────────────────────────────────────

  Widget _bulkHeader(bool dark) {
    final border = dark ? const Color(0xFF2A3A5C) : const Color(0xFFD9E3D9);
    void guardDirty(VoidCallback change) {
      if (_bulkDirty) {
        showSnack(
          context,
          'فيه تعديلات لسه ما اتحفظتش — احفظ اليوم الأول (Ctrl+S)',
        );
        return;
      }
      change();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF12203C) : Colors.white,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Icon(Icons.bolt, color: DortmunColors.amberDark, size: 20),
            const SizedBox(width: 6),
            const Text(
              'تسجيل يوم سريع',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
            const SizedBox(width: 14),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month_outlined, size: 16),
              label: Text(_bulkDate, style: const TextStyle(fontSize: 12.5)),
              onPressed: () => guardDirty(() async {
                final d = await pickDate(context, _bulkDate);
                if (d != null && mounted) {
                  setState(() {
                    _bulkDate = d;
                    _loadBulk();
                  });
                  _bulkFocus.requestFocus();
                }
              }),
            ),
            const SizedBox(width: 8),
            DropdownButtonHideUnderline(
              child: DropdownButton<int?>(
                value: _bulkProjectId,
                hint: const Text('المشروع', style: TextStyle(fontSize: 12.5)),
                isDense: true,
                style: TextStyle(
                  fontSize: 12.5,
                  color: dark ? Colors.white : Colors.black87,
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('بدون مشروع'),
                  ),
                  for (final p in store.list('projects'))
                    DropdownMenuItem<int?>(
                      value: intOf(p, 'id'),
                      child: Text(strOf(p, 'name')),
                    ),
                ],
                onChanged: (v) => guardDirty(() {
                  setState(() {
                    _bulkProjectId = v;
                    _loadBulk();
                  });
                  _bulkFocus.requestFocus();
                }),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'السلف من حساب:',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 4),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _bulkFundedBy,
                isDense: true,
                style: TextStyle(
                  fontSize: 12.5,
                  color: dark ? Colors.white : Colors.black87,
                ),
                items: [
                  for (final id in custodianIds.where((c) => c != 'other'))
                    DropdownMenuItem(
                      value: id,
                      child: Text(custodianNames[id]!),
                    ),
                ],
                onChanged: (v) =>
                    setState(() => _bulkFundedBy = v ?? _bulkFundedBy),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _bulkPaidFrom,
                isDense: true,
                style: TextStyle(
                  fontSize: 12.5,
                  color: dark ? Colors.white : Colors.black87,
                ),
                items: const [
                  DropdownMenuItem(value: 'pocket', child: Text('من الجيب')),
                  DropdownMenuItem(
                    value: 'vodafone',
                    child: Text('فودافون كاش'),
                  ),
                ],
                onChanged: (v) =>
                    setState(() => _bulkPaidFrom = v ?? _bulkPaidFrom),
              ),
            ),
            const SizedBox(width: 14),
            FilledButton.icon(
              onPressed: _bulkSaving ? null : () => unawaited(_saveBulk()),
              icon: _bulkSaving
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_upload_outlined, size: 17),
              label: Text(
                _bulkDirty ? 'حفظ اليوم (Ctrl+S)' : 'حفظ اليوم',
                style: const TextStyle(fontSize: 12.5),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _bulkDirty ? _excelGreen : null,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                minimumSize: const Size(0, 34),
              ),
            ),
            const SizedBox(width: 8),
            _toolBtn(
              Icons.download_outlined,
              'كشف اليوم',
              'تصدير تقرير اليوم Excel',
              () async {
                try {
                  await shareXlsx(
                    buildDayReport(store, _bulkDate, projectId: _bulkProjectId),
                    'كشف_اليوم_$_bulkDate.xlsx',
                  );
                } catch (e) {
                  if (mounted) showSnack(context, 'تعذر التصدير: $e');
                }
              },
            ),
            _toolBtn(
              Icons.table_chart_outlined,
              'رجوع للشيتات',
              'رجوع لشبكة الإكسيل',
              () {
                setState(() => _bulkMode = false);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _gridFocus.requestFocus(),
                );
              },
            ),
            const SizedBox(width: 10),
            const Text(
              'مسافة = تبديل نهارية/سهرة · اكتب المبلغ وTab · Enter للي بعده',
              style: TextStyle(fontSize: 11.5, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bulkGrid(bool dark) {
    final workers = _bulkWorkers;
    final line = dark ? const Color(0xFF24365A) : const Color(0xFFDCE5DC);
    final totalW =
        _rowNumWidth + _bulkColWidths.fold<double>(0, (s, w) => s + w);
    if (workers.isEmpty) {
      return const Center(
        child: EmptyState(
          'لا يوجد عمال نشطون — أضف العمال من شيت «دليل العمال» الأول',
          icon: Icons.groups_outlined,
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: totalW,
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: _rowNumWidth,
                  height: _headerHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: DortmunColors.amberDark.withValues(alpha: 0.85),
                    border: Border(
                      left: BorderSide(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                      bottom: BorderSide(color: line),
                    ),
                  ),
                  child: const Text(
                    '#',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                for (var ci = 0; ci < _bulkColLabels.length; ci++)
                  Container(
                    width: _bulkColWidths[ci],
                    height: _headerHeight,
                    padding: const EdgeInsets.fromLTRB(10, 2, 6, 2),
                    decoration: BoxDecoration(
                      color: _bulkSel.minCol <= ci && ci <= _bulkSel.maxCol
                          ? DortmunColors.amberDark
                          : DortmunColors.amberDark.withValues(alpha: 0.85),
                      border: Border(
                        left: BorderSide(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                        bottom: BorderSide(color: line),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          columnLetter(ci),
                          style: TextStyle(
                            fontSize: 9.5,
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.75),
                            fontWeight: FontWeight.w700,
                          ),
                          textDirection: TextDirection.ltr,
                        ),
                        Text(
                          _bulkColLabels[ci],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.15,
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            Expanded(
              child: ListView.builder(
                itemExtent: _rowH,
                itemCount: workers.length,
                itemBuilder: (_, r) => Row(
                  children: [
                    Container(
                      width: _rowNumWidth,
                      height: _rowH,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: dark
                            ? const Color(0xFF2A2410)
                            : const Color(0xFFF7ECD2),
                        border: Border(
                          left: BorderSide(color: line),
                          bottom: BorderSide(color: line),
                        ),
                      ),
                      child: Text(
                        store.number(r + 1),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    for (var ci = 0; ci < _bulkColLabels.length; ci++)
                      _bulkCell(r, ci, dark, line),
                  ],
                ),
              ),
            ),
            _bulkTotals(workers, dark, line),
          ],
        ),
      ),
    );
  }

  Widget _bulkCell(int r, int ci, bool dark, Color line) {
    final pos = CellPos(r, ci);
    final isActive = pos == _bulkSel.active;
    final inSel = _bulkSel.contains(r, ci);
    final editing = _bulkEditing == pos;
    Color? bg;
    if (inSel && !isActive) {
      bg = DortmunColors.amber.withValues(alpha: dark ? 0.25 : 0.18);
    } else if (r.isOdd) {
      bg = dark ? const Color(0xFF12203C) : const Color(0xFFFBF6E9);
    }
    final Widget content;
    if (editing) {
      content = Focus(
        onKeyEvent: _onBulkEditKey,
        child: TextField(
          controller: _bulkEditCtrl,
          focusNode: _bulkEditFocus,
          style: const TextStyle(fontSize: 12.5),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: dark ? const Color(0xFF0A1428) : Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 4,
            ),
            border: InputBorder.none,
          ),
          onSubmitted: (_) => _bulkCommitEdit('down'),
          onTapOutside: (_) => _bulkCommitEdit('none'),
        ),
      );
    } else {
      final numeric = ci >= 3;
      content = Text(
        _bulkCellText(r, ci),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: numeric ? TextAlign.left : TextAlign.right,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.1,
          fontWeight: ci == 0 ? FontWeight.w800 : FontWeight.w700,
          color: (ci == 1 || ci == 2) && _bulkCellText(r, ci).startsWith('✓')
              ? _excelGreen
              : ci == 6 && _bulkCellText(r, ci).contains('معدّل')
              ? DortmunColors.rose
              : null,
        ),
      );
    }
    return GestureDetector(
      onTap: () {
        setState(() => _bulkSel = GridSelection.single(pos));
        _bulkFocus.requestFocus();
      },
      onDoubleTap: () {
        setState(() => _bulkSel = GridSelection.single(pos));
        _bulkStartEdit(pos);
      },
      child: Container(
        width: _bulkColWidths[ci],
        height: _rowH,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: bg,
          border: isActive
              ? Border.all(color: DortmunColors.amberDark, width: 2)
              : Border(
                  left: BorderSide(color: line),
                  bottom: BorderSide(color: line),
                ),
        ),
        child: content,
      ),
    );
  }

  Widget _bulkTotals(List<Rec> workers, bool dark, Color line) {
    var days = 0, nights = 0;
    var adv = 0.0, ded = 0.0, wages = 0.0;
    for (final w in workers) {
      final st = _bulkRows[intOf(w, 'id')];
      if (st == null) continue;
      if (st.day) {
        days++;
        wages += numOf(w, 'workerDayRate');
      }
      if (st.night) {
        nights++;
        wages += numOf(w, 'workerNightRate');
      }
      adv += st.advance;
      ded += st.deduction;
    }
    final texts = [
      'الإجمالي',
      store.number(days),
      store.number(nights),
      store.money(adv),
      store.money(ded),
      store.money(wages),
      'صافي: ${store.money(wages - adv - ded)}',
    ];
    return Row(
      children: [
        Container(
          width: _rowNumWidth,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF2A2410) : const Color(0xFFFEF3C7),
            border: Border(
              left: BorderSide(color: line),
              top: const BorderSide(color: DortmunColors.amberDark, width: 1.6),
            ),
          ),
          child: const Text(
            'Σ',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
        ),
        for (var ci = 0; ci < texts.length; ci++)
          Container(
            width: _bulkColWidths[ci],
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.centerRight,
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF2A2410) : const Color(0xFFFEF3C7),
              border: Border(
                left: BorderSide(color: line),
                top: const BorderSide(
                  color: DortmunColors.amberDark,
                  width: 1.6,
                ),
              ),
            ),
            child: Text(
              texts[ci],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: ci >= 3 ? TextAlign.left : TextAlign.right,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
      ],
    );
  }

  Widget _bulkStatusBar(bool dark) {
    final workers = _bulkWorkers;
    final dirtyCount = _bulkRows.values.where((r) => r.dirty).length;
    final (syncLabel, syncIcon, _) = _syncInfo;
    final style = const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      color: Colors.white,
    );
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      color: DortmunColors.amberDark,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const Icon(Icons.bolt, color: Colors.white, size: 15),
            const SizedBox(width: 6),
            Text(
              'تسجيل يوم $_bulkDate · ${_bulkSel.active.address} · ${store.number(workers.length)} عامل نشط',
              style: style,
            ),
            const SizedBox(width: 16),
            Text(
              dirtyCount > 0
                  ? '${store.number(dirtyCount)} صف معدّل لسه ما اتحفظش — Ctrl+S للحفظ'
                  : 'كل حاجة محفوظة',
              style: style,
            ),
            const SizedBox(width: 16),
            Icon(syncIcon, size: 15, color: Colors.white),
            const SizedBox(width: 4),
            Text(syncLabel, style: style),
          ],
        ),
      ),
    );
  }
}
