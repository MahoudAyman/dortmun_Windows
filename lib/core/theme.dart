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

  static const palette = [
    blue, amberDark, green, violet, rose, teal, pink, sky,
  ];
  static Color forIndex(int i) => palette[i.abs() % palette.length];
}

ThemeData dortmunTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: DortmunColors.blue,
    brightness: brightness,
    primary: dark ? DortmunColors.amber : DortmunColors.blueDeep,
    secondary: DortmunColors.amberDark,
    tertiary: DortmunColors.teal,
    surface: dark ? const Color(0xFF101A30) : Colors.white,
    surfaceContainerLowest: dark ? const Color(0xFF0B1226) : const Color(0xFFF8FAFC),
  );
  final border = dark ? const Color(0xFF22304F) : const Color(0xFFE6ECF5);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Cairo',
    scaffoldBackgroundColor:
        dark ? const Color(0xFF070D1D) : const Color(0xFFF3F6FB),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF101A30) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: border),
      ),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF16223D) : const Color(0xFFF1F5F9),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: DortmunColors.blue, width: 1.8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: const TextStyle(
            fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
            fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
          color: dark ? const Color(0xFFF8FAFC) : DortmunColors.navy),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
    }),
  );
}
