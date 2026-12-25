/// نماذج البيانات — السجلات تُحفظ كخرائط JSON كما هي في الـ snapshot
/// الحالي تماماً، حتى لا يضيع أي حقل عند المزامنة مع الموقع.
typedef Rec = Map<String, dynamic>;

double numOf(Rec r, String key) {
  final v = r[key];
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

int intOf(Rec r, String key) => numOf(r, key).round();

String strOf(Rec r, String key) => r[key]?.toString() ?? '';

bool boolOf(Rec r, String key) => r[key] == true;

const custodianIds = [
  'mahmoud_ayman',
  'mahmoud_hamada',
  'ayman_hassan',
  'other',
];

const custodianNames = {
  'mahmoud_ayman': 'محمود أيمن',
  'mahmoud_hamada': 'محمود حماده',
  'ayman_hassan': 'ايمن حسان',
  'other': 'أخرى',
};

String custodianLabel(String? id, [String? customName]) {
  if (id == null || id.isEmpty) return '—';
  if (id == 'other') {
    final n = customName?.trim() ?? '';
    return n.isEmpty ? 'أخرى' : n;
  }
  return custodianNames[id] ?? id;
}

const workerRoles = [
  'نحات',
  'نجار',
  'عامل',
  'مشرف',
  'نقاش',
  'حداد',
  'بناء',
  'كهربائي',
  'سباك',
  'مبلط',
  'أخرى',
];

/// مجموعات الـ snapshot بنفس أسمائها في الكود الحالي.
const collections = [
  'workers',
  'projects',
  'attendances',
  'advances',
  'deductions',
  'dailyHeadcounts',
  'settlements',
  'extracts',
  'extractLines',
  'extras',
  'extraCashes',
  'checks',
  'expenses',
  'incomingPayments',
  'custodianTransfers',
  'auditLogs',
  'devices',
];

Rec defaultSettings() => {
      'companyName': 'دورتمون للمقاولات',
      'monthlyDayCap': 30,
      'expectedMonthlyDays': 26,
      'capMode': 'confirm',
      'paydayDayOfMonth': 15,
      'mandatoryDailyHeadcount': false,
      'defaultWorkerDayRate': 400,
      'defaultWorkerNightRate': 200,
      'defaultCompanyDayRate': 550,
      'defaultCompanyNightRate': 275,
      'defaultProjectId': null,
      'pinHash': null,
      'lastBackupDate': null,
      'backupReminderDays': 7,
      'numeralMode': 'ar',
      'darkMode': false,
      'lockedMonths': <String>[],
      'taxRates': [
        {'name': 'بدون ضريبة', 'rate': 0},
        {'name': 'منبع مقاولات', 'rate': 1},
        {'name': 'تأمينات ومصاريف إدارية', 'rate': 3},
        {'name': 'مقاولات شاملة', 'rate': 5},
        {'name': 'قيمة مضافة', 'rate': 14},
      ],
      'engineers': <String>[],
      'supervisors': <String>[],
      'notes': '',
    };
