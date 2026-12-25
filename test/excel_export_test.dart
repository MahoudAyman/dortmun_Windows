import 'package:dortmun/core/excel_export.dart';
import 'package:dortmun/core/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('excel export', () {
    test('full workbook builds with all sheets and sample data', () {
      final store = AppStore();
      store.data['workers']!.add({
        'id': 1, 'name': 'عامل تجريبي', 'role': 'عامل', 'phone': '0100',
        'workerDayRate': 400, 'workerNightRate': 200, 'active': true,
      });
      store.data['projects']!.add({
        'id': 1, 'name': 'مشروع تجريبي', 'companyDayRate': 600,
        'companyNightRate': 300, 'active': true,
      });
      store.data['attendances']!.add({
        'id': 1, 'workerId': 1, 'projectId': 1, 'date': '2026-12-25',
        'dayWorked': 1, 'nightWorked': 1,
        'workerDayRateSnapshot': 400, 'workerNightRateSnapshot': 200,
        'companyDayRateSnapshot': 600, 'companyNightRateSnapshot': 300,
      });
      store.data['advances']!.add({
        'id': 1, 'workerId': 1, 'date': '2026-12-25', 'amount': 150,
        'fundedBy': 'mahmoud_ayman', 'paidFrom': 'pocket',
      });
      final bytes = buildFullWorkbook(store);
            expect(bytes.length, greaterThan(2000));
      // xlsx = zip
      expect(bytes[0], 0x50); // P
      expect(bytes[1], 0x4B); // K
    });

    test('day report and single sheet build', () {
      final store = AppStore();
      store.data['workers']!.add({'id': 1, 'name': 'عامل', 'role': 'عامل', 'active': true});
      store.data['attendances']!.add({
        'id': 1, 'workerId': 1, 'projectId': 1, 'date': '2026-12-25',
        'dayWorked': 1, 'nightWorked': 0,
        'workerDayRateSnapshot': 400, 'workerNightRateSnapshot': 200,
      });
      expect(buildDayReport(store, '2026-12-25').length, greaterThan(1000));
      expect(buildSheetWorkbook(store, 'workers', store.list('workers')).length,
          greaterThan(1000));
    });

    test('sheet definitions cover all collections', () {
      final cols = sheetDefs().map((d) => d.collection).toSet();
      for (final c in [
        'workers', 'projects', 'attendances', 'advances', 'deductions',
        'expenses', 'checks', 'incomingPayments', 'custodianTransfers',
        'settlements', 'extracts', 'extractLines', 'extras', 'extraCashes',
        'dailyHeadcounts',
      ]) {
        expect(cols, contains(c), reason: 'missing sheet for $c');
      }
    });
  });
}
