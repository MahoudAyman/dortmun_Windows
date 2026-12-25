/// منطق شبكة الإكسيل النقي — بدون أي اعتماد على Flutter أو الـ store،
/// عشان يبقى قابل للاختبار لوحده: تحديد وتنقّل، إحصائيات، TSV،
/// تحليل قيم الخلايا (أرقام عربية/غربية، تواريخ، قوائم)، تعبئة لأسفل،
/// تراجع (undo) للتعديلات فقط، بحث/استبدال، وخطة «تسجيل يوم سريع».
library;

// ── عناوين الخلايا ──────────────────────────────────────────────────

/// حرف العمود على طراز Excel: 0→A ، 25→Z ، 26→AA.
String columnLetter(int col) {
  var c = col;
  var out = '';
  do {
    out = String.fromCharCode(65 + (c % 26)) + out;
    c = c ~/ 26 - 1;
  } while (c >= 0);
  return out;
}

class CellPos {
  final int row;
  final int col;
  const CellPos(this.row, this.col);

  String get address => '${columnLetter(col)}${row + 1}';

  CellPos clampTo(int rowCount, int colCount) => CellPos(
    row.clamp(0, rowCount <= 0 ? 0 : rowCount - 1),
    col.clamp(0, colCount <= 0 ? 0 : colCount - 1),
  );

  @override
  bool operator ==(Object other) =>
      other is CellPos && other.row == row && other.col == col;
  @override
  int get hashCode => Object.hash(row, col);
  @override
  String toString() => address;
}

/// تحديد شبكة: خلية نشطة + مرساة (anchor) لنطاق التحديد.
/// الصفوف/الأعمدة هنا منطقية (0-based)؛ الاتجاه البصري RTL مسؤولية الواجهة:
/// العمود الأعلى رقماً يظهر شمالاً، فـ«التالي» (Tab/سهم شمال) يزيد العمود.
class GridSelection {
  final CellPos anchor;
  final CellPos active;
  const GridSelection(this.anchor, this.active);
  const GridSelection.single(CellPos pos) : anchor = pos, active = pos;

  int get minRow => anchor.row < active.row ? anchor.row : active.row;
  int get maxRow => anchor.row > active.row ? anchor.row : active.row;
  int get minCol => anchor.col < active.col ? anchor.col : active.col;
  int get maxCol => anchor.col > active.col ? anchor.col : active.col;
  bool get isSingle => anchor == active;
  int get cellCount => (maxRow - minRow + 1) * (maxCol - minCol + 1);

  bool contains(int row, int col) =>
      row >= minRow && row <= maxRow && col >= minCol && col <= maxCol;

  Iterable<CellPos> get cells sync* {
    for (var r = minRow; r <= maxRow; r++) {
      for (var c = minCol; c <= maxCol; c++) {
        yield CellPos(r, c);
      }
    }
  }

  /// نقل الخلية النشطة بمقدار، مع التمديد (Shift) أو الطيّ لنقطة واحدة.
  GridSelection move(
    int dRow,
    int dCol,
    int rowCount,
    int colCount, {
    bool extend = false,
  }) {
    final next = CellPos(
      active.row + dRow,
      active.col + dCol,
    ).clampTo(rowCount, colCount);
    return extend ? GridSelection(anchor, next) : GridSelection.single(next);
  }

  GridSelection moveTo(
    CellPos pos,
    int rowCount,
    int colCount, {
    bool extend = false,
  }) {
    final next = pos.clampTo(rowCount, colCount);
    return extend ? GridSelection(anchor, next) : GridSelection.single(next);
  }

  /// Tab: العمود التالي (شمالاً في RTL)، والالتفاف لبداية الصف اللي بعده.
  /// Shift+Tab عكسه. عند آخر خلية يقف مكانها (لا يخرج عن الشبكة).
  GridSelection tab(int rowCount, int colCount, {bool backwards = false}) {
    var r = active.row;
    var c = active.col + (backwards ? -1 : 1);
    if (c >= colCount) {
      if (r >= rowCount - 1) return GridSelection.single(active);
      c = 0;
      r++;
    } else if (c < 0) {
      if (r <= 0) return GridSelection.single(active);
      c = colCount - 1;
      r--;
    }
    return GridSelection.single(CellPos(r, c).clampTo(rowCount, colCount));
  }

  GridSelection home(int rowCount, int colCount, {bool extend = false}) =>
      moveTo(CellPos(active.row, 0), rowCount, colCount, extend: extend);

  GridSelection end(int rowCount, int colCount, {bool extend = false}) =>
      moveTo(
        CellPos(active.row, colCount - 1),
        rowCount,
        colCount,
        extend: extend,
      );

  GridSelection page(
    int rowCount,
    int colCount, {
    required bool down,
    int pageSize = 20,
    bool extend = false,
  }) =>
      move(down ? pageSize : -pageSize, 0, rowCount, colCount, extend: extend);

  GridSelection ctrlHome(int rowCount, int colCount, {bool extend = false}) =>
      moveTo(const CellPos(0, 0), rowCount, colCount, extend: extend);

  GridSelection ctrlEnd(int rowCount, int colCount, {bool extend = false}) =>
      moveTo(
        CellPos(rowCount - 1, colCount - 1),
        rowCount,
        colCount,
        extend: extend,
      );

  /// تحديد عمود كامل / صف كامل / الشبكة كلها (نقر الهيدر/رقم الصف/الركن).
  GridSelection selectColumn(int col, int rowCount) =>
      GridSelection(CellPos(0, col), CellPos(rowCount - 1, col));
  GridSelection selectRow(int row, int colCount) =>
      GridSelection(CellPos(row, 0), CellPos(row, colCount - 1));
  GridSelection selectAll(int rowCount, int colCount) =>
      GridSelection(const CellPos(0, 0), CellPos(rowCount - 1, colCount - 1));
}

// ── أرقام عربية/غربية ونصوص ─────────────────────────────────────────

const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';
const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';

String normalizeDigits(String input) {
  final buf = StringBuffer();
  for (final ch in input.split('')) {
    final a = _arabicDigits.indexOf(ch);
    final p = _persianDigits.indexOf(ch);
    if (a >= 0) {
      buf.write(a);
    } else if (p >= 0) {
      buf.write(p);
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

/// تطبيع للمطابقة: أرقام غربية، مسافات مضغوطة، توحيد ي/ى وة/ه وألفات،
/// وإزالة التشكيل والتطويل — عشان «محمود» تلاقي «مَحمود» وهكذا.
String normalizeForMatch(String input) {
  var s = normalizeDigits(input).trim().toLowerCase();
  s = s.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  s = s
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'[إأآ]'), 'ا')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  return s.replaceAll(RegExp(r'\s+'), ' ');
}

/// تحليل رقم من نص حر: أرقام عربية، فواصل آلاف، «ج.م»، ٪، أقواس سالبة،
/// فاصلة عشرية عربية (٫) أو شرطة. يرجع null لو مش رقم.
double? parseNumberText(String input) {
  var s = normalizeDigits(input).trim();
  if (s.isEmpty) return null;
  var negative = false;
  if (s.startsWith('(') && s.endsWith(')')) {
    negative = true;
    s = s.substring(1, s.length - 1).trim();
  }
  s = s
      .replaceAll('ج.م', '')
      .replaceAll('جنيه', '')
      .replaceAll('%', '')
      .replaceAll('٪', '')
      .replaceAll(',', '')
      .replaceAll('٬', '')
      .replaceAll('٫', '.')
      .replaceAll(' ', '')
      .replaceAll('\u00A0', '')
      .trim();
  if (s.startsWith('+')) s = s.substring(1);
  final v = double.tryParse(s);
  if (v == null) return null;
  return negative ? -v : v;
}

/// تاريخ صالح بصيغة YYYY-MM-DD (يقبل / أو . كفاصل، وأرقام عربية،
/// وترتيب DD-MM-YYYY لو اليوم > 12 أو السنة في الآخر). null لو غير صالح.
String? parseDateText(String input) {
  final s = normalizeDigits(input).trim();
  if (s.isEmpty) return null;
  final parts = s.split(RegExp(r'[-/.]'));
  if (parts.length != 3) return null;
  final nums = parts.map((p) => int.tryParse(p.trim())).toList();
  if (nums.any((n) => n == null)) return null;
  int y, m, d;
  if (parts[0].trim().length == 4) {
    y = nums[0]!;
    m = nums[1]!;
    d = nums[2]!;
  } else if (parts[2].trim().length == 4) {
    d = nums[0]!;
    m = nums[1]!;
    y = nums[2]!;
  } else {
    return null;
  }
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final dt = DateTime(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
}

bool? parseBoolText(String input) {
  final s = normalizeForMatch(input);
  if (const {'نشط', 'نعم', 'true', '1', 'صح', '✓', 'yes'}.contains(s)) {
    return true;
  }
  if (const {'غير نشط', 'لا', 'false', '0', 'خطا', '✗', 'no', ''}.contains(s)) {
    return s.isEmpty ? null : false;
  }
  return null;
}

// ── إحصائيات التحديد ────────────────────────────────────────────────

class SelectionStats {
  final int cellCount;
  final int numericCount;
  final double sum;
  const SelectionStats(this.cellCount, this.numericCount, this.sum);
  double get average => numericCount == 0 ? 0 : sum / numericCount;
  bool get hasNumeric => numericCount > 0;
}

SelectionStats selectionStats(Iterable<Object?> values) {
  var cells = 0;
  var numeric = 0;
  var sum = 0.0;
  for (final v in values) {
    cells++;
    final n = v is num
        ? v.toDouble()
        : v is String
        ? parseNumberText(v)
        : null;
    if (n != null) {
      numeric++;
      sum += n;
    }
  }
  return SelectionStats(cells, numeric, sum);
}

// ── TSV (حافظة Excel) ───────────────────────────────────────────────

String serializeTsv(List<List<String>> rows) {
  String esc(String v) {
    if (v.contains('\t') || v.contains('\n') || v.contains('"')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  return rows.map((r) => r.map(esc).join('\t')).join('\n');
}

/// تحليل TSV من الحافظة: يدعم الخلايا المقتبسة (تاب/سطر جديد جواها)،
/// وCRLF، وسطر أخير فارغ من Excel.
List<List<String>> parseTsv(String input) {
  if (input.isEmpty) return const [];
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var i = 0;
  final s = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  void endCell() {
    row.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    rows.add(row);
    row = <String>[];
  }

  while (i < s.length) {
    final ch = s[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          cell.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
        i++;
        continue;
      }
      cell.write(ch);
      i++;
      continue;
    }
    if (ch == '"' && cell.isEmpty) {
      inQuotes = true;
      i++;
    } else if (ch == '\t') {
      endCell();
      i++;
    } else if (ch == '\n') {
      endRow();
      i++;
    } else {
      cell.write(ch);
      i++;
    }
  }
  // آخر خلية/صف لو فيه محتوى، أو لو النص انتهى بتاب (خلية فارغة أخيرة).
  if (cell.isNotEmpty || row.isNotEmpty || s.endsWith('\t')) {
    endRow();
  }
  // Excel يضيف سطراً فارغاً أخيراً أحياناً — شيله لو فيه صفوف قبله.
  if (rows.length > 1 && rows.last.length == 1 && rows.last.first.isEmpty) {
    rows.removeLast();
  }
  return rows;
}

// ── مطابقة قيم القوائم (dropdown) ───────────────────────────────────

class ChoiceOption {
  final String display;
  final Object? value;
  const ChoiceOption(this.display, this.value);
}

/// مطابقة نص ملصوق/مكتوب مع خيارات قائمة: تطابق تام (بعد التطبيع) أولاً،
/// ثم بادئة فريدة، ثم احتواء فريد. الغامض أو غير الموجود → null.
/// النص الفارغ يطابق خياراً قيمته null لو موجود (تفريغ الخلية).
ChoiceOption? matchChoice(String input, List<ChoiceOption> options) {
  final needle = normalizeForMatch(input);
  if (needle.isEmpty) {
    for (final o in options) {
      if (o.value == null) return o;
    }
    return null;
  }
  // تطابق مع القيمة الخام نفسها (مثل pocket / half_day / كود رقمي).
  for (final o in options) {
    if (normalizeForMatch('${o.value}') == needle) return o;
  }
  for (final o in options) {
    if (normalizeForMatch(o.display) == needle) return o;
  }
  final prefix = options
      .where((o) => normalizeForMatch(o.display).startsWith(needle))
      .toList();
  if (prefix.length == 1) return prefix.single;
  final contains = options
      .where((o) => normalizeForMatch(o.display).contains(needle))
      .toList();
  if (contains.length == 1) return contains.single;
  return null;
}

// ── تحليل إدخال خلية حسب نوع العمود ─────────────────────────────────

enum GridValueKind { text, number, money, date, boolean, choice, computed }

class ParsedCell {
  final bool ok;
  final Object? value;
  final String? error;
  const ParsedCell.ok(this.value) : ok = true, error = null;
  const ParsedCell.fail(this.error) : ok = false, value = null;
}

/// قيمة التفريغ (Delete) حسب النوع: نص فارغ، رقم صفر، قائمة null/فارغ.
Object? clearedValue(GridValueKind kind, {bool choiceNullable = true}) =>
    switch (kind) {
      GridValueKind.number || GridValueKind.money => 0,
      GridValueKind.boolean => false,
      GridValueKind.choice => choiceNullable ? null : '',
      _ => '',
    };

ParsedCell parseCellInput(
  String input,
  GridValueKind kind, {
  List<ChoiceOption> options = const [],
}) {
  final s = input.trim();
  switch (kind) {
    case GridValueKind.computed:
      return const ParsedCell.fail('خلية محسوبة — للقراءة فقط');
    case GridValueKind.text:
      return ParsedCell.ok(s);
    case GridValueKind.number:
    case GridValueKind.money:
      if (s.isEmpty) return const ParsedCell.ok(0);
      final v = parseNumberText(s);
      if (v == null) return ParsedCell.fail('«$input» مش رقم صالح');
      // أعداد صحيحة تفضل int عشان شكل البيانات ما يتغيرش.
      return ParsedCell.ok(v == v.roundToDouble() ? v.toInt() : v);
    case GridValueKind.date:
      if (s.isEmpty) return const ParsedCell.ok('');
      final d = parseDateText(s);
      if (d == null) {
        return ParsedCell.fail('تاريخ غير صالح — اكتبه YYYY-MM-DD');
      }
      return ParsedCell.ok(d);
    case GridValueKind.boolean:
      if (s.isEmpty) return const ParsedCell.ok(false);
      final b = parseBoolText(s);
      if (b == null) return ParsedCell.fail('اكتب «نشط» أو «غير نشط»');
      return ParsedCell.ok(b);
    case GridValueKind.choice:
      final m = matchChoice(s, options);
      if (m == null) {
        return ParsedCell.fail(
          s.isEmpty
              ? 'الخلية دي لازم تختار لها قيمة'
              : '«$input» مش من اختيارات العمود',
        );
      }
      return ParsedCell.ok(m.value);
  }
}

// ── تعبئة لأسفل (Ctrl+D) ────────────────────────────────────────────

class GridCellValue {
  final CellPos pos;
  final Object? value;
  const GridCellValue(this.pos, this.value);
}

/// قيم التعبئة لأسفل: مصدرها الصف الأعلى في التحديد، وتملأ الصفوف تحته
/// داخل التحديد. تحديد من صف واحد → المصدر الصف اللي فوقه (سلوك Excel).
List<GridCellValue> fillDownValues(
  GridSelection sel,
  Object? Function(int row, int col) valueAt,
) {
  final out = <GridCellValue>[];
  if (sel.minRow == sel.maxRow) {
    if (sel.minRow == 0) return out;
    for (var c = sel.minCol; c <= sel.maxCol; c++) {
      out.add(
        GridCellValue(CellPos(sel.minRow, c), valueAt(sel.minRow - 1, c)),
      );
    }
    return out;
  }
  for (var r = sel.minRow + 1; r <= sel.maxRow; r++) {
    for (var c = sel.minCol; c <= sel.maxCol; c++) {
      out.add(GridCellValue(CellPos(r, c), valueAt(sel.minRow, c)));
    }
  }
  return out;
}

// ── تراجع عن تعديلات الخلايا (لا حذف سجلات إطلاقاً) ─────────────────

/// تغيير خلية واحدة بقيمتها قبل/بعد — وحدة التراجع.
class CellChange {
  final String collection;
  final int recordId;
  final String key;
  final Object? oldValue;
  final Object? newValue;
  const CellChange({
    required this.collection,
    required this.recordId,
    required this.key,
    required this.oldValue,
    required this.newValue,
  });
}

/// دفعة تغييرات واحدة (لصق/تعبئة/مسح/تعديل مفرد) تتراجع مرة واحدة.
class UndoEntry {
  final String label;
  final List<CellChange> changes;
  const UndoEntry(this.label, this.changes);
}

class UndoStack {
  final int capacity;
  final List<UndoEntry> _entries = [];
  UndoStack({this.capacity = 100});

  bool get canUndo => _entries.isNotEmpty;
  int get length => _entries.length;
  String? get nextLabel => _entries.isEmpty ? null : _entries.last.label;

  void push(UndoEntry entry) {
    // تغييرات بلا أثر فعلي لا تستاهل مكاناً في التراجع.
    final effective = entry.changes
        .where((c) => c.oldValue != c.newValue)
        .toList();
    if (effective.isEmpty) return;
    _entries.add(UndoEntry(entry.label, effective));
    if (_entries.length > capacity) _entries.removeAt(0);
  }

  UndoEntry? undo() => _entries.isEmpty ? null : _entries.removeLast();

  void clear() => _entries.clear();
}

// ── بحث واستبدال داخل الشيت ─────────────────────────────────────────

/// كل الخلايا اللي نصها المعروض يحتوي الاستعلام (بعد التطبيع).
List<CellPos> findMatches(List<List<String>> grid, String query) {
  final needle = normalizeForMatch(query);
  if (needle.isEmpty) return const [];
  final out = <CellPos>[];
  for (var r = 0; r < grid.length; r++) {
    for (var c = 0; c < grid[r].length; c++) {
      if (normalizeForMatch(grid[r][c]).contains(needle)) {
        out.add(CellPos(r, c));
      }
    }
  }
  return out;
}

/// استبدال داخل نص خلية: يرجع النص الجديد أو null لو مفيش مطابقة.
/// المطابقة حساسة لحالة الأحرف أولاً، ثم بدون حساسية.
String? replaceInText(String text, String query, String replacement) {
  if (query.isEmpty) return null;
  if (text.contains(query)) return text.replaceAll(query, replacement);
  final lower = text.toLowerCase();
  final q = query.toLowerCase();
  final idx = lower.indexOf(q);
  if (idx < 0) return null;
  final buf = StringBuffer();
  var from = 0;
  var at = idx;
  while (at >= 0) {
    buf.write(text.substring(from, at));
    buf.write(replacement);
    from = at + q.length;
    at = lower.indexOf(q, from);
  }
  buf.write(text.substring(from));
  return buf.toString();
}

/// الخلية المطابقة التالية بعد موضع معين (دوران من الأول).
CellPos? nextMatch(
  List<CellPos> matches,
  CellPos from, {
  bool backwards = false,
}) {
  if (matches.isEmpty) return null;
  if (!backwards) {
    for (final m in matches) {
      if (m.row > from.row || (m.row == from.row && m.col > from.col)) return m;
    }
    return matches.first;
  }
  for (final m in matches.reversed) {
    if (m.row < from.row || (m.row == from.row && m.col < from.col)) return m;
  }
  return matches.last;
}

// ── فرز وفلترة وقيم مميزة ───────────────────────────────────────────

int compareCellValues(Object? a, Object? b) {
  if (a is num && b is num) return a.compareTo(b);
  final na = a is String ? parseNumberText(a) : null;
  final nb = b is String ? parseNumberText(b) : null;
  if (na != null && nb != null) return na.compareTo(nb);
  if (a == null && b == null) return 0;
  if (a == null) return -1;
  if (b == null) return 1;
  return normalizeForMatch('$a').compareTo(normalizeForMatch('$b'));
}

/// قيم معروضة مميزة لعمود (للفلتر) مرتبة، مع عدد كل قيمة.
List<({String value, int count})> distinctValues(Iterable<String> displays) {
  final counts = <String, int>{};
  for (final d in displays) {
    counts[d] = (counts[d] ?? 0) + 1;
  }
  final out = counts.entries.map((e) => (value: e.key, count: e.value)).toList()
    ..sort((a, b) => compareCellValues(a.value, b.value));
  return out;
}

/// عرض عمود مناسب تلقائياً من أطول نص (تقدير بعرض حرف Cairo ~7.2px).
double autoFitWidth(
  Iterable<String> texts, {
  double min = 64,
  double max = 380,
  double charWidth = 7.4,
}) {
  var longest = 0;
  for (final t in texts) {
    if (t.length > longest) longest = t.length;
  }
  return (longest * charWidth + 26).clamp(min, max).toDouble();
}

// ── تسجيل يوم سريع: خطة الحفظ النقية ────────────────────────────────

/// إدخال عامل واحد في «تسجيل يوم سريع».
class BulkDayInput {
  final int workerId;
  final String workerName;
  final num workerDayRate;
  final num workerNightRate;
  final bool day;
  final bool night;
  final double advance;
  final double deduction;
  final int? existingAttendanceId;
  final int? existingAdvanceId;
  final int? existingDeductionId;
  const BulkDayInput({
    required this.workerId,
    required this.workerName,
    required this.workerDayRate,
    required this.workerNightRate,
    this.day = false,
    this.night = false,
    this.advance = 0,
    this.deduction = 0,
    this.existingAttendanceId,
    this.existingAdvanceId,
    this.existingDeductionId,
  });
}

/// عملية حفظ واحدة: إضافة أو تحديث سجل بشكل بياناته الحالي بالضبط.
/// لا توجد عملية حذف — تصفير قيمة لا يمسح سجلاً موجوداً (قرار إنتاج).
class BulkOp {
  final String collection;
  final bool isUpdate;
  final Map<String, dynamic> record;
  final String description;
  const BulkOp(this.collection, this.isUpdate, this.record, this.description);
}

/// بناء عمليات حفظ صف عامل واحد، بنفس أشكال سجلات daily_ops حرفياً:
/// حضور (بـ snapshots الأسعار)، سلفة، خصم نقدي. الصف الفارغ تماماً
/// (لا حضور ولا سلفة ولا خصم ولا سجل موجود) لا ينتج أي عملية،
/// فلا تتولد سجلات فارغة من نقرات عابرة.
List<BulkOp> planBulkDayRow(
  BulkDayInput input, {
  required String date,
  required int? projectId,
  required num companyDayRate,
  required num companyNightRate,
  required String fundedBy,
  String fundedByName = '',
  required String paidFrom,
  Map<String, dynamic>? existingAttendance,
  Map<String, dynamic>? existingAdvance,
  Map<String, dynamic>? existingDeduction,
}) {
  final ops = <BulkOp>[];
  // حضور: ينشأ عند وجود يوم/سهرة، ويُحدَّث لو موجود أصلاً (حتى لو صُفّر،
  // لأن تصفير الحضور معلومة مقصودة والسجل نفسه لا يُحذف).
  if (input.day || input.night || existingAttendance != null) {
    final rec = <String, dynamic>{
      ...?existingAttendance,
      'date': date,
      'workerId': input.workerId,
      'projectId': projectId ?? 0,
      'dayWorked': input.day ? 1 : 0,
      'nightWorked': input.night ? 1 : 0,
      'workerDayRateSnapshot': existingAttendance != null
          ? (existingAttendance['workerDayRateSnapshot'] as num? ??
                input.workerDayRate)
          : input.workerDayRate,
      'workerNightRateSnapshot': existingAttendance != null
          ? (existingAttendance['workerNightRateSnapshot'] as num? ??
                input.workerNightRate)
          : input.workerNightRate,
      'companyDayRateSnapshot': companyDayRate,
      'companyNightRateSnapshot': companyNightRate,
      'note': existingAttendance?['note'] ?? '',
    };
    ops.add(
      BulkOp(
        'attendances',
        existingAttendance != null,
        rec,
        '${existingAttendance == null ? 'حضور' : 'تعديل حضور'} ${input.workerName} يوم $date',
      ),
    );
  }
  // سلفة: مبلغ موجب فقط ينشئ/يحدّث؛ الصفر لا يمسح سلفة موجودة.
  if (input.advance > 0) {
    if (existingAdvance == null) {
      ops.add(
        BulkOp('advances', false, {
          'date': date,
          'workerId': input.workerId,
          'amount': input.advance,
          'reason': 'سلفة يوم $date',
          'settlementId': null,
          'projectId': projectId,
          'fundedBy': fundedBy,
          'fundedByName': fundedByName,
          'paidFrom': paidFrom,
          'withdrawalFee': 0,
          'notes': 'مسجلة من تسجيل يوم سريع',
        }, 'سلفة ${input.advance} لـ ${input.workerName}'),
      );
    } else if ((existingAdvance['amount'] as num? ?? 0) != input.advance) {
      ops.add(
        BulkOp('advances', true, {
          ...existingAdvance,
          'amount': input.advance,
        }, 'تعديل سلفة ${input.workerName} يوم $date'),
      );
    }
  }
  // خصم نقدي بنفس شكل deductionsSpec.
  if (input.deduction > 0) {
    if (existingDeduction == null) {
      ops.add(
        BulkOp('deductions', false, {
          'date': date,
          'workerId': input.workerId,
          'mode': 'money',
          'daysDeducted': 0,
          'amount': input.deduction,
          'reason': 'خصم إداري آخر',
          'projectId': projectId,
          'settlementId': null,
          'notes': 'مسجل من تسجيل يوم سريع',
        }, 'خصم ${input.deduction} على ${input.workerName}'),
      );
    } else if ((existingDeduction['amount'] as num? ?? 0) != input.deduction) {
      ops.add(
        BulkOp('deductions', true, {
          ...existingDeduction,
          'amount': input.deduction,
        }, 'تعديل خصم ${input.workerName} يوم $date'),
      );
    }
  }
  return ops;
}
