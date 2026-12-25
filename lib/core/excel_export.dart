import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'calculations.dart';
import 'models.dart';
import 'store.dart';

enum ColType { text, number, money, date, boolean, worker, project, check, custodian, select, computed }

class SheetColumn {
  final String key;
  final String label;
  final ColType type;
  final double width;
  final bool editable;
  final List<String> options;
  final Object? Function(AppStore store, Rec r)? compute;
  final String? nameKey;
  const SheetColumn(this.key, this.label,
      {this.type = ColType.text,
      this.width = 18,
      this.editable = true,
      this.options = const [],
      this.compute,
      this.nameKey});
}

class SheetDef {
  final String collection;
  final String label;
  final List<SheetColumn> columns;
  const SheetDef(this.collection, this.label, this.columns);
}

double _attWage(Rec a) =>
    (numOf(a, 'dayWorked') != 0 ? numOf(a, 'workerDayRateSnapshot') : 0) +
    (numOf(a, 'nightWorked') != 0 ? numOf(a, 'workerNightRateSnapshot') : 0);
double _attCompany(Rec a) =>
    (numOf(a, 'dayWorked') != 0 ? numOf(a, 'companyDayRateSnapshot') : 0) +
    (numOf(a, 'nightWorked') != 0 ? numOf(a, 'companyNightRateSnapshot') : 0);

double workerGross(AppStore s, int wid) => s
    .list('attendances')
    .where((a) => intOf(a, 'workerId') == wid)
    .fold(0, (sum, a) => sum + _attWage(a));
double workerAdvances(AppStore s, int wid, {bool openOnly = false}) => s
    .list('advances')
    .where((a) => intOf(a, 'workerId') == wid && (!openOnly || a['settlementId'] == null))
    .fold(0, (sum, a) => sum + numOf(a, 'amount'));
double workerDeductions(AppStore s, int wid, {bool openOnly = false}) => s
    .list('deductions')
    .where((d) => intOf(d, 'workerId') == wid && (!openOnly || d['settlementId'] == null))
    .fold(0, (sum, d) => sum + numOf(d, 'amount'));

/// تعريف شيتات إكسيل المباشر — نفس أقسام الموقع وأكثر، مرتبطة بنفس البيانات.
List<SheetDef> sheetDefs() => [
      SheetDef('workers', 'دليل العمال', [
        SheetColumn('id', 'كود', type: ColType.number, width: 9, editable: false),
        SheetColumn('name', 'الاسم', width: 24),
        SheetColumn('role', 'الصنعة / الدور', type: ColType.select, options: workerRoles),
        SheetColumn('workerDayRate', 'يومية نهار', type: ColType.money),
        SheetColumn('workerNightRate', 'يومية سهرة', type: ColType.money),
        SheetColumn('phone', 'رقم الهاتف', width: 17),
        SheetColumn('active', 'نشط', type: ColType.boolean, width: 10),
        SheetColumn('gross', 'إجمالي المستحق', type: ColType.money, editable: false,
            compute: (s, r) => workerGross(s, intOf(r, 'id'))),
        SheetColumn('adv', 'إجمالي السلف', type: ColType.money, editable: false,
            compute: (s, r) => workerAdvances(s, intOf(r, 'id'))),
        SheetColumn('net', 'صافي تقريبي للقبض', type: ColType.money, editable: false,
            compute: (s, r) => workerGross(s, intOf(r, 'id')) - workerAdvances(s, intOf(r, 'id'), openOnly: true) - workerDeductions(s, intOf(r, 'id'), openOnly: true)),
        SheetColumn('notes', 'ملاحظات', width: 26),
      ]),
      SheetDef('projects', 'المشاريع', [
        SheetColumn('id', 'كود', type: ColType.number, width: 9, editable: false),
        SheetColumn('name', 'اسم المشروع', width: 28),
        SheetColumn('companyDayRate', 'يومية الشركة', type: ColType.money),
        SheetColumn('companyNightRate', 'سهرة الشركة', type: ColType.money),
        SheetColumn('active', 'نشط', type: ColType.boolean, width: 10),
        SheetColumn('notes', 'ملاحظات', width: 30),
      ]),
      SheetDef('attendances', 'سجل الحضور', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('workerId', 'اسم العامل', type: ColType.worker, width: 24),
        SheetColumn('role', 'المهنة', editable: false,
            compute: (s, r) => strOf(s.byId('workers', intOf(r, 'workerId')) ?? {}, 'role')),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 24),
        SheetColumn('dayWorked', 'نهارية', type: ColType.number, width: 10),
        SheetColumn('nightWorked', 'سهرة', type: ColType.number, width: 10),
        SheetColumn('workerDayRateSnapshot', 'يومية نهار', type: ColType.money),
        SheetColumn('workerNightRateSnapshot', 'يومية سهرة', type: ColType.money),
        SheetColumn('wage', 'استحقاق العامل', type: ColType.money, editable: false, compute: (s, r) => _attWage(r)),
        SheetColumn('company', 'حساب الشركة', type: ColType.money, editable: false, compute: (s, r) => _attCompany(r)),
        SheetColumn('profit', 'مكسب اليوم منه', type: ColType.money, editable: false, compute: (s, r) => _attCompany(r) - _attWage(r)),
        SheetColumn('note', 'ملاحظات', width: 26),
      ]),
      SheetDef('advances', 'السلف', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('workerId', 'اسم العامل', type: ColType.worker, width: 24),
        SheetColumn('amount', 'المبلغ', type: ColType.money),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 22),
        SheetColumn('reason', 'السبب والبيان', width: 24),
        SheetColumn('fundedBy', 'اتصرفت من حساب مين', type: ColType.custodian, nameKey: 'fundedByName', width: 22),
        SheetColumn('paidFrom', 'منين', type: ColType.select, options: ['pocket', 'vodafone'], width: 13),
        SheetColumn('withdrawnBy', 'مين سحبها', width: 18),
        SheetColumn('withdrawalFee', 'مصاريف السحب', type: ColType.money),
        SheetColumn('checkId', 'الشيك المصروف منه', type: ColType.check, width: 20),
        SheetColumn('status', 'الحالة', editable: false,
            compute: (s, r) => r['settlementId'] == null ? 'متبقية (مفتوحة)' : 'اتخصمت في تسوية'),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('deductions', 'الخصومات والجزاءات', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('workerId', 'اسم العامل', type: ColType.worker, width: 24),
        SheetColumn('mode', 'نوع الخصم', type: ColType.select, options: ['half_day', 'day', 'quarter_day', 'money']),
        SheetColumn('daysDeducted', 'معادل الأيام', type: ColType.number),
        SheetColumn('amount', 'مبلغ الخصم', type: ColType.money),
        SheetColumn('reason', 'السبب', width: 30),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 22),
        SheetColumn('status', 'الحالة', editable: false,
            compute: (s, r) => r['settlementId'] == null ? 'مفتوحة' : 'اتخصمت في تسوية'),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('expenses', 'المصاريف', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('category', 'بند المصروف', type: ColType.select,
            options: ['مواصلات', 'أكل', 'أدوات', 'صيانة', 'رسوم سحب شيك', 'أخرى'], width: 20),
        SheetColumn('amount', 'المبلغ', type: ColType.money),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 22),
        SheetColumn('paidBy', 'اتدفعت من حساب مين', type: ColType.custodian, nameKey: 'paidByName', width: 22),
        SheetColumn('paidFrom', 'منين', type: ColType.select, options: ['pocket', 'vodafone'], width: 13),
        SheetColumn('withdrawalFee', 'مصاريف السحب', type: ColType.money),
        SheetColumn('checkId', 'جهة الصرف / الشيك', type: ColType.check, width: 20),
        SheetColumn('note', 'البيان والتفاصيل', width: 30),
      ]),
      SheetDef('checks', 'الشيكات والبنك', [
        SheetColumn('direction', 'الاتجاه', type: ColType.select, options: ['وارد', 'صادر'], width: 12),
        SheetColumn('number', 'رقم الشيك', width: 18),
        SheetColumn('bank', 'البنك', width: 18),
        SheetColumn('dueDate', 'تاريخ الاستحقاق', type: ColType.date, width: 16),
        SheetColumn('amount', 'قيمة الشيك', type: ColType.money),
        SheetColumn('status', 'الحالة', type: ColType.select, options: ['معلق', 'اتصرف', 'مرتجع'], width: 13),
        SheetColumn('withdrawnAmount', 'المسحوب كاش', type: ColType.money),
        SheetColumn('bankLeft', 'باقي في البنك', type: ColType.money, editable: false,
            compute: (s, r) => numOf(r, 'amount') - numOf(r, 'withdrawnAmount')),
        SheetColumn('withdrawalFee', 'مصاريف السحب', type: ColType.money),
        SheetColumn('custodian', 'وصل / اتصرف من حساب مين', type: ColType.custodian, nameKey: 'custodianName', width: 24),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 22),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('incomingPayments', 'المقبوضات الواردة', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('sourceType', 'نوع المصدر', type: ColType.select, options: ['شركة', 'شخص', 'شيك', 'مستخلص', 'أخرى']),
        SheetColumn('sourceName', 'اسم المصدر', width: 26),
        SheetColumn('method', 'طريقة الدفع', type: ColType.select,
            options: ['نقدي', 'تحويل بنكي', 'إنستا باي / محفظة', 'محفظة إلكترونية', 'شيك'], width: 20),
        SheetColumn('amount', 'المبلغ', type: ColType.money),
        SheetColumn('receivedBy', 'وصلت لمين', type: ColType.custodian, nameKey: 'receivedByName', width: 22),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 22),
        SheetColumn('checkNumber', 'رقم الشيك / المرجع', width: 20),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('custodianTransfers', 'تحويلات الأمناء', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('kind', 'نوع الحركة', type: ColType.select, options: ['transfer', 'pocket_withdrawal'], width: 20),
        SheetColumn('fromCustodian', 'من أمين', type: ColType.custodian, nameKey: 'fromCustodianName', width: 22),
        SheetColumn('toCustodian', 'إلى أمين', type: ColType.custodian, nameKey: 'toCustodianName', width: 22),
        SheetColumn('amount', 'المبلغ', type: ColType.money),
        SheetColumn('withdrawalFee', 'مصاريف السحب', type: ColType.money),
        SheetColumn('method', 'طريقة التحويل', type: ColType.select, options: ['فودافون كاش', 'إنستا باي', 'تحويل بنكي', 'نقدي']),
        SheetColumn('notes', 'ملاحظات', width: 26),
      ]),
      SheetDef('settlements', 'التسويات', [
        SheetColumn('date', 'تاريخ التسوية', type: ColType.date, width: 15),
        SheetColumn('workerId', 'العامل', type: ColType.worker, width: 24),
        SheetColumn('from', 'من', type: ColType.date, width: 14),
        SheetColumn('to', 'إلى', type: ColType.date, width: 14),
        SheetColumn('days', 'الأيام', type: ColType.number),
        SheetColumn('nights', 'السهرات', type: ColType.number),
        SheetColumn('grossWages', 'إجمالي الأجر', type: ColType.money),
        SheetColumn('advancesDeducted', 'السلف المخصومة', type: ColType.money),
        SheetColumn('deductionsDeducted', 'الخصومات المخصومة', type: ColType.money),
        SheetColumn('netPaid', 'الصافي المدفوع', type: ColType.money),
        SheetColumn('paidBy', 'اتصرف من حساب مين', type: ColType.custodian, nameKey: 'paidByName', width: 22),
        SheetColumn('paidFrom', 'منين', type: ColType.select, options: ['pocket', 'vodafone'], width: 13),
        SheetColumn('withdrawalFee', 'مصاريف السحب', type: ColType.money),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('extracts', 'المستخلصات', [
        SheetColumn('number', 'رقم المستخلص', type: ColType.number, width: 15),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 24),
        SheetColumn('from', 'الفترة من', type: ColType.date, width: 14),
        SheetColumn('to', 'الفترة إلى', type: ColType.date, width: 14),
        SheetColumn('claimedAmount', 'المطالبة', type: ColType.money),
        SheetColumn('paidAmount', 'المحصل', type: ColType.money),
        SheetColumn('receivedBy', 'وصل لمين', type: ColType.custodian, nameKey: 'receivedByName', width: 22),
        SheetColumn('notes', 'ملاحظات', width: 26),
      ]),
      SheetDef('extractLines', 'بنود المستخلصات', [
        SheetColumn('extractId', 'رقم المستخلص (كود)', type: ColType.number, width: 17),
        SheetColumn('workerId', 'العامل', type: ColType.worker, width: 24),
        SheetColumn('calculated', 'المحسوب', type: ColType.money),
        SheetColumn('claimed', 'المطالب', type: ColType.money),
        SheetColumn('taxRate', 'نسبة الضريبة %', type: ColType.number),
        SheetColumn('taxAmount', 'قيمة الضريبة', type: ColType.money, editable: false,
            compute: (s, r) => calculateExtractLineMetrics(r).taxAmount),
        SheetColumn('netDue', 'الصافي المستحق', type: ColType.money, editable: false,
            compute: (s, r) => calculateExtractLineMetrics(r).netDue),
        SheetColumn('collected', 'المحصّل', type: ColType.money),
        SheetColumn('remaining', 'المتبقي', type: ColType.money, editable: false,
            compute: (s, r) => calculateExtractLineMetrics(r).remaining),
        SheetColumn('collectedBy', 'وصل لمين', type: ColType.custodian, nameKey: 'collectedByName', width: 22),
        SheetColumn('status', 'الحالة', editable: false,
            compute: (s, r) => calculateExtractLineMetrics(r).status),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('extras', 'الإضافي والناش', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 24),
        SheetColumn('type', 'النوع', type: ColType.select, options: ['يوم إضافي', 'نص إضافي', '10 أيام', 'مخصص']),
        SheetColumn('authorizedBy', 'بأمر من', width: 22),
        SheetColumn('performedBy', 'التنفيذ', type: ColType.select, options: ['workers', 'self']),
        SheetColumn('workersCount', 'عدد العمال', type: ColType.number),
        SheetColumn('valueMode', 'طريقة القيمة', type: ColType.select, options: ['money', 'days', 'note']),
        SheetColumn('amount', 'المبلغ', type: ColType.money),
        SheetColumn('days', 'اليوميات', type: ColType.number),
        SheetColumn('paidBy', 'اتصرف من حساب مين', type: ColType.custodian, nameKey: 'paidByName', width: 22),
        SheetColumn('notes', 'ملاحظات', width: 26),
      ]),
      SheetDef('extraCashes', 'قوائم الناش', [
        SheetColumn('extraId', 'رقم بند الإضافي', type: ColType.number, width: 16),
        SheetColumn('workerId', 'العامل', type: ColType.worker, width: 24),
        SheetColumn('amount', 'المبلغ', type: ColType.money),
        SheetColumn('days', 'اليوميات', type: ColType.number),
        SheetColumn('paidCash', 'المدفوع نقداً', type: ColType.money),
        SheetColumn('remaining', 'المتبقي', type: ColType.money, editable: false,
            compute: (s, r) => numOf(r, 'amount') - numOf(r, 'paidCash')),
        SheetColumn('paidBy', 'اتصرف من حساب مين', type: ColType.custodian, nameKey: 'paidByName', width: 22),
        SheetColumn('paidFrom', 'منين', type: ColType.select, options: ['pocket', 'vodafone'], width: 13),
        SheetColumn('withdrawalFee', 'مصاريف السحب', type: ColType.money),
        SheetColumn('notes', 'ملاحظات', width: 24),
      ]),
      SheetDef('dailyHeadcounts', 'العدد اليومي الإجباري', [
        SheetColumn('date', 'التاريخ', type: ColType.date, width: 14),
        SheetColumn('projectId', 'المشروع', type: ColType.project, width: 24),
        SheetColumn('workersCount', 'عدد العمال والصنايعية', type: ColType.number, width: 20),
        SheetColumn('sculptorsCount', 'عدد النحاتية', type: ColType.number, width: 16),
        SheetColumn('expectedDayCount', 'إجمالي اليوميات الإجباري', type: ColType.number, width: 22),
        SheetColumn('expectedNightCount', 'عدد السهرة الإجباري', type: ColType.number, width: 20),
        SheetColumn('supervisorName', 'اسم المشرف', width: 22),
        SheetColumn('notes', 'ملاحظات', width: 26),
      ]),
    ];

SheetDef sheetDefFor(String collection) =>
    sheetDefs().firstWhere((d) => d.collection == collection);

Object? cellRawValue(AppStore store, SheetColumn col, Rec r) {
  if (col.compute != null) return col.compute!(store, r);
  return r[col.key];
}

String cellDisplay(AppStore store, SheetColumn col, Rec r) {
  final v = cellRawValue(store, col, r);
  if (v == null) return '';
  switch (col.type) {
    case ColType.worker:
      return store.workerName(v is num ? v.toInt() : null);
    case ColType.project:
      return store.projectName(v is num ? v.toInt() : null);
    case ColType.check:
      final c = store.byId('checks', v is num ? v.toInt() : null);
      return c == null ? '' : 'شيك ${strOf(c, 'number')}';
    case ColType.custodian:
      return custodianLabel(v.toString(),
          col.nameKey == null ? null : strOf(r, col.nameKey!));
    case ColType.boolean:
      return v == true ? 'نشط' : 'غير نشط';
    case ColType.money:
      return store.money(v is num ? v : 0);
    case ColType.select:
      if (v == 'pocket') return 'من الجيب';
      if (v == 'vodafone') return 'فودافون كاش';
      if (v == 'transfer') return 'تحويل بين أمناء';
      if (v == 'pocket_withdrawal') return 'سحب جيب';
      return v.toString();
    default:
      return v.toString();
  }
}

CellValue? _cellValue(Object? v) {
  if (v == null) return null;
  if (v is bool) return TextCellValue(v ? 'نشط' : 'غير نشط');
  if (v is int) return IntCellValue(v);
  if (v is num) return DoubleCellValue(v.toDouble());
  return TextCellValue(v.toString());
}

final _headerStyle = CellStyle(
  bold: true,
  fontColorHex: ExcelColor.white,
  backgroundColorHex: ExcelColor.fromHexString('#1D4ED8'),
  horizontalAlign: HorizontalAlign.Center,
  verticalAlign: VerticalAlign.Center,
);
final _totalStyle = CellStyle(
  bold: true,
  backgroundColorHex: ExcelColor.fromHexString('#FEF3C7'),
);

void _writeSheet(Excel excel, String name, List<String> headers,
    List<List<Object?>> rows, List<double> widths,
    {bool totalsRow = false}) {
  final safe = name.length > 31 ? name.substring(0, 31) : name;
  final sheet = excel[safe];
  sheet.isRTL = true;
  for (var i = 0; i < widths.length; i++) {
    sheet.setColumnWidth(i, widths[i]);
  }
  sheet.appendRow([for (final h in headers) TextCellValue(h)]);
  for (var c = 0; c < headers.length; c++) {
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle =
        _headerStyle;
  }
  for (final row in rows) {
    sheet.appendRow([for (final v in row) _cellValue(v)]);
  }
  if (totalsRow && rows.isNotEmpty) {
    final r = rows.length;
    for (var c = 0; c < headers.length; c++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r)).cellStyle =
          _totalStyle;
    }
  }
}

List<List<Object?>> _rowsFor(AppStore store, SheetDef def, List<Rec> records) {
  final rows = <List<Object?>>[];
  for (final r in records) {
    rows.add([
      for (final col in def.columns)
        if (col.type == ColType.money || col.type == ColType.number)
          (cellRawValue(store, col, r) is num
              ? (cellRawValue(store, col, r) as num).toDouble()
              : 0)
        else
          cellDisplay(store, col, r),
    ]);
  }
  // صف إجمالي للأعمدة الرقمية
  if (records.isNotEmpty) {
    final totals = <Object?>[];
    var hasNumeric = false;
    for (var i = 0; i < def.columns.length; i++) {
      final col = def.columns[i];
      if (col.type == ColType.money || col.type == ColType.number) {
        hasNumeric = true;
        totals.add(rows.fold<double>(
            0, (s, row) => s + ((row[i] as num?)?.toDouble() ?? 0)));
      } else {
        totals.add(i == 0 ? 'الإجمالي' : '');
      }
    }
    if (hasNumeric) rows.add(totals);
  }
  return rows;
}

void _addCollectionSheet(Excel excel, AppStore store, SheetDef def,
    [List<Rec>? records]) {
  final rows = records ?? store.list(def.collection);
  _writeSheet(
    excel,
    def.label,
    [for (final c in def.columns) c.label],
    _rowsFor(store, def, rows),
    [for (final c in def.columns) c.width],
    totalsRow: true,
  );
}

Excel _newWorkbook() {
  final excel = Excel.createExcel();
  final def = excel.getDefaultSheet();
  if (def != null) excel.delete(def);
  return excel;
}

/// ملف إكسيل كامل: ملخص + أرصدة أمناء + كل الأقسام + ميزان مشاريع.
List<int> buildFullWorkbook(AppStore store) {
  final excel = _newWorkbook();
  final b = store.custodianBalances;
  final wages = store.list('attendances').fold<double>(0, (s, a) => s + _attWage(a));
  final company = store.list('attendances').fold<double>(0, (s, a) => s + _attCompany(a));
  final expenses = store.list('expenses').fold<double>(0, (s, e) => s + numOf(e, 'amount'));
  final advances = store.list('advances').fold<double>(0, (s, e) => s + numOf(e, 'amount'));
  final incoming = store.list('incomingPayments').fold<double>(0, (s, e) => s + numOf(e, 'amount'));
  final days = store.list('attendances').where((a) => numOf(a, 'dayWorked') != 0).length;
  final nights = store.list('attendances').where((a) => numOf(a, 'nightWorked') != 0).length;

  _writeSheet(excel, 'ملخص عام', ['البند', 'القيمة', 'ملاحظات'], [
    ['الشركة', strOf(store.settings, 'companyName'), ''],
    ['تاريخ التصدير', todayIso(), 'من تطبيق دورتمون'],
    ['إصدار المزامنة', store.cloudVersion, store.lastOperation],
    ['إجمالي اليوميات', days, ''],
    ['إجمالي السهرات', nights, ''],
    ['مستحق الشركة من اليوميات', company, ''],
    ['أجور العمال', wages, ''],
    ['مكسب اليوميات قبل المصاريف', company - wages, ''],
    ['المصاريف الخارجية', expenses, ''],
    ['صافي ربح تقريبي', company - wages - expenses, ''],
    ['إجمالي السلف', advances, ''],
    ['المقبوضات الواردة', incoming, ''],
    ['إجمالي اللي مع الأمناء', b.totalBalance, ''],
    ['على فودافون كاش', b.totalVodafone, ''],
    ['في الجيب', b.totalPocket, ''],
  ], [34, 20, 30]);

  _writeSheet(excel, 'أرصدة أمناء العهدة',
      ['أمين العهدة', 'الواصل', 'المنصرف', 'منها سلف', 'مصاريف السحب', 'على فودافون كاش', 'في الجيب', 'الرصيد الحالي'],
      [
        for (final x in b.all)
          [x.name, x.received, x.paid, x.advancesPaid, x.withdrawalFees, x.vodafoneBalance, x.pocketBalance, x.balance],
        ['غير محدد', b.unassignedReceived, b.unassignedPaid, 0, 0, 0, 0, b.unassignedReceived - b.unassignedPaid],
        ['الإجمالي', b.all.fold<double>(0, (s, x) => s + x.received), b.all.fold<double>(0, (s, x) => s + x.paid),
         b.all.fold<double>(0, (s, x) => s + x.advancesPaid), b.all.fold<double>(0, (s, x) => s + x.withdrawalFees),
         b.totalVodafone, b.totalPocket, b.totalBalance],
      ],
      [24, 18, 18, 16, 16, 20, 18, 20], totalsRow: true);

  // ميزان أرباح المشاريع
  final masterRows = <List<Object?>>[];
  for (final p in store.list('projects')) {
    final pid = intOf(p, 'id');
    final att = store.list('attendances').where((a) => intOf(a, 'projectId') == pid);
    final labor = att.fold<double>(0, (s, a) => s + _attWage(a));
    final due = att.fold<double>(0, (s, a) => s + _attCompany(a));
    final adv = store.list('advances').where((a) => a['projectId'] == pid).fold<double>(0, (s, a) => s + numOf(a, 'amount'));
    final exp = store.list('expenses').where((a) => a['projectId'] == pid).fold<double>(0, (s, a) => s + numOf(a, 'amount'));
    final extractsRev = store.list('extracts').where((e) => intOf(e, 'projectId') == pid)
        .fold<double>(0, (s, e) => s + (numOf(e, 'paidAmount') > 0 ? numOf(e, 'paidAmount') : numOf(e, 'claimedAmount')));
    final revenue = extractsRev > 0 ? extractsRev : due;
    final profit = revenue - labor - exp;
    masterRows.add([
      strOf(p, 'name'), revenue, labor, adv, exp, profit,
      revenue == 0 ? 0 : (profit / revenue * 100),
      profit >= 0 ? 'رابح' : 'خاسر',
    ]);
  }
  _writeSheet(excel, 'ميزان الأرباح والمراجعة',
      ['المشروع', 'المستخلصات / المستحق', 'يوميات العمالة', 'السلف', 'المصاريف', 'صافي الربح', 'الهامش %', 'الحالة'],
      masterRows, [28, 22, 18, 16, 16, 18, 12, 12]);

  for (final def in sheetDefs()) {
    _addCollectionSheet(excel, store, def);
  }

  // سجل المراجعة
  _writeSheet(excel, 'سجل المراجعة', ['الوقت', 'العملية', 'القسم', 'التفاصيل', 'الجهاز'],
      [
        for (final l in store.list('auditLogs'))
          [strOf(l, 'timestamp'), strOf(l, 'action'), strOf(l, 'entity'), strOf(l, 'details'), strOf(l, 'deviceName')],
      ], [20, 14, 18, 50, 22]);

  return excel.save() ?? [];
}

/// ملف قسم واحد.
List<int> buildSheetWorkbook(AppStore store, String collection, [List<Rec>? records]) {
  final excel = _newWorkbook();
  _addCollectionSheet(excel, store, sheetDefFor(collection), records);
  return excel.save() ?? [];
}

String _deductionModeLabel(String mode) => switch (mode) {
      'day' => 'يومية كاملة',
      'half_day' => 'نص يومية',
      'quarter_day' => 'ربع يومية',
      _ => 'مبلغ',
    };

/// تقرير يوم واحد (كشف اليوم) — نفس أعمدة الموقع وأكثر:
/// كشف اليوم + السلف + الخصومات + مصاريف اليوم + ملخص اليوم بالأعداد.
List<int> buildDayReport(AppStore store, String date, {int? projectId}) {
  final excel = _newWorkbook();

  bool attInScope(Rec a) =>
      strOf(a, 'date') == date &&
      (projectId == null || intOf(a, 'projectId') == projectId);
  final dayAtt = store.list('attendances').where(attInScope).toList();
  final dayAdvs =
      store.list('advances').where((a) => strOf(a, 'date') == date).toList();
  final dayDeds =
      store.list('deductions').where((d) => strOf(d, 'date') == date).toList();
  final dayExps =
      store.list('expenses').where((e) => strOf(e, 'date') == date).toList();

  // ── كشف اليوم: سطر لكل عامل له أي حركة في اليوم ──────────────────
  final rows = <List<Object?>>[];
  var i = 0;
  var workedCount = 0;
  var nightCount = 0;
  for (final w in store.list('workers')) {
    final wid = intOf(w, 'id');
    final att = dayAtt.where((a) => intOf(a, 'workerId') == wid).toList();
    final advs = dayAdvs.where((a) => intOf(a, 'workerId') == wid).toList();
    final deds = dayDeds.where((d) => intOf(d, 'workerId') == wid).toList();
    if (att.isEmpty && advs.isEmpty && deds.isEmpty) continue;
    i++;
    final wage = att.fold<double>(0, (s, a) => s + _attWage(a));
    final comp = att.fold<double>(0, (s, a) => s + _attCompany(a));
    final days = att.fold<double>(
        0, (s, a) => s + (numOf(a, 'dayWorked') != 0 ? 1 : 0));
    final nights = att.fold<double>(
        0, (s, a) => s + (numOf(a, 'nightWorked') != 0 ? 1 : 0));
    if (days > 0) workedCount++;
    if (nights > 0) nightCount++;
    final advTotal = advs.fold<double>(0, (s, x) => s + numOf(x, 'amount'));
    final dedTotal = deds.fold<double>(0, (s, x) => s + numOf(x, 'amount'));
    final projects = <String>{
      for (final a in att)
        if (store.projectName(intOf(a, 'projectId')) != '—')
          store.projectName(intOf(a, 'projectId')),
    };
    rows.add([
      i, date, strOf(w, 'name'), strOf(w, 'role'),
      projects.join('، '),
      days, nights,
      wage, comp, comp - wage, advTotal,
      advs.map((x) => strOf(x, 'reason')).where((r) => r.isNotEmpty).join('، '),
      dedTotal,
      deds.map((x) => strOf(x, 'reason')).where((r) => r.isNotEmpty).join('، '),
      wage - advTotal - dedTotal,
    ]);
  }
  if (rows.isNotEmpty) {
    double sumCol(int c) =>
        rows.fold(0, (s, r) => s + ((r[c] as num?)?.toDouble() ?? 0));
    rows.add([
      '', '', 'الإجمالي', '', '',
      sumCol(5), sumCol(6), sumCol(7), sumCol(8), sumCol(9), sumCol(10), '',
      sumCol(12), '', sumCol(14),
    ]);
  }
  _writeSheet(
      excel,
      'كشف اليوم $date',
      [
        '#', 'التاريخ', 'العامل', 'المهنة', 'المشروع', 'اليوميات', 'السهرات',
        'أجر العامل اليوم', 'مستحق الشركة اليوم', 'مكسب المقاول اليوم',
        'سلفة اليوم', 'سبب السلفة', 'خصومات اليوم', 'سبب الخصم',
        'صافي باقي للعامل عن اليوم',
      ],
      rows,
      [6, 14, 24, 14, 24, 11, 11, 18, 20, 20, 14, 24, 14, 26, 24],
      totalsRow: true);

  // ── شيت السلف: كل سلفة في اليوم لوحدها ───────────────────────────
  final advRows = <List<Object?>>[
    for (final a in dayAdvs)
      [
        store.workerName(intOf(a, 'workerId')),
        strOf(store.byId('workers', intOf(a, 'workerId')) ?? {}, 'role'),
        numOf(a, 'amount'),
        strOf(a, 'reason'),
        store.projectName(intOf(a, 'projectId')),
        custodianLabel(strOf(a, 'fundedBy'), strOf(a, 'fundedByName')),
        switch (strOf(a, 'paidFrom')) {
          'vodafone' => 'فودافون كاش',
          'pocket' => 'من الجيب',
          _ => '',
        },
      ],
  ];
  final totalAdvances =
      dayAdvs.fold<double>(0, (s, a) => s + numOf(a, 'amount'));
  if (advRows.isNotEmpty) {
    advRows.add(['الإجمالي', '', totalAdvances, '', '', '', '']);
  }
  _writeSheet(
      excel,
      'السلف',
      ['العامل', 'المهنة', 'المبلغ', 'السبب', 'المشروع', 'اتصرفت من حساب مين', 'منين'],
      advRows,
      [24, 14, 16, 28, 22, 22, 14],
      totalsRow: true);

  // ── شيت الخصومات ─────────────────────────────────────────────────
  final dedRows = <List<Object?>>[
    for (final d in dayDeds)
      [
        store.workerName(intOf(d, 'workerId')),
        strOf(store.byId('workers', intOf(d, 'workerId')) ?? {}, 'role'),
        _deductionModeLabel(strOf(d, 'mode')),
        numOf(d, 'amount'),
        strOf(d, 'reason'),
        strOf(d, 'notes'),
        store.projectName(intOf(d, 'projectId')),
      ],
  ];
  final totalDeductions =
      dayDeds.fold<double>(0, (s, d) => s + numOf(d, 'amount'));
  if (dedRows.isNotEmpty) {
    dedRows.add(['الإجمالي', '', '', totalDeductions, '', '', '']);
  }
  _writeSheet(
      excel,
      'الخصومات',
      ['العامل', 'المهنة', 'نوع الخصم', 'مبلغ الخصم', 'السبب', 'ملاحظات', 'المشروع'],
      dedRows,
      [24, 14, 16, 16, 30, 26, 22],
      totalsRow: true);

  // ── شيت مصاريف اليوم ─────────────────────────────────────────────
  final expRows = <List<Object?>>[
    for (final e in dayExps)
      [
        strOf(e, 'category'),
        numOf(e, 'amount'),
        strOf(e, 'note'),
        store.projectName(intOf(e, 'projectId')),
        custodianLabel(strOf(e, 'paidBy'), strOf(e, 'paidByName')),
        switch (strOf(e, 'paidFrom')) {
          'vodafone' => 'فودافون كاش',
          'pocket' => 'من الجيب',
          _ => '',
        },
      ],
  ];
  final totalExpenses =
      dayExps.fold<double>(0, (s, e) => s + numOf(e, 'amount'));
  if (expRows.isNotEmpty) {
    expRows.add(['الإجمالي', totalExpenses, '', '', '', '']);
  }
  _writeSheet(
      excel,
      'مصاريف اليوم',
      ['بند المصروف', 'المبلغ', 'البيان', 'المشروع', 'اتدفعت من حساب مين', 'منين'],
      expRows,
      [20, 16, 30, 22, 22, 14],
      totalsRow: true);

  // ── ملخص اليوم بالأعداد والإجماليات ──────────────────────────────
  final totalWages = dayAtt.fold<double>(0, (s, a) => s + _attWage(a));
  final totalCompany = dayAtt.fold<double>(0, (s, a) => s + _attCompany(a));
  _writeSheet(excel, 'ملخص اليوم', ['البند', 'القيمة'], [
    ['التاريخ', date],
    ['عدد اللي اشتغلوا', workedCount],
    ['عدد السهرات', nightCount],
    ['عدد السلف', dayAdvs.length],
    ['عدد الخصومات', dayDeds.length],
    ['إجمالي أجور اليوم', totalWages],
    ['إجمالي السلف', totalAdvances],
    ['إجمالي الخصومات', totalDeductions],
    ['صافي اليوم للعمال (أجور − سلف − خصومات)',
      totalWages - totalAdvances - totalDeductions],
    ['مستحق الشركة عن اليوم', totalCompany],
    ['إجمالي مصاريف اليوم', totalExpenses],
    ['مكسب اليوم (مستحق − أجور − مصاريف)',
      totalCompany - totalWages - totalExpenses],
  ], [46, 20]);

  return excel.save() ?? [];
}

/// حفظ الملف مؤقتاً ومشاركته (واتساب / حفظ في التنزيلات / إيميل...).
Future<String> shareXlsx(List<int> bytes, String filename, {String? text}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
    text: text ?? filename,
    subject: filename,
  ));
  return file.path;
}

String fullWorkbookFilename() => 'دورتمون_تقرير_المقاولات_${todayIso()}.xlsx';
