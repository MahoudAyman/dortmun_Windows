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

/// فتح نموذج إضافة/تعديل: على سطح المكتب حوار مدمج في المنتصف
/// (لا صفحة موبايل كاملة ولا Bottom Sheet)، وعلى الشاشة الضيقة صفحة عادية.
/// الحفظ يغلق الحوار بنفس Navigator.pop الموجود في EntityFormPage.
Future<bool?> openEntityForm(
  BuildContext context,
  AppStore store,
  EntitySpec spec, {
  Rec? existing,
}) {
  if (MediaQuery.sizeOf(context).width < 760) {
    return Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EntityFormPage(store: store, spec: spec, existing: existing),
      ),
    );
  }
  final size = MediaQuery.sizeOf(context);
  return showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: SizedBox(
        width: 640,
        height: (size.height - 56).clamp(420.0, 780.0),
        child: EntityFormPage(store: store, spec: spec, existing: existing),
      ),
    ),
  );
}

/// عمود في جدول البيانات.
class _Column {
  final String key; // 'title' | 'amount' | field key
  final String label;
  final int flex;
  final bool numeric;
  final bool endAlign;
  final FieldSpec? field;
  const _Column(
    this.key,
    this.label, {
    this.flex = 2,
    this.numeric = false,
    this.endAlign = false,
    this.field,
  });
}

/// ────────────────────────────────────────────────────────────────────
/// قائمة كيان كجدول بيانات سطح مكتب حقيقي:
/// - أعمدة مشتقة من حقول الكيان، عناوين قابلة للفرز بالنقر.
/// - صفوف كثيفة (32px مدمجة)، تظليل متناوب، hover، تحديد متعدد
///   بمربعات مع مجاميع في شريط سفلي (تصدير فقط — بدون حذف إطلاقاً).
/// - شريط أدوات: بحث + فلاتر سريعة + تصدير + إضافة (حوار).
/// - مفتش تفاصيل جانبي عند تحديد صف، ودبل كليك/Enter للتفاصيل الكاملة.
/// - كيبورد: أسهم، Enter، مسافة للتحديد، Ctrl+A للكل، Home/End.
/// - embedded: بدون Scaffold/AppBar للعرض داخل تبويب مساحة العمل.
/// - شاشة ضيقة غير مدمجة: نفس EntityListPage الحالية بدون تغيير سلوك.
class AdaptiveEntityListPage extends StatefulWidget {
  final AppStore store;
  final EntitySpec spec;
  final Widget? header;

  /// داخل تبويب مساحة العمل: لا Scaffold ولا AppBar.
  final bool embedded;

  /// فتح سجل في تبويب تفاصيل (يمرره الشيل)؛ بدونه يُفتح بصفحة مدفوعة.
  final void Function(String collection, Rec record)? onOpenRecord;
  const AdaptiveEntityListPage({
    super.key,
    required this.store,
    required this.spec,
    this.header,
    this.embedded = false,
    this.onOpenRecord,
  });

  @override
  State<AdaptiveEntityListPage> createState() => _AdaptiveEntityListPageState();
}

class _AdaptiveEntityListPageState extends State<AdaptiveEntityListPage> {
  String _query = '';
  int? _selectedId;
  final Set<int> _checked = {};
  String _filter = 'all';
  String? _sortKey;
  bool _sortAsc = false;
  bool _inspector = true;
  final _focusNode = FocusNode();
  final _scroll = ScrollController();

  AppStore get store => widget.store;
  EntitySpec get spec => widget.spec;
  bool get _compact => store.density == 'compact';
  double get _rowHeight => _compact ? 32 : 42;

  @override
  void dispose() {
    _focusNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ── الأعمدة ──

  static const _titleLabels = {
    'workers': 'العامل / النحات',
    'projects': 'المشروع',
    'advances': 'العامل',
    'expenses': 'الفئة',
    'checks': 'الشيك',
    'deductions': 'العامل',
    'incomingPayments': 'المصدر',
    'custodianTransfers': 'الحركة',
    'extras': 'البند',
    'dailyHeadcounts': 'اليوم',
  };

  /// حقول لا تظهر كأعمدة لأنها مكررة مع العنوان أو المبلغ أو نص حر طويل.
  static const _skipFields = {
    'amount',
    'name',
    'workerId',
    'category',
    'number',
    'bank',
    'sourceName',
    'notes',
    'note',
    'reason',
    'phone',
  };

  bool get _hasAmount => spec.tileAmount(const {}) != null;

  List<_Column> get _columns {
    final cols = <_Column>[
      _Column('title', _titleLabels[spec.collection] ?? 'البيان', flex: 3),
    ];
    var added = 0;
    for (final f in spec.fields) {
      if (added >= 4) break;
      if (f.type == FieldType.textarea) continue;
      if (_skipFields.contains(f.key)) continue;
      // نوع الإضافي جزء من العنوان أصلاً.
      if (spec.collection == 'extras' && f.key == 'type') continue;
      cols.add(
        _Column(
          f.key,
          f.label.replaceAll(' *', ''),
          flex: f.type == FieldType.date ? 2 : 2,
          numeric: f.type == FieldType.number,
          endAlign: f.type == FieldType.number,
          field: f,
        ),
      );
      added++;
    }
    if (_hasAmount) {
      cols.add(
        const _Column(
          'amount',
          'المبلغ',
          flex: 2,
          numeric: true,
          endAlign: true,
        ),
      );
    }
    return cols;
  }

  String _cellValue(_Column col, Rec r) {
    if (col.key == 'title') return spec.tileTitle(store, r);
    if (col.key == 'amount') {
      final v = spec.tileAmount(r);
      return v == null ? '—' : store.money(v);
    }
    final f = col.field!;
    switch (f.type) {
      case FieldType.worker:
        return store.workerName(
          r[f.key] is num ? (r[f.key] as num).toInt() : null,
        );
      case FieldType.project:
        return store.projectName(
          r[f.key] is num ? (r[f.key] as num).toInt() : null,
        );
      case FieldType.check:
        final check = store.byId(
          'checks',
          r[f.key] is num ? (r[f.key] as num).toInt() : null,
        );
        return check == null ? '—' : 'شيك ${strOf(check, 'number')}';
      case FieldType.custodian:
        return custodianLabel(
          strOf(r, f.key),
          f.nameKey == null ? null : strOf(r, f.nameKey!),
        );
      case FieldType.paidFrom:
        return strOf(r, f.key) == 'vodafone' ? 'فودافون كاش' : 'الجيب';
      case FieldType.boolean:
        if (f.key == 'active') return boolOf(r, f.key) ? 'نشط' : 'غير نشط';
        return boolOf(r, f.key) ? 'نعم' : 'لا';
      case FieldType.number:
        final v = numOf(r, f.key);
        final k = f.key.toLowerCase();
        if (k.contains('amount') || k.contains('rate') || k.contains('fee')) {
          return store.money(v);
        }
        return store.number(v, decimals: v % 1 == 0 ? 0 : 2);
      case FieldType.select:
        return _selectLabel(strOf(r, f.key));
      case FieldType.date:
      case FieldType.text:
      case FieldType.textarea:
        final v = strOf(r, f.key).trim();
        return v.isEmpty ? '—' : v;
    }
  }

  String _selectLabel(String v) => switch (v) {
    'half_day' => 'نص يوم',
    'day' => 'يوم كامل',
    'quarter_day' => 'ربع يوم',
    'money' => 'فلوس',
    'days' => 'يوميات',
    'note' => 'ملحوظة',
    'transfer' => 'تحويل',
    'pocket_withdrawal' => 'سحب جيب',
    'workers' => 'العمال',
    'self' => 'بنفسي',
    '' => '—',
    _ => v,
  };

  // ── الفلاتر السريعة ──

  List<(String, String)> get _filterOptions {
    switch (spec.collection) {
      case 'advances':
      case 'deductions':
        return const [
          ('all', 'الكل'),
          ('open', 'المفتوحة'),
          ('settled', 'المتسوية'),
        ];
      case 'checks':
        return const [
          ('all', 'الكل'),
          ('معلق', 'معلقة'),
          ('اتصرف', 'اتصرفت'),
          ('مرتجع', 'مرتجعة'),
        ];
      case 'workers':
      case 'projects':
        return const [
          ('all', 'الكل'),
          ('active', 'النشطة'),
          ('inactive', 'غير النشطة'),
        ];
      case 'expenses':
        final cats = <String>{
          for (final r in store.list('expenses')) strOf(r, 'category'),
        }.where((c) => c.isNotEmpty).take(7);
        return [('all', 'الكل'), for (final c in cats) (c, c)];
      case 'incomingPayments':
        final types = <String>{
          for (final r in store.list('incomingPayments'))
            strOf(r, 'sourceType'),
        }.where((c) => c.isNotEmpty).take(6);
        return [('all', 'الكل'), for (final c in types) (c, c)];
      default:
        return const [];
    }
  }

  bool _passesFilter(Rec r) {
    if (_filter == 'all') return true;
    switch (spec.collection) {
      case 'advances':
      case 'deductions':
        return _filter == 'open'
            ? r['settlementId'] == null
            : r['settlementId'] != null;
      case 'checks':
        return strOf(r, 'status') == _filter;
      case 'workers':
      case 'projects':
        return _filter == 'active' ? boolOf(r, 'active') : !boolOf(r, 'active');
      case 'expenses':
        return strOf(r, 'category') == _filter;
      case 'incomingPayments':
        return strOf(r, 'sourceType') == _filter;
      default:
        return true;
    }
  }

  // ── البيانات والفرز ──

  String get _effectiveSortKey {
    if (_sortKey != null) return _sortKey!;
    // الافتراضي: الأحدث أولاً لو فيه عمود تاريخ، وإلا بالعنوان.
    for (final c in _columns) {
      if (c.field?.type == FieldType.date) return c.key;
    }
    return 'title';
  }

  bool get _effectiveSortAsc =>
      _sortKey == null ? _effectiveSortKey == 'title' : _sortAsc;

  List<Rec> get _items {
    var items = store.list(spec.collection).where(_passesFilter).toList();
    if (_query.isNotEmpty) {
      items = items
          .where(
            (r) =>
                spec.tileTitle(store, r).contains(_query) ||
                spec.tileSubtitle(store, r).contains(_query),
          )
          .toList();
    }
    final key = _effectiveSortKey;
    final col = _columns.where((c) => c.key == key).firstOrNull;
    int compare(Rec a, Rec b) {
      int c;
      if (key == 'amount') {
        c = (spec.tileAmount(a) ?? 0).compareTo(spec.tileAmount(b) ?? 0);
      } else if (col?.numeric ?? false) {
        c = numOf(a, key).compareTo(numOf(b, key));
      } else if (col?.field?.type == FieldType.date) {
        c = strOf(a, key).compareTo(strOf(b, key));
      } else if (key == 'title') {
        c = spec.tileTitle(store, a).compareTo(spec.tileTitle(store, b));
      } else {
        c = _cellValue(col!, a).compareTo(_cellValue(col, b));
      }
      if (c == 0) c = intOf(a, 'id').compareTo(intOf(b, 'id'));
      return _effectiveSortAsc ? c : -c;
    }

    items.sort(compare);
    return items;
  }

  void _toggleSort(String key) {
    setState(() {
      if (_effectiveSortKey == key) {
        _sortKey = key;
        _sortAsc = !_effectiveSortAsc;
      } else {
        _sortKey = key;
        _sortAsc = key == 'title';
      }
    });
  }

  void _select(List<Rec> items, int index, {bool scroll = true}) {
    if (items.isEmpty) return;
    final i = index.clamp(0, items.length - 1);
    setState(() => _selectedId = intOf(items[i], 'id'));
    if (scroll && _scroll.hasClients) {
      final top = i * _rowHeight;
      final viewTop = _scroll.offset;
      final viewBottom = viewTop + _scroll.position.viewportDimension;
      double? target;
      if (top < viewTop) {
        target = top;
      } else if (top + _rowHeight > viewBottom) {
        target = top + _rowHeight - _scroll.position.viewportDimension;
      }
      if (target != null) {
        _scroll.animateTo(
          target.clamp(0.0, _scroll.position.maxScrollExtent),
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
        );
      }
    }
  }

  void _openRecord(Rec r) {
    if (widget.onOpenRecord != null) {
      widget.onOpenRecord!(spec.collection, r);
    } else {
      openRecordDetail(context, store, spec.collection, r);
    }
  }

  Future<void> _exportRecords(List<Rec> records, String label) async {
    await shareXlsx(
      buildSheetWorkbook(store, spec.collection, records),
      '${spec.title}_$label.xlsx',
    );
  }

  Future<void> _contextMenu(Rec r, Offset position) async {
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
          height: 36,
          child: Row(
            children: [
              Icon(Icons.open_in_new_outlined, size: 17),
              SizedBox(width: 9),
              Text('فتح التفاصيل كاملة'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'edit',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 17),
              SizedBox(width: 9),
              Text('تعديل'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'export',
          height: 36,
          child: Row(
            children: [
              const Icon(Icons.table_chart_outlined, size: 17),
              const SizedBox(width: 9),
              Text(
                spec.collection == 'workers'
                    ? 'تصدير كشف الحضور Excel'
                    : 'تصدير السجل Excel',
              ),
            ],
          ),
        ),
        // لا يوجد حذف هنا ولا في أي مكان — قرار إنتاج.
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'open':
        _openRecord(r);
      case 'edit':
        await openEntityForm(context, store, spec, existing: r);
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
    // ضيق وغير مدمج: السلوك الحالي حرفياً.
    if (!widget.embedded && MediaQuery.sizeOf(context).width < 1000) {
      return EntityListPage(store: store, spec: spec, header: widget.header);
    }
    final body = AnimatedBuilder(
      animation: store,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) => _workspace(context, constraints),
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(spec.title)),
      body: body,
    );
  }

  Widget _workspace(BuildContext context, BoxConstraints constraints) {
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
    final showInspector = _inspector && constraints.maxWidth >= 1150;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Focus(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (node, event) => _onKey(event, items, selected),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.header != null) widget.header!,
                _toolbar(context, items),
                Expanded(child: _table(context, items)),
                _totalsFooter(
                  context,
                  items,
                  total,
                  checkedRecords,
                  checkedTotal,
                ),
              ],
            ),
          ),
        ),
        if (showInspector) ...[
          VerticalDivider(width: 1, color: DortmunColors.fluentBorder(dark)),
          SizedBox(width: 350, child: _inspectorPanel(context, selected)),
        ],
      ],
    );
  }

  KeyEventResult _onKey(KeyEvent event, List<Rec> items, Rec? selected) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final idx = items.indexWhere((r) => intOf(r, 'id') == _selectedId);
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final ctrl =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight);
    if (ctrl && event.logicalKey == LogicalKeyboardKey.keyA) {
      setState(() => _checked.addAll(items.map((r) => intOf(r, 'id'))));
      return KeyEventResult.handled;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _select(items, idx < 0 ? 0 : idx + 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        _select(items, idx < 0 ? 0 : idx - 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.pageDown:
        _select(items, idx < 0 ? 0 : idx + 10);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.pageUp:
        _select(items, idx < 0 ? 0 : idx - 10);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.home:
        _select(items, 0);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.end:
        _select(items, items.length - 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
        if (selected != null) {
          _openRecord(selected);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      case LogicalKeyboardKey.space:
        if (selected != null) {
          final id = intOf(selected, 'id');
          setState(() {
            if (_checked.contains(id)) {
              _checked.remove(id);
            } else {
              _checked.add(id);
            }
          });
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      default:
        return KeyEventResult.ignored;
    }
  }

  Widget _toolbar(BuildContext context, List<Rec> items) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final filters = _filterOptions;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 250,
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'ابحث في القائمة…',
                prefixIcon: Icon(Icons.search, size: 17),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          if (filters.isNotEmpty) ...[
            const SizedBox(width: 10),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (value, label) in filters)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 5),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _filter == value,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) => setState(() => _filter = value),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ] else
            const Spacer(),
          const SizedBox(width: 8),
          CompactButton(
            icon: Icons.table_chart_outlined,
            label: 'تصدير',
            tooltip: 'تصدير المعروض Excel',
            onPressed: () => _exportRecords(items, 'المعروض'),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: _inspector ? 'إخفاء مفتش التفاصيل' : 'إظهار مفتش التفاصيل',
            child: IconButton(
              icon: Icon(
                _inspector ? Icons.view_sidebar : Icons.view_sidebar_outlined,
                size: 19,
              ),
              onPressed: () => setState(() => _inspector = !_inspector),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.icon(
            onPressed: () => openEntityForm(context, store, spec),
            icon: const Icon(Icons.add, size: 17),
            label: Text(spec.addTitle),
          ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, List<Rec> items) {
    final columns = _columns;
    final allChecked =
        items.isNotEmpty &&
        items.every((r) => _checked.contains(intOf(r, 'id')));
    final someChecked = items.any((r) => _checked.contains(intOf(r, 'id')));
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = constraints.maxWidth < 720
            ? 720.0
            : constraints.maxWidth;
        final table = SizedBox(
          width: tableWidth,
          child: Column(
            children: [
              _headerRow(context, columns, items, allChecked, someChecked),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: EmptyState(
                            'لا توجد سجلات مطابقة — غيّر البحث أو الفلتر، أو أضف من الزر فوق',
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        itemExtent: _rowHeight,
                        itemCount: items.length,
                        itemBuilder: (context, i) =>
                            _row(context, columns, items, i),
                      ),
              ),
            ],
          ),
        );
        if (constraints.maxWidth >= 720) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: table,
        );
      },
    );
  }

  Widget _headerRow(
    BuildContext context,
    List<_Column> columns,
    List<Rec> items,
    bool allChecked,
    bool someChecked,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sortKey = _effectiveSortKey;
    final asc = _effectiveSortAsc;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        border: Border(
          bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Checkbox(
              tristate: true,
              value: allChecked ? true : (someChecked ? null : false),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _checked.addAll(items.map((r) => intOf(r, 'id')));
                } else {
                  _checked.removeAll(items.map((r) => intOf(r, 'id')));
                }
              }),
            ),
          ),
          for (final col in columns)
            Expanded(
              flex: col.flex,
              child: InkWell(
                onTap: () => _toggleSort(col.key),
                hoverColor: DortmunColors.hoverOverlay(dark),
                child: Row(
                  mainAxisAlignment: col.endAlign
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(
                        col.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: sortKey == col.key
                              ? DortmunColors.accent(dark)
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (sortKey == col.key)
                      Icon(
                        asc ? Icons.arrow_upward : Icons.arrow_downward,
                        size: 13,
                        color: DortmunColors.accent(dark),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    List<_Column> columns,
    List<Rec> items,
    int i,
  ) {
    final r = items[i];
    final id = intOf(r, 'id');
    final isSelected = id == _selectedId;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onSecondaryTapDown: (d) {
        _select(items, i, scroll: false);
        _contextMenu(r, d.globalPosition);
      },
      child: InkWell(
        onTap: () {
          _focusNode.requestFocus();
          _select(items, i, scroll: false);
        },
        onDoubleTap: () => _openRecord(r),
        hoverColor: DortmunColors.hoverOverlay(dark),
        child: Container(
          height: _rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? DortmunColors.selection(dark)
                : i.isOdd
                ? (dark
                      ? Colors.white.withValues(alpha: 0.025)
                      : Colors.black.withValues(alpha: 0.018))
                : Colors.transparent,
            border: Border(
              bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
              right: BorderSide(
                color: isSelected
                    ? DortmunColors.accent(dark)
                    : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: Checkbox(
                  value: _checked.contains(id),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _checked.add(id);
                    } else {
                      _checked.remove(id);
                    }
                  }),
                ),
              ),
              for (final col in columns)
                Expanded(
                  flex: col.flex,
                  child: TableCellText(
                    _cellValue(col, r),
                    bold: col.key == 'title' || col.key == 'amount',
                    muted: col.key != 'title' && col.key != 'amount',
                    align: col.endAlign ? TextAlign.end : TextAlign.start,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _totalsFooter(
    BuildContext context,
    List<Rec> items,
    double total,
    List<Rec> checkedRecords,
    double checkedTotal,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: DortmunColors.acrylic(dark),
        border: Border(
          top: BorderSide(color: DortmunColors.fluentBorder(dark)),
        ),
      ),
      child: Row(
        children: [
          Text(
            'المعروض ${store.number(items.length)} سجل',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          if (_hasAmount) ...[
            const SizedBox(width: 14),
            Text(
              'المجموع ${store.money(total)}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
            ),
          ],
          if (checkedRecords.isNotEmpty) ...[
            const SizedBox(width: 14),
            Text(
              'المحدد ${store.number(checkedRecords.length)}'
              '${_hasAmount ? ' · مجموعهم ${store.money(checkedTotal)}' : ''}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: DortmunColors.accent(dark),
              ),
            ),
            const SizedBox(width: 8),
            CompactButton(
              icon: Icons.download_outlined,
              label: 'تصدير المحدد',
              onPressed: () => _exportRecords(checkedRecords, 'المحدد'),
            ),
            IconButton(
              tooltip: 'إلغاء التحديد',
              icon: const Icon(Icons.close, size: 16),
              onPressed: () => setState(_checked.clear),
            ),
          ],
          const Spacer(),
          Flexible(
            child: Text(
              'دبل كليك أو Enter للتفاصيل · الأسهم للتنقل · مسافة للتحديد · Ctrl+A للكل',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inspectorPanel(BuildContext context, Rec? selected) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: DortmunColors.acrylic(dark),
            border: Border(
              bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
            ),
          ),
          child: Row(
            children: [
              Icon(spec.icon, size: 16, color: DortmunColors.amberDark),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  selected == null
                      ? 'مفتش التفاصيل'
                      : spec.tileTitle(store, selected),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (selected != null) ...[
                IconButton(
                  tooltip: 'تعديل',
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  onPressed: () =>
                      openEntityForm(context, store, spec, existing: selected),
                ),
                IconButton(
                  tooltip: 'فتح التفاصيل كاملة',
                  icon: const Icon(Icons.open_in_new_outlined, size: 17),
                  onPressed: () => _openRecord(selected),
                ),
              ],
              IconButton(
                tooltip: 'إخفاء المفتش',
                icon: const Icon(Icons.close, size: 17),
                onPressed: () => setState(() => _inspector = false),
              ),
            ],
          ),
        ),
        Expanded(
          child: selected == null
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: EmptyState(
                      'اختار سجل من الجدول عشان ملخصه يظهر هنا — أو تنقّل بالأسهم',
                      icon: Icons.touch_app_outlined,
                    ),
                  ),
                )
              : detailBodyFor(store, spec.collection, selected),
        ),
      ],
    );
  }
}
