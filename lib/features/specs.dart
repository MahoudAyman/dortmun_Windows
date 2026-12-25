import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/entity_form.dart';
import 'details.dart';

/// تعريفات الشاشات بنفس حقول الموقع الحالي.
EntitySpec workersSpec() => EntitySpec(
  collection: 'workers',
  title: 'العمال والنحاتية',
  addTitle: 'إضافة عامل / نحات',
  icon: Icons.engineering_outlined,
  fields: const [
    FieldSpec('name', 'اسم العامل / النحات *', FieldType.text, required: true),
    FieldSpec('role', 'المهنة *', FieldType.select, options: workerRoles),
    FieldSpec(
      'workerDayRate',
      'سعر اليومية (ج.م) *',
      FieldType.number,
      required: true,
    ),
    FieldSpec(
      'workerNightRate',
      'سعر السهرة (ج.م) *',
      FieldType.number,
      required: true,
    ),
    FieldSpec('phone', 'رقم التليفون', FieldType.text),
    FieldSpec('active', 'نشط', FieldType.boolean),
    FieldSpec('notes', 'ملاحظات حرة', FieldType.textarea),
  ],
  defaults: (s) => {
    'role': 'عامل',
    'workerDayRate': numOf(s.settings, 'defaultWorkerDayRate') == 0
        ? 400
        : numOf(s.settings, 'defaultWorkerDayRate'),
    'workerNightRate': numOf(s.settings, 'defaultWorkerNightRate') == 0
        ? 200
        : numOf(s.settings, 'defaultWorkerNightRate'),
    'phone': '',
    'active': true,
    'notes': '',
  },
  tileTitle: (s, r) => strOf(r, 'name'),
  tileSubtitle: (s, r) =>
      '${strOf(r, 'role')} · يومية ${s.money(numOf(r, 'workerDayRate'))} · سهرة ${s.money(numOf(r, 'workerNightRate'))}${boolOf(r, 'active') ? '' : ' · غير نشط'}',
  tileAmount: (r) => null,
  describe: (s, r, isNew) =>
      '${isNew ? 'إضافة' : 'تعديل'} عامل ${strOf(r, 'name')}',
);

EntitySpec projectsSpec() => EntitySpec(
  collection: 'projects',
  title: 'المشاريع',
  addTitle: 'مشروع جديد',
  icon: Icons.apartment_outlined,
  fields: const [
    FieldSpec('name', 'اسم المشروع *', FieldType.text, required: true),
    FieldSpec(
      'companyDayRate',
      'يومية الشركة (ج.م) *',
      FieldType.number,
      required: true,
    ),
    FieldSpec(
      'companyNightRate',
      'سهرة الشركة (ج.م) *',
      FieldType.number,
      required: true,
    ),
    FieldSpec('active', 'نشط', FieldType.boolean),
    FieldSpec('notes', 'ملاحظات', FieldType.textarea),
  ],
  defaults: (s) => {
    'companyDayRate': numOf(s.settings, 'defaultCompanyDayRate') == 0
        ? 550
        : numOf(s.settings, 'defaultCompanyDayRate'),
    'companyNightRate': numOf(s.settings, 'defaultCompanyNightRate') == 0
        ? 275
        : numOf(s.settings, 'defaultCompanyNightRate'),
    'active': true,
    'notes': '',
  },
  tileTitle: (s, r) => strOf(r, 'name'),
  tileSubtitle: (s, r) =>
      'يومية الشركة ${s.money(numOf(r, 'companyDayRate'))} · سهرة ${s.money(numOf(r, 'companyNightRate'))}',
  tileAmount: (r) => null,
  describe: (s, r, isNew) =>
      '${isNew ? 'إضافة' : 'تعديل'} مشروع ${strOf(r, 'name')}',
);

EntitySpec advancesSpec() => EntitySpec(
  collection: 'advances',
  title: 'السلف',
  addTitle: 'تسجيل سلفة',
  icon: Icons.payments_outlined,
  fields: const [
    FieldSpec('workerId', 'العامل *', FieldType.worker, required: true),
    FieldSpec('amount', 'المبلغ (ج.م) *', FieldType.number, required: true),
    FieldSpec('date', 'التاريخ *', FieldType.date),
    FieldSpec('projectId', 'المشروع / الفيلا', FieldType.project),
    FieldSpec('checkId', 'اتصرفت من شيك إيه؟', FieldType.check),
    FieldSpec('reason', 'السبب', FieldType.text),
    FieldSpec(
      'fundedBy',
      'السلفة اتصرفت من حساب مين؟',
      FieldType.custodian,
      nameKey: 'fundedByName',
    ),
    FieldSpec('paidFrom', 'اتدفعت منين؟', FieldType.paidFrom),
    FieldSpec('withdrawnBy', 'مين اللي سحب السلفة؟', FieldType.text),
    FieldSpec('withdrawalFee', 'مصاريف السحب (ج.م)', FieldType.number),
    FieldSpec('notes', 'ملاحظات', FieldType.textarea),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'settlementId': null,
    'fundedBy': 'mahmoud_ayman',
    'paidFrom': 'pocket',
    'withdrawalFee': 0,
    'reason': '',
    'notes': '',
  },
  tileTitle: (s, r) => s.workerName(
    r['workerId'] is num ? (r['workerId'] as num).toInt() : null,
  ),
  tileSubtitle: (s, r) =>
      '${strOf(r, 'date')} · ${r['settlementId'] == null ? 'متبقية (مفتوحة)' : 'اتخصمت في تسوية'} · من حساب ${custodianLabel(strOf(r, 'fundedBy'), strOf(r, 'fundedByName'))}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${isNew ? 'سلفة' : 'تعديل سلفة'} ${s.money(numOf(r, 'amount'))} لـ ${s.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
);

EntitySpec expensesSpec() => EntitySpec(
  collection: 'expenses',
  title: 'المصاريف',
  addTitle: 'تسجيل مصروف',
  icon: Icons.receipt_long_outlined,
  fields: const [
    FieldSpec(
      'category',
      'الفئة *',
      FieldType.select,
      options: ['مواصلات', 'أكل', 'أدوات', 'صيانة', 'رسوم سحب شيك', 'أخرى'],
    ),
    FieldSpec('amount', 'المبلغ (ج.م) *', FieldType.number, required: true),
    FieldSpec('date', 'التاريخ *', FieldType.date),
    FieldSpec('projectId', 'المشروع المرتبط', FieldType.project),
    FieldSpec('checkId', 'اتصرف من شيك إيه؟', FieldType.check),
    FieldSpec('note', 'ملاحظة', FieldType.text),
    FieldSpec(
      'paidBy',
      'المصروف اتدفع من حساب مين؟',
      FieldType.custodian,
      nameKey: 'paidByName',
    ),
    FieldSpec('paidFrom', 'اتدفع منين؟', FieldType.paidFrom),
    FieldSpec('withdrawalFee', 'مصاريف السحب (ج.م)', FieldType.number),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'category': 'مواصلات',
    'paidBy': 'mahmoud_ayman',
    'paidFrom': 'pocket',
    'withdrawalFee': 0,
    'note': '',
  },
  tileTitle: (s, r) => strOf(r, 'category'),
  tileSubtitle: (s, r) =>
      '${strOf(r, 'date')} · ${strOf(r, 'note')} · من حساب ${custodianLabel(strOf(r, 'paidBy'), strOf(r, 'paidByName'))}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${isNew ? 'مصروف' : 'تعديل مصروف'} ${strOf(r, 'category')} ${s.money(numOf(r, 'amount'))}',
);

EntitySpec checksSpec() => EntitySpec(
  collection: 'checks',
  title: 'الشيكات',
  addTitle: 'تسجيل شيك',
  icon: Icons.account_balance_outlined,
  fields: const [
    FieldSpec(
      'direction',
      'اتجاه الشيك *',
      FieldType.select,
      options: ['وارد', 'صادر'],
    ),
    FieldSpec('number', 'رقم الشيك *', FieldType.text, required: true),
    FieldSpec('bank', 'البنك *', FieldType.text, required: true),
    FieldSpec(
      'amount',
      'قيمة الشيك الكلية (ج.م) *',
      FieldType.number,
      required: true,
    ),
    FieldSpec('withdrawnAmount', 'المبلغ المسحوب منه (ج.م)', FieldType.number),
    FieldSpec('withdrawalFee', 'رسوم / مصاريف السحب (ج.م)', FieldType.number),
    FieldSpec('dueDate', 'تاريخ الاستحقاق *', FieldType.date),
    FieldSpec(
      'status',
      'الحالة *',
      FieldType.select,
      options: ['معلق', 'اتصرف', 'مرتجع'],
    ),
    FieldSpec('projectId', 'ربط بأي مشروع / فيلا', FieldType.project),
    FieldSpec(
      'custodian',
      'الشيك وصل / اتصرف من حساب مين؟',
      FieldType.custodian,
      nameKey: 'custodianName',
    ),
    FieldSpec('notes', 'ملاحظات', FieldType.textarea),
  ],
  defaults: (s) => {
    'direction': 'وارد',
    'status': 'معلق',
    'dueDate': todayIso(),
    'custodian': 'mahmoud_ayman',
    'withdrawnAmount': 0,
    'withdrawalFee': 0,
    'extractId': null,
    'notes': '',
  },
  tileTitle: (s, r) => 'شيك ${strOf(r, 'number')} — ${strOf(r, 'bank')}',
  tileSubtitle: (s, r) =>
      '${strOf(r, 'direction')} · ${strOf(r, 'status')} · استحقاق ${strOf(r, 'dueDate')} · مسحوب ${s.money(numOf(r, 'withdrawnAmount'))}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${isNew ? 'تسجيل' : 'تعديل'} شيك ${strOf(r, 'number')} ${s.money(numOf(r, 'amount'))}',
);

EntitySpec deductionsSpec() => EntitySpec(
  collection: 'deductions',
  title: 'الخصومات والجزاءات',
  addTitle: 'تسجيل خصم',
  icon: Icons.remove_circle_outline,
  fields: const [
    FieldSpec(
      'workerId',
      'العامل / النحات *',
      FieldType.worker,
      required: true,
    ),
    FieldSpec(
      'mode',
      'نوع الخصم *',
      FieldType.select,
      options: ['half_day', 'day', 'quarter_day', 'money'],
    ),
    FieldSpec('amount', 'قيمة الخصم (ج.م) *', FieldType.number, required: true),
    FieldSpec('daysDeducted', 'الأيام المخصومة', FieldType.number),
    FieldSpec('date', 'التاريخ', FieldType.date),
    FieldSpec('projectId', 'المشروع', FieldType.project),
    FieldSpec(
      'reason',
      'سبب الخصم *',
      FieldType.select,
      options: [
        'تأخير عن مواعيد العمل',
        'غياب بدون إذن مسبق',
        'إتلاف عدة أو خامات بالموقع',
        'ملاحظات على جودة الشغل / النحت',
        'انصراف مبكر قبل انتهاء اليومية',
        'خصم إداري آخر',
      ],
    ),
    FieldSpec('notes', 'ملاحظات السبب التفصيلية', FieldType.textarea),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'mode': 'half_day',
    'daysDeducted': 0.5,
    'settlementId': null,
    'notes': '',
  },
  tileTitle: (s, r) => s.workerName(
    r['workerId'] is num ? (r['workerId'] as num).toInt() : null,
  ),
  tileSubtitle: (s, r) =>
      '${strOf(r, 'date')} · ${strOf(r, 'reason')} · ${r['settlementId'] == null ? 'مفتوحة (تُخصم يوم ١٥)' : 'اتخصمت في تسوية'}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${isNew ? 'خصم' : 'تعديل خصم'} ${s.money(numOf(r, 'amount'))} على ${s.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
);

EntitySpec incomingSpec() => EntitySpec(
  collection: 'incomingPayments',
  title: 'المقبوضات والدفعات الواردة',
  addTitle: 'تسجيل دفعة وصلتني',
  icon: Icons.south_west,
  fields: const [
    FieldSpec(
      'sourceType',
      'وصلني من مين؟ *',
      FieldType.select,
      options: ['شركة', 'شخص', 'شيك', 'مستخلص', 'أخرى'],
    ),
    FieldSpec(
      'sourceName',
      'اسم الشركة أو الشخص *',
      FieldType.text,
      required: true,
    ),
    FieldSpec(
      'amount',
      'المبلغ اللي وصلني (ج.م) *',
      FieldType.number,
      required: true,
    ),
    FieldSpec(
      'method',
      'طريقة الاستلام',
      FieldType.select,
      options: [
        'نقدي',
        'تحويل بنكي',
        'إنستا باي / محفظة',
        'محفظة إلكترونية',
        'شيك',
      ],
    ),
    FieldSpec('date', 'التاريخ', FieldType.date),
    FieldSpec('projectId', 'راح لحساب مشروع إيه؟', FieldType.project),
    FieldSpec('checkNumber', 'رقم الشيك / المرجع', FieldType.text),
    FieldSpec(
      'receivedBy',
      'الفلوس دي وصلت لمين؟',
      FieldType.custodian,
      nameKey: 'receivedByName',
    ),
    FieldSpec('notes', 'ملاحظات', FieldType.textarea),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'sourceType': 'شركة',
    'method': 'محفظة إلكترونية',
    'receivedBy': 'mahmoud_ayman',
    'notes': '',
  },
  tileTitle: (s, r) => strOf(r, 'sourceName'),
  tileSubtitle: (s, r) =>
      '${strOf(r, 'date')} · ${strOf(r, 'sourceType')} · ${strOf(r, 'method')} · وصلت لـ ${custodianLabel(strOf(r, 'receivedBy'), strOf(r, 'receivedByName'))}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${isNew ? 'مقبوض' : 'تعديل مقبوض'} ${s.money(numOf(r, 'amount'))} من ${strOf(r, 'sourceName')}',
);

EntitySpec transfersSpec() => EntitySpec(
  collection: 'custodianTransfers',
  title: 'تحويلات الأمناء وسحب الجيب',
  addTitle: 'تسجيل تحويل / سحب جيب',
  icon: Icons.swap_horiz,
  fields: const [
    FieldSpec(
      'kind',
      'نوع الحركة *',
      FieldType.select,
      options: ['transfer', 'pocket_withdrawal'],
    ),
    FieldSpec('date', 'التاريخ *', FieldType.date),
    FieldSpec('amount', 'المبلغ (ج.م) *', FieldType.number, required: true),
    FieldSpec('withdrawalFee', 'مصاريف السحب (ج.م)', FieldType.number),
    FieldSpec(
      'fromCustodian',
      'من أمين (المرسل / صاحب المحفظة) *',
      FieldType.custodian,
      nameKey: 'fromCustodianName',
    ),
    FieldSpec(
      'toCustodian',
      'إلى أمين (المستلم) *',
      FieldType.custodian,
      nameKey: 'toCustodianName',
    ),
    FieldSpec(
      'method',
      'طريقة التحويل',
      FieldType.select,
      options: ['فودافون كاش', 'إنستا باي', 'تحويل بنكي', 'نقدي'],
    ),
    FieldSpec('notes', 'ملاحظات', FieldType.textarea),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'kind': 'pocket_withdrawal',
    'fromCustodian': 'mahmoud_ayman',
    'toCustodian': 'mahmoud_ayman',
    'method': 'فودافون كاش',
    'withdrawalFee': 0,
    'notes': '',
  },
  tileTitle: (s, r) => strOf(r, 'kind') == 'transfer'
      ? 'تحويل ${custodianLabel(strOf(r, 'fromCustodian'), strOf(r, 'fromCustodianName'))} ← ${custodianLabel(strOf(r, 'toCustodian'), strOf(r, 'toCustodianName'))}'
      : 'سحب جيب — ${custodianLabel(strOf(r, 'fromCustodian'), strOf(r, 'fromCustodianName'))}',
  tileSubtitle: (s, r) =>
      '${strOf(r, 'date')} · رسوم ${s.money(numOf(r, 'withdrawalFee'))} · ${strOf(r, 'notes')}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${strOf(r, 'kind') == 'transfer' ? 'تحويل بين أمناء' : 'سحب من فودافون كاش للجيب'} ${s.money(numOf(r, 'amount'))}',
);

EntitySpec extrasSpec() => EntitySpec(
  collection: 'extras',
  title: 'الإضافي والناش',
  addTitle: 'تسجيل بند إضافي',
  icon: Icons.add_task_outlined,
  fields: const [
    FieldSpec('date', 'التاريخ *', FieldType.date),
    FieldSpec('projectId', 'المشروع *', FieldType.project, required: true),
    FieldSpec(
      'type',
      'نوع الإضافي *',
      FieldType.select,
      options: ['يوم إضافي', 'نص إضافي', '10 أيام', 'مخصص'],
    ),
    FieldSpec(
      'authorizedBy',
      'الأمر من (المهندس / المشرف) *',
      FieldType.text,
      required: true,
    ),
    FieldSpec(
      'performedBy',
      'التنفيذ',
      FieldType.select,
      options: ['workers', 'self'],
    ),
    FieldSpec('workersCount', 'عدد العمال المشاركين', FieldType.number),
    FieldSpec(
      'valueMode',
      'طريقة القيمة',
      FieldType.select,
      options: ['money', 'days', 'note'],
    ),
    FieldSpec('amount', 'القيمة المالية (ج.م)', FieldType.number),
    FieldSpec('days', 'عدد اليوميات', FieldType.number),
    FieldSpec(
      'paidBy',
      'الإضافي اتصرف من حساب مين؟',
      FieldType.custodian,
      nameKey: 'paidByName',
    ),
    FieldSpec('notes', 'ملاحظات البند الإضافي', FieldType.textarea),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'type': 'يوم إضافي',
    'performedBy': 'workers',
    'valueMode': 'money',
    'amount': 0,
    'days': 0,
    'workersCount': 0,
    'paidBy': 'mahmoud_ayman',
    'notes': '',
  },
  tileTitle: (s, r) =>
      '${strOf(r, 'type')} — ${s.projectName(r['projectId'] is num ? (r['projectId'] as num).toInt() : null)}',
  tileSubtitle: (s, r) =>
      '${strOf(r, 'date')} · بأمر ${strOf(r, 'authorizedBy')}',
  tileAmount: (r) => numOf(r, 'amount'),
  describe: (s, r, isNew) =>
      '${isNew ? 'بند إضافي' : 'تعديل بند إضافي'} ${strOf(r, 'type')} ${s.money(numOf(r, 'amount'))}',
);

EntitySpec headcountsSpec() => EntitySpec(
  collection: 'dailyHeadcounts',
  title: 'العدد اليومي الإجباري',
  addTitle: 'تسجيل العدد اليومي',
  icon: Icons.groups_outlined,
  fields: const [
    FieldSpec('date', 'اليوم المطلوب تسجيل عدده', FieldType.date),
    FieldSpec('projectId', 'المشروع', FieldType.project),
    FieldSpec(
      'workersCount',
      'عدد العمال والصنايعية (يومية)',
      FieldType.number,
    ),
    FieldSpec('sculptorsCount', 'عدد النحاتية (يومية نحات)', FieldType.number),
    FieldSpec(
      'expectedDayCount',
      'إجمالي العدد اليومي الإجباري',
      FieldType.number,
    ),
    FieldSpec('expectedNightCount', 'عدد السهرة الإجباري', FieldType.number),
    FieldSpec('supervisorName', 'اسم المشرف', FieldType.text),
    FieldSpec('notes', 'ملاحظات', FieldType.textarea),
  ],
  defaults: (s) => {
    'date': todayIso(),
    'workersCount': 0,
    'sculptorsCount': 0,
    'expectedDayCount': 0,
    'expectedNightCount': 0,
    'supervisorName': '',
    'notes': '',
  },
  tileTitle: (s, r) => 'عدد يوم ${strOf(r, 'date')}',
  tileSubtitle: (s, r) =>
      'إجباري ${s.number(numOf(r, 'expectedDayCount'))} · نحاتية ${s.number(numOf(r, 'sculptorsCount'))} · سهرة ${s.number(numOf(r, 'expectedNightCount'))}',
  tileAmount: (r) => null,
  describe: (s, r, isNew) => 'تسجيل العدد اليومي الإجباري ${strOf(r, 'date')}',
);

EntitySpec? specForCollection(String collection) => switch (collection) {
  'workers' => workersSpec(),
  'projects' => projectsSpec(),
  'advances' => advancesSpec(),
  'expenses' => expensesSpec(),
  'checks' => checksSpec(),
  'deductions' => deductionsSpec(),
  'incomingPayments' => incomingSpec(),
  'custodianTransfers' => transfersSpec(),
  'extras' => extrasSpec(),
  'dailyHeadcounts' => headcountsSpec(),
  _ => null,
};

/// ────────────────────────────────────────────────────────────────────
/// قائمة كيان تكيفية لسطح المكتب:
/// - شاشة واسعة (>= 1000): قائمة + تفاصيل السجل المحدد جنب بعض
///   (master-detail)، تحديد متعدد بمربعات، شريط إجراءات جماعية
///   (تصدير Excel + مجاميع — بدون حذف إطلاقاً)، قائمة كليك يمين،
///   وتنقّل بالكيبورد (أسهم + Enter).
/// - شاشة ضيقة: نفس EntityListPage الحالية بدون أي تغيير سلوك.
/// نفس توقيع EntityListPage عشان الدمج يكون استبدال اسم بس.
class AdaptiveEntityListPage extends StatefulWidget {
  final AppStore store;
  final EntitySpec spec;
  final Widget? header;
  const AdaptiveEntityListPage({
    super.key,
    required this.store,
    required this.spec,
    this.header,
  });

  @override
  State<AdaptiveEntityListPage> createState() => _AdaptiveEntityListPageState();
}

class _AdaptiveEntityListPageState extends State<AdaptiveEntityListPage> {
  String _query = '';
  int? _selectedId;
  final Set<int> _checked = {};
  String _sort =
      'dateDesc'; // dateDesc | dateAsc | amountDesc | amountAsc | title
  final _focusNode = FocusNode();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  AppStore get store => widget.store;
  EntitySpec get spec => widget.spec;
  bool get _compact => store.density == 'compact';
  double get _rowHeight => _compact ? 58 : 74;

  @override
  void dispose() {
    _focusNode.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Rec> get _items {
    var items = [...store.list(spec.collection)];
    if (_query.isNotEmpty) {
      items = items
          .where(
            (r) =>
                spec.tileTitle(store, r).contains(_query) ||
                spec.tileSubtitle(store, r).contains(_query),
          )
          .toList();
    }
    int byDate(Rec a, Rec b) {
      final c = strOf(a, 'date').compareTo(strOf(b, 'date'));
      return c != 0 ? c : intOf(a, 'id').compareTo(intOf(b, 'id'));
    }

    switch (_sort) {
      case 'dateAsc':
        items.sort(byDate);
      case 'amountDesc':
        items.sort(
          (a, b) =>
              (spec.tileAmount(b) ?? 0).compareTo(spec.tileAmount(a) ?? 0),
        );
      case 'amountAsc':
        items.sort(
          (a, b) =>
              (spec.tileAmount(a) ?? 0).compareTo(spec.tileAmount(b) ?? 0),
        );
      case 'title':
        items.sort(
          (a, b) =>
              spec.tileTitle(store, a).compareTo(spec.tileTitle(store, b)),
        );
      default:
        items.sort((a, b) => byDate(b, a));
    }
    return items;
  }

  void _select(List<Rec> items, int index, {bool scroll = true}) {
    if (items.isEmpty) return;
    final i = index.clamp(0, items.length - 1);
    setState(() => _selectedId = intOf(items[i], 'id'));
    if (scroll && _scroll.hasClients) {
      final target = (i * (_rowHeight + 8) - 120).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _exportRecords(List<Rec> records, String label) async {
    await shareXlsx(
      buildSheetWorkbook(store, spec.collection, records),
      '${spec.title}_$label.xlsx',
    );
  }

  Future<void> _contextMenu(
    BuildContext context,
    Rec r,
    Offset position,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        const PopupMenuItem(
          value: 'open',
          child: ListTile(
            leading: Icon(Icons.open_in_new_outlined),
            title: Text('فتح التفاصيل كاملة'),
          ),
        ),
        const PopupMenuItem(
          value: 'edit',
          child: ListTile(
            leading: Icon(Icons.edit_outlined),
            title: Text('تعديل'),
          ),
        ),
        PopupMenuItem(
          value: 'export',
          child: ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: Text(
              spec.collection == 'workers'
                  ? 'تصدير كشف الحضور Excel'
                  : 'تصدير السجل Excel',
            ),
          ),
        ),
        // لا يوجد حذف هنا ولا في أي مكان — قرار إنتاج.
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'open':
        openRecordDetail(this.context, store, spec.collection, r);
      case 'edit':
        Navigator.push(
          this.context,
          MaterialPageRoute(
            builder: (_) =>
                EntityFormPage(store: store, spec: spec, existing: r),
          ),
        );
      case 'export':
        if (spec.collection == 'workers') {
          final att = store
              .list('attendances')
              .where((a) => intOf(a, 'workerId') == intOf(r, 'id'))
              .toList();
          await shareXlsx(
            buildSheetWorkbook(store, 'attendances', att),
            'كشف_${strOf(r, 'name')}_${todayIso()}.xlsx',
          );
        } else {
          await _exportRecords([r], '${intOf(r, 'id')}');
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    // ضيق: السلوك الحالي حرفياً.
    if (MediaQuery.sizeOf(context).width < 1000) {
      return EntityListPage(store: store, spec: spec, header: widget.header);
    }
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final items = _items;
        final selected = items
            .where((r) => intOf(r, 'id') == _selectedId)
            .firstOrNull;
        final checkedRecords = items
            .where((r) => _checked.contains(intOf(r, 'id')))
            .toList();
        final checkedTotal = checkedRecords.fold<double>(
          0,
          (s, r) => s + (spec.tileAmount(r)?.toDouble() ?? 0),
        );
        final total = items.fold<double>(
          0,
          (s, r) => s + (spec.tileAmount(r)?.toDouble() ?? 0),
        );
        final allChecked =
            items.isNotEmpty && checkedRecords.length == items.length;

        return Scaffold(
          appBar: AppBar(
            title: Text(spec.title),
            actions: [
              IconButton(
                tooltip: 'تصدير القسم كله Excel',
                icon: const Icon(Icons.table_chart_outlined),
                onPressed: () => _exportRecords(items, 'الكل'),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EntityFormPage(store: store, spec: spec),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: Text(spec.addTitle),
                ),
              ),
            ],
          ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── القائمة ──
              SizedBox(
                width: 460,
                child: Focus(
                  focusNode: _focusNode,
                  autofocus: true,
                  onKeyEvent: (node, event) {
                    if (event is! KeyDownEvent) return KeyEventResult.ignored;
                    final idx = items.indexWhere(
                      (r) => intOf(r, 'id') == _selectedId,
                    );
                    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                      _select(items, idx < 0 ? 0 : idx + 1);
                      return KeyEventResult.handled;
                    }
                    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                      _select(items, idx < 0 ? 0 : idx - 1);
                      return KeyEventResult.handled;
                    }
                    if (event.logicalKey == LogicalKeyboardKey.enter &&
                        selected != null) {
                      openRecordDetail(
                        context,
                        store,
                        spec.collection,
                        selected,
                      );
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Column(
                          children: [
                            if (widget.header != null) widget.header!,
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    decoration: const InputDecoration(
                                      hintText:
                                          'ابحث… (أسهم للتنقل، Enter للتفاصيل)',
                                      prefixIcon: Icon(Icons.search),
                                      isDense: true,
                                    ),
                                    onChanged: (v) =>
                                        setState(() => _query = v.trim()),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PopupMenuButton<String>(
                                  tooltip: 'الترتيب',
                                  icon: const Icon(Icons.sort_outlined),
                                  initialValue: _sort,
                                  onSelected: (v) => setState(() => _sort = v),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'dateDesc',
                                      child: Text('الأحدث أولاً'),
                                    ),
                                    PopupMenuItem(
                                      value: 'dateAsc',
                                      child: Text('الأقدم أولاً'),
                                    ),
                                    PopupMenuItem(
                                      value: 'amountDesc',
                                      child: Text('المبلغ: الأكبر أولاً'),
                                    ),
                                    PopupMenuItem(
                                      value: 'amountAsc',
                                      child: Text('المبلغ: الأصغر أولاً'),
                                    ),
                                    PopupMenuItem(
                                      value: 'title',
                                      child: Text('بالاسم'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Checkbox(
                                  tristate: true,
                                  value: allChecked
                                      ? true
                                      : (checkedRecords.isEmpty ? false : null),
                                  onChanged: (v) => setState(() {
                                    if (v == true) {
                                      _checked.addAll(
                                        items.map((r) => intOf(r, 'id')),
                                      );
                                    } else {
                                      _checked.removeAll(
                                        items.map((r) => intOf(r, 'id')),
                                      );
                                    }
                                  }),
                                ),
                                const Text(
                                  'تحديد الكل',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const Spacer(),
                                Text(
                                  '${store.number(items.length)} سجل · ${store.money(total)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (checkedRecords.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: DortmunColors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: DortmunColors.blue.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'محدد ${store.number(checkedRecords.length)} · المجموع ${store.money(checkedTotal)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    _exportRecords(checkedRecords, 'المحدد'),
                                icon: const Icon(
                                  Icons.download_outlined,
                                  size: 18,
                                ),
                                label: const Text('تصدير المحدد Excel'),
                              ),
                              IconButton(
                                tooltip: 'إلغاء التحديد',
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(_checked.clear),
                              ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: items.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: EmptyState(
                                  'لا توجد سجلات بعد — ابدأ بالإضافة من الزر فوق',
                                ),
                              )
                            : ListView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  24,
                                ),
                                itemCount: items.length,
                                itemBuilder: (context, i) {
                                  final r = items[i];
                                  final id = intOf(r, 'id');
                                  final isSelected = id == _selectedId;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: GestureDetector(
                                      onSecondaryTapDown: (d) {
                                        _select(items, i, scroll: false);
                                        _contextMenu(
                                          context,
                                          r,
                                          d.globalPosition,
                                        );
                                      },
                                      child: Card(
                                        margin: EdgeInsets.zero,
                                        color: isSelected
                                            ? DortmunColors.blue.withValues(
                                                alpha: 0.12,
                                              )
                                            : null,
                                        shape: isSelected
                                            ? RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                side: BorderSide(
                                                  color: DortmunColors.blue
                                                      .withValues(alpha: 0.6),
                                                  width: 1.6,
                                                ),
                                              )
                                            : null,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          hoverColor: DortmunColors.blue
                                              .withValues(alpha: 0.06),
                                          onTap: () {
                                            _focusNode.requestFocus();
                                            _select(items, i, scroll: false);
                                          },
                                          onDoubleTap: () => openRecordDetail(
                                            context,
                                            store,
                                            spec.collection,
                                            r,
                                          ),
                                          child: SizedBox(
                                            height: _rowHeight,
                                            child: Row(
                                              children: [
                                                Checkbox(
                                                  value: _checked.contains(id),
                                                  onChanged: (v) =>
                                                      setState(() {
                                                        if (v == true) {
                                                          _checked.add(id);
                                                        } else {
                                                          _checked.remove(id);
                                                        }
                                                      }),
                                                ),
                                                CircleAvatar(
                                                  child: Icon(
                                                    spec.icon,
                                                    size: 20,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        spec.tileTitle(
                                                          store,
                                                          r,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                      Text(
                                                        spec.tileSubtitle(
                                                          store,
                                                          r,
                                                        ),
                                                        maxLines: _compact
                                                            ? 1
                                                            : 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          color: Theme.of(context)
                                                              .colorScheme
                                                              .onSurfaceVariant,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (spec.tileAmount(r) != null)
                                                  Padding(
                                                    padding:
                                                        const EdgeInsetsDirectional.only(
                                                          end: 14,
                                                        ),
                                                    child: MoneyText(
                                                      store,
                                                      spec.tileAmount(r)!,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              // ── التفاصيل ──
              Expanded(
                child: selected == null
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(32),
                          child: EmptyState(
                            'اختار سجل من القائمة عشان تفاصيله تظهر هنا — أو تنقّل بالأسهم',
                            icon: Icons.touch_app_outlined,
                          ),
                        ),
                      )
                    : detailBodyFor(store, spec.collection, selected),
              ),
            ],
          ),
        );
      },
    );
  }
}
