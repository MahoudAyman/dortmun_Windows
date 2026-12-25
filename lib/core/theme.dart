import 'package:material_ui/material_ui.dart';

/// هوية دورتمون على سطح المكتب: إنتاجية أولاً على طراز Fluent/Win11 —
/// كثافة مدمجة، خطوط 12–14، زوايا صغيرة (6–10)، حدود خفيفة بدل الظلال،
/// وكحلي + أزرق ملكي + كهرماني بخط Cairo.
class DortmunColors {
  static const navy = Color(0xFF0B1226);
  static const navy2 = Color(0xFF12204A);
  static const slate = Color(0xFF1E293B);
  static const amber = Color(0xFFF59E0B);
  static const amberDark = Color(0xFFD97706);
  static const amberLight = Color(0xFFFBBF24);
  static const blue = Color(0xFF2563EB);
  static const blueDeep = Color(0xFF1D4ED8);
  static const sky = Color(0xFF0EA5E9);
  static const green = Color(0xFF059669);
  static const emerald = Color(0xFF10B981);
  static const rose = Color(0xFFE11D48);
  static const violet = Color(0xFF7C3AED);
  static const teal = Color(0xFF0D9488);
  static const pink = Color(0xFFDB2777);

  static const heroGradient = LinearGradient(
    colors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF0EA5E9)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
  static const navyGradient = LinearGradient(
    colors: [navy, navy2, Color(0xFF1E3A8A)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
  static const amberGradient = LinearGradient(
    colors: [amberLight, amber, amberDark],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
  static const greenGradient = LinearGradient(
    colors: [emerald, green],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );
  static const violetGradient = LinearGradient(
    colors: [Color(0xFF8B5CF6), violet],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// خلفية مساحة العمل: سطح هادئ شبه مسطح — لا تدرجات ضخمة ولا بقع لونية.
  static LinearGradient micaGradient(bool dark) => LinearGradient(
    colors: dark
        ? const [Color(0xFF0C1428), Color(0xFF0A1122)]
        : const [Color(0xFFF2F5FA), Color(0xFFEDF1F8)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// سطح شبه شفاف للشريط الجانبي وشريط الأوامر وشريط الحالة.
  static Color acrylic(bool dark) => dark
      ? const Color(0xFF101A30).withValues(alpha: 0.92)
      : Colors.white.withValues(alpha: 0.86);

  /// حد Fluent خفيف.
  static Color fluentBorder(bool dark) =>
      dark ? const Color(0xFF2A3A5C) : const Color(0xFFD5DFEE);

  /// طبقة hover على طراز ويندوز.
  static Color hoverOverlay(bool dark) => dark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.045);

  /// خلفية صف مختار في الجداول والقوائم.
  static Color selection(bool dark) =>
      dark ? amber.withValues(alpha: 0.20) : blue.withValues(alpha: 0.12);

  /// لون التمييز الأساسي حسب المظهر.
  static Color accent(bool dark) => dark ? amber : blueDeep;

  static const palette = [
    blue,
    amberDark,
    green,
    violet,
    rose,
    teal,
    pink,
    sky,
  ];
  static Color forIndex(int i) => palette[i.abs() % palette.length];
}

ThemeData dortmunTheme(Brightness brightness, {bool compact = true}) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: DortmunColors.blue,
    brightness: brightness,
    primary: dark ? DortmunColors.amber : DortmunColors.blueDeep,
    secondary: DortmunColors.amberDark,
    tertiary: DortmunColors.teal,
    surface: dark ? const Color(0xFF101A30) : Colors.white,
    surfaceContainerLowest: dark
        ? const Color(0xFF0B1226)
        : const Color(0xFFF8FAFC),
  );
  final border = DortmunColors.fluentBorder(dark);
  // مقاييس سطح المكتب: compact هي الافتراضية، وcomfortable توسّع الحشو فقط.
  final btnPad = compact
      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
      : const EdgeInsets.symmetric(horizontal: 18, vertical: 11);
  final inputPad = compact
      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 9)
      : const EdgeInsets.symmetric(horizontal: 14, vertical: 12);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: dark
        ? const Color(0xFF0A1122)
        : const Color(0xFFEEF2F8),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF101A30) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: border),
      ),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF16223D) : const Color(0xFFF1F5F9),
      isDense: compact,
      contentPadding: inputPad,
      hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
      labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: DortmunColors.blue, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: btnPad,
        minimumSize: Size(0, compact ? 34 : 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: btnPad,
        minimumSize: Size(0, compact ? 34 : 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: border),
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(color: border),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      labelStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: DortmunColors.acrylic(dark),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: compact ? 44 : 52,
      titleSpacing: 14,
      shape: Border(bottom: BorderSide(color: border)),
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 15.5,
        fontWeight: FontWeight.w900,
        color: dark ? const Color(0xFFF8FAFC) : DortmunColors.navy,
      ),
      iconTheme: IconThemeData(
        size: 20,
        color: dark ? const Color(0xFFF8FAFC) : DortmunColors.navy,
      ),
      actionsIconTheme: const IconThemeData(size: 20),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: dark ? const Color(0xFF0B1226) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(12)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      backgroundColor: dark ? const Color(0xFF101A30) : Colors.white,
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: border),
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 16,
        fontWeight: FontWeight.w900,
        color: dark ? const Color(0xFFF8FAFC) : DortmunColors.navy,
      ),
      contentTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 13,
        color: dark ? const Color(0xFFDCE6F5) : DortmunColors.slate,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      contentTextStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      dense: compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      minTileHeight: compact ? 36 : 48,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: dark ? const Color(0xFFF1F5F9) : DortmunColors.navy,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 11.5,
        color: dark ? const Color(0xFFB6C3DA) : const Color(0xFF475569),
      ),
    ),
    visualDensity: compact
        ? const VisualDensity(horizontal: -2, vertical: -2)
        : VisualDensity.standard,
    hoverColor: DortmunColors.hoverOverlay(dark),
    focusColor: DortmunColors.accent(dark).withValues(alpha: 0.14),
    textTheme: _textTheme(dark),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        iconSize: 19,
        padding: const EdgeInsets.all(6),
        minimumSize: const Size(32, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 12.5,
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: border),
      ),
      elevation: 6,
      textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: border),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 4),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      showDuration: const Duration(seconds: 4),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      textStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontSize: 11.5,
        color: Colors.white,
      ),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1E2C4A) : DortmunColors.slate,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: border),
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbVisibility: const WidgetStatePropertyAll(true),
      trackVisibility: const WidgetStatePropertyAll(false),
      interactive: true,
      thickness: const WidgetStatePropertyAll(9),
      radius: const Radius.circular(5),
      thumbColor: WidgetStatePropertyAll(
        (dark ? const Color(0xFF8FA6C8) : const Color(0xFF93A7C4)).withValues(
          alpha: 0.75,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: DortmunColors.acrylic(dark),
      indicatorColor: DortmunColors.accent(dark).withValues(alpha: 0.18),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
      selectedLabelTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w900,
        fontSize: 12,
      ),
      unselectedLabelTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (dark ? DortmunColors.amberDark : DortmunColors.blueDeep)
            : (dark ? const Color(0xFF33456B) : const Color(0xFFCBD5E1)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    dataTableTheme: DataTableThemeData(
      headingRowHeight: 34,
      dataRowMinHeight: compact ? 32 : 42,
      dataRowMaxHeight: compact ? 36 : 48,
      headingTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 12,
        fontWeight: FontWeight.w900,
        color: dark ? const Color(0xFFB6C3DA) : const Color(0xFF475569),
      ),
      dataTextStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 12.5),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}

/// تسلسل طباعي أكثف مناسب لسطح المكتب، بخط Cairo دائماً.
/// الأساس 12–14 للنصوص، والعناوين لا تتجاوز 19 إلا للعرض.
TextTheme _textTheme(bool dark) {
  final base = dark ? const Color(0xFFF1F5F9) : DortmunColors.navy;
  final muted = dark ? const Color(0xFFB6C3DA) : const Color(0xFF475569);
  TextStyle style(double size, FontWeight weight, [Color? color]) => TextStyle(
    fontFamily: 'Cairo',
    fontSize: size,
    fontWeight: weight,
    color: color ?? base,
    height: 1.35,
  );
  return TextTheme(
    displaySmall: style(28, FontWeight.w900),
    headlineMedium: style(22, FontWeight.w900),
    headlineSmall: style(19, FontWeight.w900),
    titleLarge: style(16.5, FontWeight.w900),
    titleMedium: style(14.5, FontWeight.w800),
    titleSmall: style(13, FontWeight.w800),
    bodyLarge: style(14, FontWeight.w600),
    bodyMedium: style(13, FontWeight.w600),
    bodySmall: style(12, FontWeight.w600, muted),
    labelLarge: style(13, FontWeight.w800),
    labelMedium: style(12, FontWeight.w800),
    labelSmall: style(11, FontWeight.w800, muted),
  );
}
