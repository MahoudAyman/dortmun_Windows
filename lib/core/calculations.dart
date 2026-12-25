import 'dart:math' as math;

import 'models.dart';

/// منطق الحسابات منقول حرفياً من calculations.ts في الموقع الحالي.

const _arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String toArabicDigits(Object input) => input
    .toString()
    .replaceAllMapped(RegExp(r'[0-9]'), (m) => _arabicDigits[int.parse(m[0]!)]);

String toEnglishDigits(String input) {
  var out = input;
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(_arabicDigits[i], '$i');
  }
  const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(persian[i], '$i');
  }
  return out;
}

String formatNumber(num value, {String mode = 'ar', int decimals = 0}) {
  final fixed = value.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  var intPart = parts[0];
  final neg = intPart.startsWith('-');
  if (neg) intPart = intPart.substring(1);
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  var out = '${neg ? '-' : ''}$buf';
  if (parts.length > 1) out = '$out.${parts[1]}';
  return mode == 'ar' ? toArabicDigits(out) : out;
}

String formatCurrency(num value, {String mode = 'ar'}) {
  final decimals = (value % 1).abs() > 0.001 ? 2 : 0;
  return '${formatNumber(value, mode: mode, decimals: decimals)} ج.م';
}

String todayIso() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

bool inRange(String date, String from, String to) =>
    date.compareTo(from) >= 0 && date.compareTo(to) <= 0;

// ── الخصومات ──────────────────────────────────────────────────────
({double daysDeducted, double amount}) calculateDeductionAmount(
  String mode,
  double workerDayRate, [
  double customMoneyAmount = 0,
]) {
  switch (mode) {
    case 'day':
      return (daysDeducted: 1, amount: workerDayRate.roundToDouble());
    case 'half_day':
      return (daysDeducted: 0.5, amount: (workerDayRate * 0.5).roundToDouble());
    case 'quarter_day':
      return (
        daysDeducted: 0.25,
        amount: (workerDayRate * 0.25).roundToDouble()
      );
    default:
      return (
        daysDeducted: 0,
        amount: math.max(0, customMoneyAmount.round()).toDouble()
      );
  }
}

// ── تسوية العامل ──────────────────────────────────────────────────
class SettlementCalc {
  int days = 0;
  int nights = 0;
  double dayWages = 0;
  double nightWages = 0;
  double extraWages = 0;
  double grossWages = 0;
  double advancesDeducted = 0;
  double deductionsDeducted = 0;
  double deductionDays = 0;
  double netPaid = 0;
  List<int> unsettledAdvanceIds = [];
  List<int> unsettledDeductionIds = [];
}

SettlementCalc calculateSettlement({
  required Rec worker,
  required String from,
  required String to,
  required List<Rec> attendances,
  required List<Rec> advances,
  List<Rec> extraCashes = const [],
  List<Rec> extras = const [],
  List<Rec> deductions = const [],
}) {
  final c = SettlementCalc();
  final wid = intOf(worker, 'id');
  for (final a in attendances) {
    if (intOf(a, 'workerId') != wid) continue;
    if (!inRange(strOf(a, 'date'), from, to)) continue;
    if (numOf(a, 'dayWorked') != 0) {
      c.days++;
      c.dayWages += a['workerDayRateSnapshot'] != null
          ? numOf(a, 'workerDayRateSnapshot')
          : numOf(worker, 'workerDayRate');
    }
    if (numOf(a, 'nightWorked') != 0) {
      c.nights++;
      c.nightWages += a['workerNightRateSnapshot'] != null
          ? numOf(a, 'workerNightRateSnapshot')
          : numOf(worker, 'workerNightRate');
    }
  }
  final extraById = {for (final e in extras) intOf(e, 'id'): e};
  for (final n in extraCashes) {
    if (intOf(n, 'workerId') != wid) continue;
    final parent = extraById[intOf(n, 'extraId')];
    if (parent == null) continue;
    if (!inRange(strOf(parent, 'date'), from, to)) continue;
    final value = numOf(n, 'amount') > 0
        ? numOf(n, 'amount')
        : numOf(n, 'days') * numOf(worker, 'workerDayRate');
    c.extraWages += math.max(0, value - numOf(n, 'paidCash'));
  }
  c.grossWages = c.dayWages + c.nightWages + c.extraWages;
  for (final adv in advances) {
    if (intOf(adv, 'workerId') != wid) continue;
    if (adv['settlementId'] != null) continue;
    if (strOf(adv, 'date').compareTo(to) > 0) continue;
    c.advancesDeducted += numOf(adv, 'amount');
    if (adv['id'] != null) c.unsettledAdvanceIds.add(intOf(adv, 'id'));
  }
  for (final d in deductions) {
    if (intOf(d, 'workerId') != wid) continue;
    if (d['settlementId'] != null) continue;
    if (strOf(d, 'date').compareTo(to) > 0) continue;
    c.deductionsDeducted += numOf(d, 'amount');
    c.deductionDays += numOf(d, 'daysDeducted');
    if (d['id'] != null) c.unsettledDeductionIds.add(intOf(d, 'id'));
  }
  c.netPaid = c.grossWages - c.advancesDeducted - c.deductionsDeducted;
  return c;
}

// ── الإضافات / الناش ──────────────────────────────────────────────
double calculateExtraSingleValue(Rec extra, double companyDayRate) {
  if (strOf(extra, 'valueMode') == 'note') return 0;
  if (strOf(extra, 'valueMode') == 'money' || numOf(extra, 'amount') > 0) {
    return numOf(extra, 'amount');
  }
  if (strOf(extra, 'valueMode') == 'days' || numOf(extra, 'days') > 0) {
    return numOf(extra, 'days') * companyDayRate;
  }
  return 0;
}

// ── المستخلصات ────────────────────────────────────────────────────
double _round2(double x) => (x * 100).round() / 100;

class ExtractLineMetrics {
  double taxAmount = 0;
  double netDue = 0;
  double remaining = 0;
  double difference = 0;
  String status = 'لم يُحصّل';
}

ExtractLineMetrics calculateExtractLineMetrics(Rec line) {
  final m = ExtractLineMetrics();
  final claimed = numOf(line, 'claimed');
  final collected = numOf(line, 'collected');
  m.taxAmount = _round2(claimed * numOf(line, 'taxRate') / 100);
  m.netDue = _round2(claimed - m.taxAmount);
  m.remaining = _round2(m.netDue - collected);
  m.difference = _round2(claimed - numOf(line, 'calculated'));
  if (collected > 0 && m.remaining <= 0.01) {
    m.status = 'محصّل بالكامل';
  } else if (collected > 0) {
    m.status = 'جزئي';
  } else {
    m.status = 'لم يُحصّل';
  }
  return m;
}

({double calculated, double claimed, double taxAmount, double netDue, double collected, double remaining})
    calculateExtractTotals(List<Rec> lines) {
  var calculated = 0.0, claimed = 0.0, tax = 0.0, net = 0.0, col = 0.0, rem = 0.0;
  for (final l in lines) {
    final m = calculateExtractLineMetrics(l);
    calculated += numOf(l, 'calculated');
    claimed += numOf(l, 'claimed');
    tax += m.taxAmount;
    net += m.netDue;
    col += numOf(l, 'collected');
    rem += m.remaining;
  }
  return (
    calculated: calculated,
    claimed: claimed,
    taxAmount: tax,
    netDue: net,
    collected: col,
    remaining: rem
  );
}

// ── تنبيهات الشيكات ودورة القبض ───────────────────────────────────
List<({Rec check, int daysRemaining})> getDueChecksAlerts(
  List<Rec> checks,
  String today, [
  int daysThreshold = 3,
]) {
  final t = DateTime.parse('${today}T00:00:00Z');
  final out = <({Rec check, int daysRemaining})>[];
  for (final c in checks) {
    if (strOf(c, 'status') != 'معلق') continue;
    final due = DateTime.tryParse('${strOf(c, 'dueDate')}T00:00:00Z');
    if (due == null) continue;
    final days = (due.difference(t).inMilliseconds / 86400000).round();
    if (days <= daysThreshold) out.add((check: c, daysRemaining: days));
  }
  out.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
  return out;
}

({String from, String to, String nextPayday, int daysUntilPayday, bool isPaydayNear})
    getPaydayCycleInfo(String today, [int paydayDay = 15]) {
  var year = 2026, month = 10, day = 15;
  final parsed = DateTime.tryParse(today);
  if (parsed != null) {
    year = parsed.year;
    month = parsed.month;
    day = parsed.day;
  }
  String iso(int y, int m, int d) =>
      '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  final prevMonth = month == 1 ? 12 : month - 1;
  final prevYear = month == 1 ? year - 1 : year;
  final from = iso(prevYear, prevMonth, 16);
  final to = iso(year, month, paydayDay);
  var ny = year, nm = month;
  if (day > paydayDay + 3) {
    nm = month == 12 ? 1 : month + 1;
    ny = month == 12 ? year + 1 : year;
  }
  final nextPayday = iso(ny, nm, paydayDay);
  final daysUntil = DateTime.parse('${nextPayday}T00:00:00Z')
      .difference(DateTime.parse('${iso(year, month, day)}T00:00:00Z'))
      .inDays;
  final near =
      (day - paydayDay).abs() <= 4 || (daysUntil >= 0 && daysUntil <= 4);
  return (
    from: from,
    to: to,
    nextPayday: nextPayday,
    daysUntilPayday: daysUntil,
    isPaydayNear: near
  );
}

// ── أرصدة الأمناء: فودافون كاش / جيب ──────────────────────────────
class CustodianBalance {
  final String custodian;
  double received = 0;
  double paid = 0;
  double advancesPaid = 0;
  double withdrawalFees = 0;
  double _transfersOut = 0;
  double _pocketWdAmount = 0;
  double _vodafoneOut = 0;
  double _pocketOut = 0;
  CustodianBalance(this.custodian);
  String get name => custodianNames[custodian] ?? custodian;
  double get balance => received - paid - withdrawalFees;
  double get vodafoneBalance =>
      received - _transfersOut - _pocketWdAmount - _vodafoneOut - withdrawalFees;
  double get pocketBalance => _pocketWdAmount - _pocketOut;
}

class CustodianBalancesResult {
  final Map<String, CustodianBalance> byCustodian;
  double unassignedReceived = 0;
  double unassignedPaid = 0;
  CustodianBalancesResult(this.byCustodian);
  List<CustodianBalance> get all =>
      custodianIds.map((id) => byCustodian[id]!).toList();
  double get totalBalance => all.fold(0, (s, b) => s + b.balance);
  double get totalVodafone => all.fold(0, (s, b) => s + b.vodafoneBalance);
  double get totalPocket => all.fold(0, (s, b) => s + b.pocketBalance);
}

CustodianBalancesResult calculateCustodianBalances({
  required List<Rec> incomingPayments,
  required List<Rec> advances,
  required List<Rec> expenses,
  required List<Rec> settlements,
  required List<Rec> extraCashes,
  required List<Rec> checks,
  required List<Rec> extractLines,
  required List<Rec> extracts,
  List<Rec> custodianTransfers = const [],
}) {
  final result = CustodianBalancesResult({
    for (final id in custodianIds) id: CustodianBalance(id),
  });

  String? bucket(String? id) {
    if (id == null || id.isEmpty) return null;
    return custodianIds.contains(id) ? id : 'other';
  }

  final checkById = {for (final c in checks) intOf(c, 'id'): c};
  bool cashedIncomingCheck(int? checkId) {
    if (checkId == null) return false;
    final c = checkById[checkId];
    return c != null &&
        strOf(c, 'direction') == 'وارد' &&
        strOf(c, 'status') == 'اتصرف';
  }

  void addReceived(String? id, double amount) {
    if (amount <= 0) return;
    final b = bucket(id);
    if (b == null) {
      result.unassignedReceived += amount;
    } else {
      result.byCustodian[b]!.received += amount;
    }
  }

  // الوارد
  for (final p in incomingPayments) {
    if (cashedIncomingCheck(
        p['checkId'] == null ? null : intOf(p, 'checkId'))) {
      continue;
    }
    addReceived(p['receivedBy']?.toString(), numOf(p, 'amount'));
  }
  final extractsWithCollectedLines = <int>{
    for (final l in extractLines)
      if (numOf(l, 'collected') > 0) intOf(l, 'extractId'),
  };
  for (final e in extracts) {
    if (extractsWithCollectedLines.contains(intOf(e, 'id'))) continue;
    addReceived(e['receivedBy']?.toString(), numOf(e, 'paidAmount'));
  }
  for (final l in extractLines) {
    if (cashedIncomingCheck(
        l['checkId'] == null ? null : intOf(l, 'checkId'))) {
      continue;
    }
    addReceived(l['collectedBy']?.toString(), numOf(l, 'collected'));
  }
  for (final c in checks) {
    if (strOf(c, 'direction') == 'وارد' && strOf(c, 'status') == 'اتصرف') {
      addReceived(c['custodian']?.toString(), numOf(c, 'amount'));
    }
  }
  for (final t in custodianTransfers) {
    if (strOf(t, 'kind') == 'transfer') {
      addReceived(t['toCustodian']?.toString(), numOf(t, 'amount'));
    }
  }

  // المنصرف
  void addPaid(String? id, double amount, double fee, String paidFrom,
      {bool isAdvance = false}) {
    final amt = math.max(0.0, amount);
    final b = bucket(id);
    if (b == null) {
      result.unassignedPaid += amt + fee;
      return;
    }
    final bal = result.byCustodian[b]!;
    bal.paid += amt;
    if (isAdvance) bal.advancesPaid += amt;
    bal.withdrawalFees += fee;
    if (paidFrom == 'vodafone') {
      bal._vodafoneOut += amt;
    } else {
      bal._pocketOut += amt;
    }
  }

  for (final a in advances) {
    addPaid(a['fundedBy']?.toString(), numOf(a, 'amount'),
        numOf(a, 'withdrawalFee'), strOf(a, 'paidFrom').isEmpty ? 'pocket' : strOf(a, 'paidFrom'),
        isAdvance: true);
  }
  for (final s in settlements) {
    addPaid(s['paidBy']?.toString(), numOf(s, 'netPaid'),
        numOf(s, 'withdrawalFee'), strOf(s, 'paidFrom').isEmpty ? 'pocket' : strOf(s, 'paidFrom'));
  }
  for (final e in expenses) {
    addPaid(e['paidBy']?.toString(), numOf(e, 'amount'),
        numOf(e, 'withdrawalFee'), strOf(e, 'paidFrom').isEmpty ? 'pocket' : strOf(e, 'paidFrom'));
  }
  for (final n in extraCashes) {
    addPaid(n['paidBy']?.toString(), numOf(n, 'paidCash'),
        numOf(n, 'withdrawalFee'), strOf(n, 'paidFrom').isEmpty ? 'pocket' : strOf(n, 'paidFrom'));
  }
  for (final c in checks) {
    if (strOf(c, 'direction') != 'وارد' && strOf(c, 'status') == 'اتصرف') {
      addPaid(c['custodian']?.toString(), numOf(c, 'amount'), 0, 'vodafone');
    }
  }
  for (final t in custodianTransfers) {
    final fee = numOf(t, 'withdrawalFee');
    if (strOf(t, 'kind') == 'transfer') {
      final b = bucket(t['fromCustodian']?.toString());
      if (b == null) {
        result.unassignedPaid += math.max(0.0, numOf(t, 'amount')) + fee;
      } else {
        final bal = result.byCustodian[b]!;
        bal.paid += math.max(0.0, numOf(t, 'amount'));
        bal._transfersOut += math.max(0.0, numOf(t, 'amount'));
        bal.withdrawalFees += fee;
      }
    } else {
      // سحب جيب: حركة داخلية
      final b = bucket(t['fromCustodian']?.toString());
      if (b == null) {
        result.unassignedPaid += math.max(0.0, numOf(t, 'amount')) + fee;
      } else {
        final bal = result.byCustodian[b]!;
        bal._pocketWdAmount += math.max(0.0, numOf(t, 'amount'));
        bal.withdrawalFees += fee;
      }
    }
  }
  // رسوم سحب الشيكات غير المسجلة كمصروف
  final feeExpenseCheckIds = <int>{
    for (final e in expenses)
      if (strOf(e, 'category') == 'رسوم سحب شيك' && e['checkId'] != null)
        intOf(e, 'checkId'),
  };
  for (final c in checks) {
    final fee = numOf(c, 'withdrawalFee');
    if (fee <= 0) continue;
    if (feeExpenseCheckIds.contains(intOf(c, 'id'))) continue;
    final b = bucket(c['custodian']?.toString());
    if (b == null) {
      result.unassignedPaid += fee;
    } else {
      result.byCustodian[b]!.withdrawalFees += fee;
    }
  }
  return result;
}

// ── ملخص الجيب اليومي ─────────────────────────────────────────────
({double remainingInBank, double remainingBeforeExpenses, double totalExternalExpenses, double netRemainingInPocket})
    calculateDailyPocketSummary({
  required double withdrawnAmount,
  required double withdrawalFee,
  required double advancesTotal,
  double settlementsTotal = 0,
  double otherExpensesTotal = 0,
  double checksIncomingTotal = 0,
  double? remainingInBank,
}) {
  double m0(double x) => math.max(0.0, x);
  final bank = remainingInBank ??
      math.max(0.0, m0(checksIncomingTotal) - m0(withdrawnAmount));
  final before = m0(withdrawnAmount) - (m0(advancesTotal) + m0(settlementsTotal));
  final external = m0(withdrawalFee) + m0(otherExpensesTotal);
  return (
    remainingInBank: bank,
    remainingBeforeExpenses: before,
    totalExternalExpenses: external,
    netRemainingInPocket: before - external,
  );
}
