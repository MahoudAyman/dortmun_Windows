import 'package:dortmun/core/calculations.dart';
import 'package:dortmun/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatCurrency', () {
    test('en and ar digits', () {
      expect(formatCurrency(1500, mode: 'en'), '1,500 ج.م');
      expect(formatCurrency(1500, mode: 'ar'), '١,٥٠٠ ج.م');
    });
  });

  group('calculateDeductionAmount', () {
    test('half day of 400 = 200', () {
      final r = calculateDeductionAmount('half_day', 400);
      expect(r.daysDeducted, 0.5);
      expect(r.amount, 200);
    });
    test('quarter and money', () {
      expect(calculateDeductionAmount('quarter_day', 400).amount, 100);
      expect(calculateDeductionAmount('money', 400, 250).amount, 250);
    });
  });

  group('calculateSettlement', () {
    test('snapshots win over current rate', () {
      final worker = {
        'id': 1,
        'name': 'عامل',
        'workerDayRate': 400,
        'workerNightRate': 200,
      };
      final calc = calculateSettlement(
        worker: worker,
        from: '2026-10-01',
        to: '2026-10-15',
        attendances: [
          {'id': 1, 'workerId': 1, 'date': '2026-10-02', 'dayWorked': 1, 'nightWorked': 0, 'workerDayRateSnapshot': 350, 'workerNightRateSnapshot': 150},
          {'id': 2, 'workerId': 1, 'date': '2026-10-03', 'dayWorked': 1, 'nightWorked': 1, 'workerDayRateSnapshot': 350, 'workerNightRateSnapshot': 150},
        ],
        advances: [
          {'id': 5, 'workerId': 1, 'date': '2026-10-04', 'amount': 300, 'settlementId': null},
        ],
      );
      expect(calc.days, 2);
      expect(calc.nights, 1);
      expect(calc.grossWages, 850);
      expect(calc.advancesDeducted, 300);
      expect(calc.netPaid, 550);
    });

    test('deduction in settlement', () {
      final worker = {'id': 2, 'name': 'نحات', 'workerDayRate': 400, 'workerNightRate': 200};
      final calc = calculateSettlement(
        worker: worker,
        from: '2026-10-01',
        to: '2026-10-15',
        attendances: [
          {'id': 1, 'workerId': 2, 'date': '2026-10-02', 'dayWorked': 1, 'nightWorked': 0, 'workerDayRateSnapshot': 400, 'workerNightRateSnapshot': 200},
        ],
        advances: const [],
        deductions: [
          {'id': 7, 'workerId': 2, 'date': '2026-10-03', 'amount': 200, 'daysDeducted': 0.5, 'settlementId': null},
        ],
      );
      expect(calc.grossWages, 400);
      expect(calc.deductionsDeducted, 200);
      expect(calc.netPaid, 200);
      expect(calc.unsettledDeductionIds, [7]);
    });
  });

  group('extract line metrics', () {
    test('tax and remaining', () {
      final m = calculateExtractLineMetrics({
        'calculated': 1000,
        'claimed': 1200,
        'taxRate': 5,
        'collected': 500,
      });
      expect(m.difference, 200);
      expect(m.taxAmount, 60);
      expect(m.netDue, 1140);
      expect(m.remaining, 640);
      expect(m.status, 'جزئي');
    });
  });

  group('due checks alerts', () {
    test('within 3 days only', () {
      final alerts = getDueChecksAlerts([
        {'id': 1, 'number': 'CHK-101', 'status': 'معلق', 'dueDate': '2026-10-19', 'amount': 1000},
        {'id': 2, 'number': 'CHK-102', 'status': 'معلق', 'dueDate': '2026-10-28', 'amount': 1000},
      ], '2026-10-17', 3);
      expect(alerts.length, 1);
      expect(alerts.first.daysRemaining, 2);
    });
  });

  group('payday cycle', () {
    test('from 16 previous month to 15 current', () {
      final c = getPaydayCycleInfo('2026-10-17', 15);
      expect(c.from, '2026-09-16');
      expect(c.to, '2026-10-15');
    });
  });

  group('daily pocket summary — contractor scenario', () {
    test('100000 check, withdraw 4000, fee 40, advances 3500', () {
      final r = calculateDailyPocketSummary(
        withdrawnAmount: 4000,
        withdrawalFee: 40,
        advancesTotal: 3500,
        checksIncomingTotal: 100000,
      );
      expect(r.remainingInBank, 96000);
      expect(r.remainingBeforeExpenses, 500);
      expect(r.netRemainingInPocket, 460);
    });
  });

  group('custodian balances — Vodafone/pocket split', () {
    test('71000 check, pocket withdrawal 4000, advances 1500 from pocket', () {
      final result = calculateCustodianBalances(
        incomingPayments: const [],
        advances: [
          {'id': 1, 'workerId': 1, 'date': '2026-11-04', 'amount': 1500, 'settlementId': null, 'fundedBy': 'mahmoud_ayman', 'paidFrom': 'pocket', 'withdrawalFee': 0},
        ],
        expenses: const [],
        settlements: const [],
        extraCashes: const [],
        checks: [
          {'id': 1, 'direction': 'وارد', 'number': '1', 'bank': 'بنك', 'amount': 71000, 'dueDate': '2026-11-04', 'status': 'اتصرف', 'custodian': 'mahmoud_ayman', 'withdrawalFee': 0},
        ],
        extractLines: const [],
        extracts: const [],
        custodianTransfers: [
          {'id': 1, 'date': '2026-11-04', 'kind': 'pocket_withdrawal', 'fromCustodian': 'mahmoud_ayman', 'toCustodian': 'mahmoud_ayman', 'amount': 4000, 'withdrawalFee': 0, 'notes': ''},
        ],
      );
      final b = result.byCustodian['mahmoud_ayman']!;
      expect(b.vodafoneBalance, 67000);
      expect(b.pocketBalance, 2500);
      expect(b.balance, 69500);
      expect(b.balance, b.vodafoneBalance + b.pocketBalance);
    });

    test('100000 received minus 4000 advances = 96000', () {
      final result = calculateCustodianBalances(
        incomingPayments: [
          {'id': 1, 'date': '2026-11-01', 'sourceType': 'شركة', 'sourceName': 'شركة', 'method': 'محفظة إلكترونية', 'amount': 100000, 'receivedBy': 'mahmoud_ayman'},
        ],
        advances: [
          {'id': 1, 'workerId': 1, 'date': '2026-11-02', 'amount': 4000, 'settlementId': null, 'fundedBy': 'mahmoud_ayman', 'paidFrom': 'vodafone', 'withdrawalFee': 0},
        ],
        expenses: const [],
        settlements: const [],
        extraCashes: const [],
        checks: const [],
        extractLines: const [],
        extracts: const [],
      );
      expect(result.byCustodian['mahmoud_ayman']!.balance, 96000);
    });

    test('transfer between custodians and withdrawal fee from Vodafone', () {
      final result = calculateCustodianBalances(
        incomingPayments: const [],
        advances: const [],
        expenses: const [],
        settlements: const [],
        extraCashes: const [],
        checks: [
          {'id': 1, 'direction': 'وارد', 'number': '1', 'bank': 'بنك', 'amount': 71000, 'dueDate': '2026-11-04', 'status': 'اتصرف', 'custodian': 'mahmoud_hamada', 'withdrawalFee': 0},
        ],
        extractLines: const [],
        extracts: const [],
        custodianTransfers: [
          {'id': 1, 'date': '2026-11-04', 'kind': 'transfer', 'fromCustodian': 'mahmoud_hamada', 'toCustodian': 'mahmoud_ayman', 'amount': 71000, 'withdrawalFee': 0, 'notes': ''},
          {'id': 2, 'date': '2026-11-04', 'kind': 'pocket_withdrawal', 'fromCustodian': 'mahmoud_ayman', 'toCustodian': 'mahmoud_ayman', 'amount': 4000, 'withdrawalFee': 0, 'notes': ''},
        ],
      );
      expect(result.byCustodian['mahmoud_hamada']!.balance, 0);
      final ayman = result.byCustodian['mahmoud_ayman']!;
      expect(ayman.vodafoneBalance, 67000);
      expect(ayman.pocketBalance, 4000);
      expect(ayman.balance, 71000);
    });
  });

  group('custodian label', () {
    test('other with custom name', () {
      expect(custodianLabel('other', 'أحمد'), 'أحمد');
      expect(custodianLabel('mahmoud_ayman'), 'محمود أيمن');
      expect(custodianLabel(null), '—');
    });
  });
}
