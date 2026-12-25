import 'package:dortmun/features/grid_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('عناوين وتنقّل', () {
    test('حروف الأعمدة وعنوان الخلية', () {
      expect(columnLetter(0), 'A');
      expect(columnLetter(25), 'Z');
      expect(columnLetter(26), 'AA');
      expect(columnLetter(27), 'AB');
      expect(const CellPos(4, 2).address, 'C5');
    });

    test('الأسهم تقف عند الحدود', () {
      const sel = GridSelection.single(CellPos(0, 0));
      expect(sel.move(-1, -1, 10, 5).active, const CellPos(0, 0));
      const end = GridSelection.single(CellPos(9, 4));
      expect(end.move(1, 1, 10, 5).active, const CellPos(9, 4));
      expect(sel.move(3, 2, 10, 5).active, const CellPos(3, 2));
    });

    test('Shift يمدّد النطاق والحركة العادية تطويه', () {
      const sel = GridSelection.single(CellPos(2, 2));
      final ext = sel.move(2, 1, 10, 5, extend: true);
      expect(ext.anchor, const CellPos(2, 2));
      expect(ext.active, const CellPos(4, 3));
      expect(ext.cellCount, 6);
      expect(ext.contains(3, 3), isTrue);
      expect(ext.contains(3, 4), isFalse);
      expect(ext.move(1, 0, 10, 5).isSingle, isTrue);
    });

    test('Tab يلتف لبداية الصف التالي وShift+Tab يعكس', () {
      const sel = GridSelection.single(CellPos(1, 4));
      expect(sel.tab(10, 5).active, const CellPos(2, 0));
      expect(
        const GridSelection.single(CellPos(2, 0))
            .tab(10, 5, backwards: true)
            .active,
        const CellPos(1, 4),
      );
      // آخر خلية في الشبكة: يقف مكانها
      expect(
        const GridSelection.single(CellPos(9, 4)).tab(10, 5).active,
        const CellPos(9, 4),
      );
    });

    test('Home/End/PageUp/Down/Ctrl+Home/End', () {
      const sel = GridSelection.single(CellPos(30, 3));
      expect(sel.home(50, 6).active, const CellPos(30, 0));
      expect(sel.end(50, 6).active, const CellPos(30, 5));
      expect(sel.page(50, 6, down: true).active, const CellPos(50 - 1, 3));
      expect(sel.page(50, 6, down: false).active, const CellPos(10, 3));
      expect(sel.ctrlHome(50, 6).active, const CellPos(0, 0));
      expect(sel.ctrlEnd(50, 6).active, const CellPos(49, 5));
    });

    test('تحديد عمود/صف/الكل', () {
      const sel = GridSelection.single(CellPos(0, 0));
      expect(sel.selectColumn(2, 8).cellCount, 8);
      expect(sel.selectRow(3, 5).cellCount, 5);
      expect(sel.selectAll(8, 5).cellCount, 40);
    });
  });

  group('إحصائيات التحديد', () {
    test('مجموع ومتوسط وعدد رقمي فقط', () {
      final s = selectionStats([100, '٢٥٠', 'نص', null, 50.5, '1,000 ج.م']);
      expect(s.cellCount, 6);
      expect(s.numericCount, 4);
      expect(s.sum, 1400.5);
      expect(s.average, 1400.5 / 4);
    });
    test('بدون أرقام المتوسط صفر', () {
      expect(selectionStats(['أ', '']).average, 0);
    });
  });

  group('أرقام وتواريخ', () {
    test('أرقام عربية وفواصل وعملة وأقواس', () {
      expect(parseNumberText('١٢٣٤'), 1234);
      expect(parseNumberText('1,234.5'), 1234.5);
      expect(parseNumberText('٥٠٠ ج.م'), 500);
      expect(parseNumberText('(٢٥٠)'), -250);
      expect(parseNumberText('٣٫٥'), 3.5);
      expect(parseNumberText('مش رقم'), isNull);
      expect(parseNumberText(''), isNull);
    });
    test('تواريخ صالحة وغير صالحة', () {
      expect(parseDateText('2026-12-26'), '2026-12-26');
      expect(parseDateText('٢٠٢٦/١٢/٢٦'), '2026-12-26');
      expect(parseDateText('26-12-2026'), '2026-12-26');
      expect(parseDateText('2026-02-30'), isNull);
      expect(parseDateText('2026-13-01'), isNull);
      expect(parseDateText('امبارح'), isNull);
    });
  });

  group('TSV', () {
    test('رحلة ذهاب وعودة مع تاب وسطر جديد واقتباس', () {
      final rows = [
        ['محمود', '500', 'ملاحظة\tفيها تاب'],
        ['سطر\nجديد', 'قال "أهلاً"', ''],
      ];
      expect(parseTsv(serializeTsv(rows)), rows);
    });
    test('لصق Excel بـ CRLF وسطر أخير فارغ', () {
      expect(parseTsv('أ\tب\r\nج\tد\r\n'), [
        ['أ', 'ب'],
        ['ج', 'د'],
      ]);
    });
    test('خلية واحدة ونص فارغ', () {
      expect(parseTsv('٥٠٠'), [
        ['٥٠٠'],
      ]);
      expect(parseTsv(''), isEmpty);
    });
  });

  group('مطابقة القوائم وتحليل الخلايا', () {
    const workers = [
      ChoiceOption('بدون', null),
      ChoiceOption('محمود حماده', 2),
      ChoiceOption('محمود أيمن', 1),
      ChoiceOption('ايمن حسان', 3),
    ];
    test('تطابق تام وبادئة فريدة وغامض', () {
      expect(matchChoice('محمود أيمن', workers)?.value, 1);
      expect(matchChoice('ايمن', workers)?.value, 3);
      expect(matchChoice('محمود', workers), isNull); // غامض بين اثنين
      expect(matchChoice('شخص غريب', workers), isNull);
      expect(matchChoice('', workers)?.value, isNull);
    });
    test('تطابق القيمة الخام والتطبيع', () {
      const paid = [
        ChoiceOption('من الجيب', 'pocket'),
        ChoiceOption('فودافون كاش', 'vodafone'),
      ];
      expect(matchChoice('pocket', paid)?.value, 'pocket');
      expect(matchChoice('فودافون', paid)?.value, 'vodafone');
      expect(matchChoice('من الجيب', paid)?.value, 'pocket');
    });
    test('تحليل حسب النوع', () {
      expect(parseCellInput('١٥٠٠', GridValueKind.money).value, 1500);
      expect(parseCellInput('', GridValueKind.money).value, 0);
      expect(parseCellInput('كلام', GridValueKind.number).ok, isFalse);
      expect(
        parseCellInput('2026-12-26', GridValueKind.date).value,
        '2026-12-26',
      );
      expect(parseCellInput('26/13/2026', GridValueKind.date).ok, isFalse);
      expect(parseCellInput('نشط', GridValueKind.boolean).value, true);
      expect(parseCellInput('غير نشط', GridValueKind.boolean).value, false);
      expect(parseCellInput('x', GridValueKind.computed).ok, isFalse);
    });
    test('قيم التفريغ', () {
      expect(clearedValue(GridValueKind.money), 0);
      expect(clearedValue(GridValueKind.text), '');
      expect(clearedValue(GridValueKind.choice), isNull);
      expect(clearedValue(GridValueKind.boolean), false);
    });
  });

  group('تعبئة لأسفل', () {
    final grid = [
      ['أ', 10],
      ['ب', 20],
      ['ج', 30],
    ];
    Object? at(int r, int c) => grid[r][c];
    test('نطاق متعدد الصفوف ينسخ الصف الأعلى', () {
      const sel = GridSelection(CellPos(0, 1), CellPos(2, 1));
      final fills = fillDownValues(sel, at);
      expect(fills.map((f) => f.value), [10, 10]);
      expect(fills.map((f) => f.pos.row), [1, 2]);
    });
    test('خلية واحدة تنسخ من فوقها، والصف الأول لا شيء', () {
      expect(
        fillDownValues(
          const GridSelection.single(CellPos(1, 0)),
          at,
        ).single.value,
        'أ',
      );
      expect(
        fillDownValues(const GridSelection.single(CellPos(0, 0)), at),
        isEmpty,
      );
    });
  });

  group('تراجع', () {
    test('دفعات تتراجع بترتيب عكسي وبلا أثر تُهمل', () {
      final stack = UndoStack();
      stack.push(
        const UndoEntry('تعديل', [
          CellChange(
            collection: 'advances',
            recordId: 1,
            key: 'amount',
            oldValue: 100,
            newValue: 100,
          ),
        ]),
      );
      expect(stack.canUndo, isFalse);
      stack.push(
        const UndoEntry('أول', [
          CellChange(
            collection: 'advances',
            recordId: 1,
            key: 'amount',
            oldValue: 100,
            newValue: 150,
          ),
        ]),
      );
      stack.push(
        const UndoEntry('لصق', [
          CellChange(
            collection: 'advances',
            recordId: 2,
            key: 'amount',
            oldValue: 0,
            newValue: 200,
          ),
          CellChange(
            collection: 'advances',
            recordId: 3,
            key: 'amount',
            oldValue: 0,
            newValue: 300,
          ),
        ]),
      );
      expect(stack.nextLabel, 'لصق');
      expect(stack.undo()!.changes.length, 2);
      expect(stack.undo()!.label, 'أول');
      expect(stack.undo(), isNull);
    });
    test('السعة تطرد الأقدم', () {
      final stack = UndoStack(capacity: 2);
      for (var i = 0; i < 3; i++) {
        stack.push(
          UndoEntry('e$i', [
            CellChange(
              collection: 'x',
              recordId: i,
              key: 'k',
              oldValue: 0,
              newValue: 1,
            ),
          ]),
        );
      }
      expect(stack.length, 2);
      expect(stack.undo()!.label, 'e2');
      expect(stack.undo()!.label, 'e1');
    });
  });

  group('بحث واستبدال', () {
    final grid = [
      ['محمود أيمن', '500'],
      ['ايمن حسان', 'محمود حماده'],
    ];
    test('مطابقات بعد التطبيع', () {
      expect(findMatches(grid, 'محمود'), [
        const CellPos(0, 0),
        const CellPos(1, 1),
      ]);
      expect(findMatches(grid, '٥٠٠'), [const CellPos(0, 1)]);
      expect(findMatches(grid, ''), isEmpty);
    });
    test('التالي يدور من الأول', () {
      final m = findMatches(grid, 'محمود');
      expect(nextMatch(m, const CellPos(0, 0)), const CellPos(1, 1));
      expect(nextMatch(m, const CellPos(1, 1)), const CellPos(0, 0));
      expect(
        nextMatch(m, const CellPos(1, 1), backwards: true),
        const CellPos(0, 0),
      );
    });
    test('استبدال نصي', () {
      expect(
        replaceInText('سلفة محمود ومحمود', 'محمود', 'أيمن'),
        'سلفة أيمن وأيمن',
      );
      expect(replaceInText('Hello', 'hello', 'أهلاً'), 'أهلاً');
      expect(replaceInText('نص', 'غايب', 'x'), isNull);
    });
  });

  group('فرز وقيم مميزة وعرض تلقائي', () {
    test('مقارنة رقمية ونصية', () {
      expect(compareCellValues(2, 10), lessThan(0));
      expect(compareCellValues('١٠٠', '20'), greaterThan(0));
      expect(compareCellValues(null, 'أ'), lessThan(0));
    });
    test('قيم مميزة بعدّها', () {
      final d = distinctValues(['وارد', 'صادر', 'وارد']);
      expect(d.first, (value: 'صادر', count: 1));
      expect(d.last, (value: 'وارد', count: 2));
    });
    test('عرض تلقائي ضمن حدود', () {
      expect(autoFitWidth(['أ']), 64);
      expect(autoFitWidth(['أ' * 100]), 380);
    });
  });

  group('تسجيل يوم سريع — خطة الحفظ', () {
    BulkDayInput input({
      bool day = false,
      bool night = false,
      double advance = 0,
      double deduction = 0,
    }) => BulkDayInput(
      workerId: 7,
      workerName: 'عامل تجريبي',
      workerDayRate: 400,
      workerNightRate: 200,
      day: day,
      night: night,
      advance: advance,
      deduction: deduction,
    );

    List<BulkOp> plan(
      BulkDayInput i, {
      Map<String, dynamic>? att,
      Map<String, dynamic>? adv,
      Map<String, dynamic>? ded,
    }) => planBulkDayRow(
      i,
      date: '2026-12-26',
      projectId: 3,
      companyDayRate: 550,
      companyNightRate: 275,
      fundedBy: 'mahmoud_ayman',
      paidFrom: 'vodafone',
      existingAttendance: att,
      existingAdvance: adv,
      existingDeduction: ded,
    );

    test('صف فارغ لا ينتج أي عملية (لا سجلات فارغة)', () {
      expect(plan(input()), isEmpty);
    });

    test('حضور وسهرة وسلفة وخصم بأشكال السجلات الحالية', () {
      final ops = plan(
        input(day: true, night: true, advance: 150, deduction: 50),
      );
      expect(ops.map((o) => o.collection), [
        'attendances',
        'advances',
        'deductions',
      ]);
      expect(ops.every((o) => !o.isUpdate), isTrue);
      final att = ops[0].record;
      expect(att['dayWorked'], 1);
      expect(att['nightWorked'], 1);
      expect(att['workerDayRateSnapshot'], 400);
      expect(att['companyDayRateSnapshot'], 550);
      expect(att['projectId'], 3);
      final adv = ops[1].record;
      expect(adv['amount'], 150);
      expect(adv['fundedBy'], 'mahmoud_ayman');
      expect(adv['paidFrom'], 'vodafone');
      expect(adv['settlementId'], isNull);
      final ded = ops[2].record;
      expect(ded['mode'], 'money');
      expect(ded['amount'], 50);
      expect(ded['daysDeducted'], 0);
    });

    test('موجود يُحدَّث ولا يُكرَّر، وسعره الـ snapshot يفضل كما هو', () {
      final ops = plan(
        input(day: true, advance: 200),
        att: {
          'id': 11,
          'workerDayRateSnapshot': 350,
          'workerNightRateSnapshot': 175,
          'note': 'ملاحظة',
        },
        adv: {'id': 12, 'amount': 150},
      );
      expect(ops.length, 2);
      expect(ops[0].isUpdate, isTrue);
      expect(ops[0].record['id'], 11);
      expect(ops[0].record['workerDayRateSnapshot'], 350);
      expect(ops[0].record['note'], 'ملاحظة');
      expect(ops[1].isUpdate, isTrue);
      expect(ops[1].record['amount'], 200);
    });

    test('سلفة بنفس المبلغ لا عملية، وتصفيرها لا يمسحها', () {
      expect(
        plan(
          input(day: true, advance: 150),
          adv: {'id': 1, 'amount': 150},
        ).where((o) => o.collection == 'advances'),
        isEmpty,
      );
      expect(
        plan(
          input(day: true),
          adv: {'id': 1, 'amount': 150},
        ).where((o) => o.collection == 'advances'),
        isEmpty,
      );
    });
  });
}
