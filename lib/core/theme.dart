import 'package:material_ui/material_ui.dart';

/// هوية دورتمون الحديثة: كحلي عميق + أزرق ملكي + كهرماني، خط Cairo.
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

  /// خلفية Mica: تدرج هادئ بطبقات مثل ويندوز 11.
  static LinearGradient micaGradient(bool dark) => LinearGradient(
    colors: dark
        ? const [Color(0xFF0A1122), Color(0xFF0E1830), Color(0xFF0B1226)]
        : const [Color(0xFFEFF4FB), Color(0xFFF7FAFE), Color(0xFFEAF1FA)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// سطح Acrylic شبه شفاف للشريط الجانبي وشريط الأوامر.
  static Color acrylic(bool dark) => dark
      ? const Color(0xFF101A30).withValues(alpha: 0.88)
      : Colors.white.withValues(alpha: 0.78);

  /// حد Fluent خفيف.
  static Color fluentBorder(bool dark) =>
      dark ? const Color(0xFF2A3A5C) : const Color(0xFFD9E3F0);

  /// طبقة hover على طراز ويندوز.
  static Color hoverOverlay(bool dark) => dark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.045);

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

ThemeData dortmunTheme(Brightness brightness, {bool compact = false}) {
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
  final border = dark ? const Color(0xFF22304F) : const Color(0xFFE6ECF5);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor: dark
        ? const Color(0xFF070D1D)
        : const Color(0xFFF3F6FB),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF101A30) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF16223D) : const Color(0xFFF1F5F9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: DortmunColors.blue, width: 1.8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      side: BorderSide(color: border),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 21,
        fontWeight: FontWeight.w900,
        color: dark ? const Color(0xFFF8FAFC) : DortmunColors.navy,
      ),
      iconTheme: IconThemeData(
        color: dark ? const Color(0xFFF8FAFC) : DortmunColors.navy,
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: dark ? const Color(0xFF0B1226) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(32)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      backgroundColor: dark ? const Color(0xFF101A30) : Colors.white,
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
    hoverColor: DortmunColors.hoverOverlay(dark),
    focusColor: (dark ? DortmunColors.amber : DortmunColors.blue).withValues(
      alpha: 0.14,
    ),
    textTheme: _textTheme(dark),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: border),
      ),
      elevation: 8,
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: border),
          ),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      showDuration: const Duration(seconds: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontSize: 12,
        color: Colors.white,
      ),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1E2C4A) : DortmunColors.slate,
        borderRadius: BorderRadius.circular(6),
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
      indicatorColor: (dark ? DortmunColors.amber : DortmunColors.blue)
          .withValues(alpha: 0.18),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      selectedLabelTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w900,
        fontSize: 12.5,
      ),
      unselectedLabelTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w700,
        fontSize: 12.5,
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
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}

/// تسلسل طباعي أكثف مناسب لسطح المكتب، بخط Cairo دائماً.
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
    displaySmall: style(32, FontWeight.w900),
    headlineMedium: style(26, FontWeight.w900),
    headlineSmall: style(22, FontWeight.w900),
    titleLarge: style(19, FontWeight.w900),
    titleMedium: style(16, FontWeight.w800),
    titleSmall: style(14, FontWeight.w800),
    bodyLarge: style(15, FontWeight.w600),
    bodyMedium: style(13.5, FontWeight.w600),
    bodySmall: style(12, FontWeight.w600, muted),
    labelLarge: style(13.5, FontWeight.w800),
    labelMedium: style(12, FontWeight.w800),
    labelSmall: style(11, FontWeight.w800, muted),
  );
}
