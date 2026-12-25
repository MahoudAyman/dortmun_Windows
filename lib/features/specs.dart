import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../widgets/entity_form.dart';

/// تعريفات الشاشات بنفس حقول الموقع الحالي.
EntitySpec workersSpec() => EntitySpec(
      collection: 'workers',
      title: 'العمال والنحاتية',
      addTitle: 'إضافة عامل / نحات',
      icon: Icons.engineering_outlined,
      fields: const [
        FieldSpec('name', 'اسم العامل / النحات *', FieldType.text, required: true),
        FieldSpec('role', 'المهنة *', FieldType.select, options: workerRoles),
        FieldSpec('workerDayRate', 'سعر اليومية (ج.م) *', FieldType.number, required: true),
        FieldSpec('workerNightRate', 'سعر السهرة (ج.م) *', FieldType.number, required: true),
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
        FieldSpec('companyDayRate', 'يومية الشركة (ج.م) *', FieldType.number, required: true),
        FieldSpec('companyNightRate', 'سهرة الشركة (ج.م) *', FieldType.number, required: true),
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
        FieldSpec('fundedBy', 'السلفة اتصرفت من حساب مين؟', FieldType.custodian,
            nameKey: 'fundedByName'),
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
          r['workerId'] is num ? (r['workerId'] as num).toInt() : null),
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
        FieldSpec('category', 'الفئة *', FieldType.select,
            options: ['مواصلات', 'أكل', 'أدوات', 'صيانة', 'رسوم سحب شيك', 'أخرى']),
        FieldSpec('amount', 'المبلغ (ج.م) *', FieldType.number, required: true),
        FieldSpec('date', 'التاريخ *', FieldType.date),
        FieldSpec('projectId', 'المشروع المرتبط', FieldType.project),
        FieldSpec('checkId', 'اتصرف من شيك إيه؟', FieldType.check),
        FieldSpec('note', 'ملاحظة', FieldType.text),
        FieldSpec('paidBy', 'المصروف اتدفع من حساب مين؟', FieldType.custodian,
            nameKey: 'paidByName'),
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
        FieldSpec('direction', 'اتجاه الشيك *', FieldType.select,
            options: ['وارد', 'صادر']),
        FieldSpec('number', 'رقم الشيك *', FieldType.text, required: true),
        FieldSpec('bank', 'البنك *', FieldType.text, required: true),
        FieldSpec('amount', 'قيمة الشيك الكلية (ج.م) *', FieldType.number, required: true),
        FieldSpec('withdrawnAmount', 'المبلغ المسحوب منه (ج.م)', FieldType.number),
        FieldSpec('withdrawalFee', 'رسوم / مصاريف السحب (ج.م)', FieldType.number),
        FieldSpec('dueDate', 'تاريخ الاستحقاق *', FieldType.date),
        FieldSpec('status', 'الحالة *', FieldType.select,
            options: ['معلق', 'اتصرف', 'مرتجع']),
        FieldSpec('projectId', 'ربط بأي مشروع / فيلا', FieldType.project),
        FieldSpec('custodian', 'الشيك وصل / اتصرف من حساب مين؟',
            FieldType.custodian, nameKey: 'custodianName'),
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
        FieldSpec('workerId', 'العامل / النحات *', FieldType.worker, required: true),
        FieldSpec('mode', 'نوع الخصم *', FieldType.select,
            options: ['half_day', 'day', 'quarter_day', 'money']),
        FieldSpec('amount', 'قيمة الخصم (ج.م) *', FieldType.number, required: true),
        FieldSpec('daysDeducted', 'الأيام المخصومة', FieldType.number),
        FieldSpec('date', 'التاريخ', FieldType.date),
        FieldSpec('projectId', 'المشروع', FieldType.project),
        FieldSpec('reason', 'سبب الخصم *', FieldType.select, options: [
          'تأخير عن مواعيد العمل',
          'غياب بدون إذن مسبق',
          'إتلاف عدة أو خامات بالموقع',
          'ملاحظات على جودة الشغل / النحت',
          'انصراف مبكر قبل انتهاء اليومية',
          'خصم إداري آخر',
        ]),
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
          r['workerId'] is num ? (r['workerId'] as num).toInt() : null),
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
        FieldSpec('sourceType', 'وصلني من مين؟ *', FieldType.select,
            options: ['شركة', 'شخص', 'شيك', 'مستخلص', 'أخرى']),
        FieldSpec('sourceName', 'اسم الشركة أو الشخص *', FieldType.text, required: true),
        FieldSpec('amount', 'المبلغ اللي وصلني (ج.م) *', FieldType.number, required: true),
        FieldSpec('method', 'طريقة الاستلام', FieldType.select, options: [
          'نقدي',
          'تحويل بنكي',
          'إنستا باي / محفظة',
          'محفظة إلكترونية',
          'شيك',
        ]),
        FieldSpec('date', 'التاريخ', FieldType.date),
        FieldSpec('projectId', 'راح لحساب مشروع إيه؟', FieldType.project),
        FieldSpec('checkNumber', 'رقم الشيك / المرجع', FieldType.text),
        FieldSpec('receivedBy', 'الفلوس دي وصلت لمين؟', FieldType.custodian,
            nameKey: 'receivedByName'),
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
        FieldSpec('kind', 'نوع الحركة *', FieldType.select,
            options: ['transfer', 'pocket_withdrawal']),
        FieldSpec('date', 'التاريخ *', FieldType.date),
        FieldSpec('amount', 'المبلغ (ج.م) *', FieldType.number, required: true),
        FieldSpec('withdrawalFee', 'مصاريف السحب (ج.م)', FieldType.number),
        FieldSpec('fromCustodian', 'من أمين (المرسل / صاحب المحفظة) *',
            FieldType.custodian, nameKey: 'fromCustodianName'),
        FieldSpec('toCustodian', 'إلى أمين (المستلم) *', FieldType.custodian,
            nameKey: 'toCustodianName'),
        FieldSpec('method', 'طريقة التحويل', FieldType.select,
            options: ['فودافون كاش', 'إنستا باي', 'تحويل بنكي', 'نقدي']),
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
        FieldSpec('type', 'نوع الإضافي *', FieldType.select,
            options: ['يوم إضافي', 'نص إضافي', '10 أيام', 'مخصص']),
        FieldSpec('authorizedBy', 'الأمر من (المهندس / المشرف) *', FieldType.text, required: true),
        FieldSpec('performedBy', 'التنفيذ', FieldType.select,
            options: ['workers', 'self']),
        FieldSpec('workersCount', 'عدد العمال المشاركين', FieldType.number),
        FieldSpec('valueMode', 'طريقة القيمة', FieldType.select,
            options: ['money', 'days', 'note']),
        FieldSpec('amount', 'القيمة المالية (ج.م)', FieldType.number),
        FieldSpec('days', 'عدد اليوميات', FieldType.number),
        FieldSpec('paidBy', 'الإضافي اتصرف من حساب مين؟', FieldType.custodian,
            nameKey: 'paidByName'),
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
        FieldSpec('workersCount', 'عدد العمال والصنايعية (يومية)', FieldType.number),
        FieldSpec('sculptorsCount', 'عدد النحاتية (يومية نحات)', FieldType.number),
        FieldSpec('expectedDayCount', 'إجمالي العدد اليومي الإجباري', FieldType.number),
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
