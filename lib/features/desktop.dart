import 'package:flutter/gestures.dart' show kMiddleMouseButton;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/quick_add.dart';

/// طبقة سطح المكتب لدورتمون — تطبيق إنتاجية ويندوز حقيقي:
/// شريط جانبي كثيف قابل لتغيير العرض، شريط أوامر (Ribbon) مجمّع،
/// مساحة عمل بتبويبات قابلة للإغلاق، وشريط حالة دائم في الأسفل.
///
/// تفضيلات سطح المكتب محفوظة محلياً عبر SharedPreferences (مفاتيح win_*)
/// ولا تلمس بيانات المزامنة إطلاقاً. مفتاح `density` مشترك مع الـ store
/// عشان إعداد الكثافة يبقى واحد في كل التطبيق.

const double kDesktopBreakpoint = 900;

/// إصدار واجهة ويندوز المعروض في «عن التطبيق» وشريط الحالة.
const String kDesktopVersion = '2.3.0';

// ─────────────────────────── نموذج التنقل ───────────────────────────

class DesktopNavItem {
  final String route;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Color color;
  final String group;
  const DesktopNavItem(
    this.route,
    this.label,
    this.icon,
    this.activeIcon,
    this.color,
    this.group,
  );
}

const _main = 'الرئيسية';
const _ops = 'التشغيل اليومي';
const _money = 'الفلوس والحسابات';
const _reports = 'تقارير وذكاء';
const _system = 'النظام';

const desktopNavItems = <DesktopNavItem>[
  DesktopNavItem(
    'dashboard',
    'اللوحة',
    Icons.dashboard_outlined,
    Icons.dashboard,
    DortmunColors.blue,
    _main,
  ),
  DesktopNavItem(
    'daily-ops',
    'تشغيل اليوم',
    Icons.how_to_reg_outlined,
    Icons.how_to_reg,
    DortmunColors.green,
    _main,
  ),
  DesktopNavItem(
    'custodians',
    'الأمناء',
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
    DortmunColors.violet,
    _main,
  ),
  DesktopNavItem(
    'excel',
    'إكسيل مباشر',
    Icons.table_chart_outlined,
    Icons.table_chart,
    Color(0xFF107C41),
    _main,
  ),
  DesktopNavItem(
    'zaki',
    'المساعد الذكي زكي',
    Icons.smart_toy_outlined,
    Icons.smart_toy,
    DortmunColors.amberDark,
    _main,
  ),
  DesktopNavItem(
    'bulk',
    'إضافة جماعية',
    Icons.groups_outlined,
    Icons.groups,
    DortmunColors.teal,
    _ops,
  ),
  DesktopNavItem(
    'workers',
    'العمال والنحاتية',
    Icons.engineering_outlined,
    Icons.engineering,
    DortmunColors.amberDark,
    _ops,
  ),
  DesktopNavItem(
    'projects',
    'المشاريع',
    Icons.apartment_outlined,
    Icons.apartment,
    DortmunColors.blue,
    _ops,
  ),
  DesktopNavItem(
    'daily',
    'كشف اليوم بالتفصيل',
    Icons.today_outlined,
    Icons.today,
    DortmunColors.rose,
    _ops,
  ),
  DesktopNavItem(
    'alerts',
    'التنبيهات والمتابعة',
    Icons.notifications_active_outlined,
    Icons.notifications_active,
    DortmunColors.amberDark,
    _ops,
  ),
  DesktopNavItem(
    'advances',
    'السلف',
    Icons.payments_outlined,
    Icons.payments,
    DortmunColors.amberDark,
    _money,
  ),
  DesktopNavItem(
    'deductions',
    'الخصومات والجزاءات',
    Icons.remove_circle_outline,
    Icons.remove_circle,
    DortmunColors.rose,
    _money,
  ),
  DesktopNavItem(
    'settlements',
    'قبض يوم ١٥ والتسويات',
    Icons.event_available_outlined,
    Icons.event_available,
    DortmunColors.green,
    _money,
  ),
  DesktopNavItem(
    'checks',
    'الشيكات',
    Icons.account_balance_outlined,
    Icons.account_balance,
    DortmunColors.blue,
    _money,
  ),
  DesktopNavItem(
    'incoming',
    'المقبوضات الواردة',
    Icons.south_west,
    Icons.south_west,
    DortmunColors.green,
    _money,
  ),
  DesktopNavItem(
    'expenses',
    'المصاريف',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    DortmunColors.pink,
    _money,
  ),
  DesktopNavItem(
    'extracts',
    'المستخلصات',
    Icons.description_outlined,
    Icons.description,
    DortmunColors.blue,
    _money,
  ),
  DesktopNavItem(
    'extras',
    'الإضافي والناش',
    Icons.add_task_outlined,
    Icons.add_task,
    DortmunColors.teal,
    _money,
  ),
  DesktopNavItem(
    'ledger',
    'حسابي الشامل والخزنة',
    Icons.account_balance,
    Icons.account_balance,
    DortmunColors.violet,
    _money,
  ),
  DesktopNavItem(
    'reports',
    'التقارير',
    Icons.bar_chart_outlined,
    Icons.bar_chart,
    DortmunColors.blue,
    _reports,
  ),
  DesktopNavItem(
    'search',
    'بحث شامل',
    Icons.search,
    Icons.search,
    DortmunColors.sky,
    _reports,
  ),
  DesktopNavItem(
    'sync',
    'مركز المزامنة',
    Icons.sync_outlined,
    Icons.sync,
    DortmunColors.blue,
    _system,
  ),
  DesktopNavItem(
    'notifications',
    'مركز الإشعارات',
    Icons.notifications_outlined,
    Icons.notifications,
    DortmunColors.rose,
    _system,
  ),
  DesktopNavItem(
    'settings',
    'الإعدادات',
    Icons.settings_outlined,
    Icons.settings,
    DortmunColors.slate,
    _system,
  ),
  DesktopNavItem(
    'about',
    'عن دورتمون',
    Icons.info_outline,
    Icons.info,
    DortmunColors.sky,
    _system,
  ),
];

const desktopNavGroups = [_main, _ops, _money, _reports, _system];

DesktopNavItem? navItemForRoute(String route) {
  for (final item in desktopNavItems) {
    if (item.route == route) return item;
  }
  return null;
}

/// مسارات التبويبات الخمسة الرئيسية المثبتة بالترتيب (Ctrl+1..5).
const desktopTabRoutes = [
  'dashboard',
  'daily-ops',
  'custodians',
  'excel',
  'zaki',
];

// ─────────────────── تفضيلات سطح المكتب المحلية ───────────────────

class DesktopPrefs extends ChangeNotifier {
  DesktopPrefs._();
  static final DesktopPrefs instance = DesktopPrefs._();

  List<String> favorites = [];
  List<String> recents = [];
  bool collapsed = false;

  /// الكثافة المدمجة هي الافتراضية على سطح المكتب.
  bool compact = true;
  String? startupRoute;

  /// عرض الشريط الجانبي القابل للسحب (180–340).
  double sidebarWidth = 232;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      favorites = prefs.getStringList('win_favorites') ?? [];
      recents = prefs.getStringList('win_recents') ?? [];
      collapsed = prefs.getBool('win_collapsed') ?? false;
      sidebarWidth = (prefs.getDouble('win_sidebar_width') ?? 232).clamp(
        180,
        340,
      );
      final density = prefs.getString('density');
      if (density == null) {
        // أول تشغيل على سطح المكتب: مدمجة افتراضياً، ونكتب المفتاح
        // المشترك عشان الـ store يقرأ نفس القيمة.
        compact = true;
        await prefs.setString('density', 'compact');
      } else {
        compact = density == 'compact';
      }
      startupRoute = prefs.getString('startup_page');
      notifyListeners();
    } catch (_) {
      // تفضيلات محلية فقط — فشلها لا يوقف التطبيق.
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('win_favorites', favorites);
      await prefs.setStringList('win_recents', recents);
      await prefs.setBool('win_collapsed', collapsed);
      await prefs.setDouble('win_sidebar_width', sidebarWidth);
      await prefs.setString('density', compact ? 'compact' : 'comfortable');
      if (startupRoute == null) {
        await prefs.setString('startup_page', 'dashboard');
      } else {
        await prefs.setString('startup_page', startupRoute!);
      }
    } catch (_) {}
  }

  bool isFavorite(String route) => favorites.contains(route);

  void toggleFavorite(String route) {
    if (favorites.contains(route)) {
      favorites = [...favorites]..remove(route);
    } else {
      favorites = [...favorites, route];
    }
    notifyListeners();
    _save();
  }

  void recordRecent(String route) {
    if (route == 'about' || route == 'search') return;
    if (navItemForRoute(route) == null) return;
    recents = [route, ...recents.where((r) => r != route)].take(6).toList();
    notifyListeners();
    _save();
  }

  void setCollapsed(bool value) {
    collapsed = value;
    notifyListeners();
    _save();
  }

  void setCompact(bool value) {
    if (compact == value) return;
    compact = value;
    notifyListeners();
    _save();
  }

  void setSidebarWidth(double value, {bool save = true}) {
    sidebarWidth = value.clamp(180, 340);
    notifyListeners();
    if (save) _save();
  }

  void setStartupRoute(String? route) {
    startupRoute = route;
    notifyListeners();
    _save();
  }
}

// ─────────────────────────── إجراءات مشتركة ───────────────────────────

Future<void> toggleThemeMode(BuildContext context, AppStore store) async {
  final dark = Theme.of(context).brightness == Brightness.dark;
  store.themeMode = dark ? 'light' : 'dark';
  await store.savePrefs();
}

/// تبديل الكثافة من أي مكان (شريط الحالة/الشريط الجانبي/اللوحة):
/// يحدّث تفضيلات سطح المكتب والـ store معاً عشان كل الصفحات تتفق.
Future<void> setDensity(AppStore store, bool compact) async {
  DesktopPrefs.instance.setCompact(compact);
  store.density = compact ? 'compact' : 'comfortable';
  await store.savePrefs();
}

Future<void> exportAllExcel(BuildContext context, AppStore store) async {
  await shareXlsx(buildFullWorkbook(store), fullWorkbookFilename());
}

/// تحديث المزامنة: لو فيه تغييرات معلقة نرفعها، وإلا نجلب من الخادم.
Future<void> syncNow(BuildContext context, AppStore store) async {
  final hadPending = store.pendingChanges > 0;
  final ok = hadPending
      ? await store.retryPushNow()
      : await store.pullFromCloud();
  if (!context.mounted) return;
  showSnack(
    context,
    ok
        ? (hadPending
              ? 'اترفعت البيانات للخادم ✓'
              : 'اتحدّثت البيانات من الخادم ✓')
        : 'المزامنة ما كملتش — شوف مركز المزامنة',
  );
}

String companyNameOf(AppStore store) {
  final name = strOf(store.settings, 'companyName').trim();
  return name.isEmpty ? 'دورتمون للمقاولات' : name;
}

// ─────────────────────────────── الشعار ───────────────────────────────

/// الشعار الحقيقي من الأصول، مع بديل حرفي لو فشل تحميل الصورة. بدون ظلال.
class DortmunLogo extends StatelessWidget {
  final double size;
  final double radius;
  const DortmunLogo({super.key, this.size = 40, this.radius = 8});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/icon/app_icon.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => Container(
          width: size,
          height: size,
          color: DortmunColors.amber,
          alignment: Alignment.center,
          child: Text(
            'د',
            style: TextStyle(
              fontSize: size * 0.55,
              fontWeight: FontWeight.w900,
              color: DortmunColors.navy,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showAboutDortmun(BuildContext context, AppStore store) {
  final email = store.supabase.userEmail ?? '';
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DortmunLogo(size: 72, radius: 16),
            const SizedBox(height: 12),
            Text(
              companyNameOf(store),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            const Text(
              'نظام الإدارة الهندسية والمالية — نسخة ويندوز',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                Chip(
                  avatar: const Icon(Icons.info_outline, size: 15),
                  label: const Text('الإصدار $kDesktopVersion'),
                ),
                if (email.isNotEmpty)
                  Chip(
                    avatar: const Icon(Icons.mail_outline, size: 15),
                    label: Text(email),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'الحذف ممنوع من التطبيق نهائياً — الحذف من Supabase بس. '
              'كل جنيه متتبع بالأمين، وفودافون كاش منفصل عن كاش الجيب.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('تمام'),
        ),
      ],
    ),
  );
}

// ───────────────────────── خلفية مساحة العمل ─────────────────────────

/// خلفية هادئة شبه مسطحة — لا بقع لونية ولا تدرجات ضخمة.
class MicaBackground extends StatelessWidget {
  final Widget child;
  const MicaBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: DortmunColors.micaGradient(dark)),
      child: child,
    );
  }
}

// ───────────────────────── الشريط الجانبي ─────────────────────────

/// شريط تنقل كثيف (صفوف ~30px) مجمّع، قابل للطي لأيقونات،
/// وعرضه قابل للسحب من الحافة. في RTL يظهر يميناً لأنه أول عنصر في الـ Row.
class DesktopSidebar extends StatelessWidget {
  final AppStore store;
  final String activeRoute;
  final ValueChanged<String> onRoute;
  final VoidCallback onSearch;
  const DesktopSidebar({
    super.key,
    required this.store,
    required this.activeRoute,
    required this.onRoute,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    final prefs = DesktopPrefs.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([store, prefs]),
      builder: (context, _) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final collapsed = prefs.collapsed;
        final width = collapsed ? 54.0 : prefs.sidebarWidth;
        return SizedBox(
          width: width,
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: DortmunColors.acrylic(dark),
                    border: BorderDirectional(
                      end: BorderSide(color: DortmunColors.fluentBorder(dark)),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(context, collapsed),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          collapsed ? 8 : 10,
                          2,
                          collapsed ? 8 : 10,
                          6,
                        ),
                        child: _searchButton(context, collapsed),
                      ),
                      Expanded(child: _navList(context, collapsed)),
                      _footer(context, collapsed, dark),
                    ],
                  ),
                ),
              ),
              if (!collapsed)
                PositionedDirectional(
                  end: 0,
                  top: 0,
                  bottom: 0,
                  width: 6,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeLeftRight,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      // في RTL الشريط يميناً وحافته الحرة شمالاً:
                      // السحب شمالاً (dx سالب) يوسّع.
                      onHorizontalDragUpdate: (d) => prefs.setSidebarWidth(
                        prefs.sidebarWidth - d.delta.dx,
                        save: false,
                      ),
                      onHorizontalDragEnd: (_) =>
                          prefs.setSidebarWidth(prefs.sidebarWidth),
                      onDoubleTap: () => prefs.setSidebarWidth(232),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, bool collapsed) {
    final prefs = DesktopPrefs.instance;
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
        child: Column(
          children: [
            Tooltip(
              message: companyNameOf(store),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onRoute('about'),
                child: const DortmunLogo(size: 36, radius: 8),
              ),
            ),
            IconButton(
              tooltip: 'توسيع الشريط الجانبي',
              icon: const Icon(Icons.keyboard_double_arrow_left, size: 18),
              onPressed: () => prefs.setCollapsed(false),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onRoute('about'),
            child: const DortmunLogo(size: 38, radius: 9),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  companyNameOf(store),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
                Text(
                  store.supabase.userEmail ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'طي الشريط الجانبي',
            icon: const Icon(Icons.keyboard_double_arrow_right, size: 18),
            onPressed: () => prefs.setCollapsed(true),
          ),
        ],
      ),
    );
  }

  Widget _searchButton(BuildContext context, bool collapsed) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final child = InkWell(
      borderRadius: BorderRadius.circular(6),
      hoverColor: DortmunColors.hoverOverlay(dark),
      onTap: onSearch,
      child: Container(
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 9),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: DortmunColors.fluentBorder(dark)),
        ),
        child: collapsed
            ? const Icon(Icons.search, size: 18)
            : Row(
                children: [
                  const Icon(Icons.search, size: 16),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'ابحث أو نفّذ أمراً…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const _KeyCap('Ctrl+K'),
                ],
              ),
      ),
    );
    return collapsed
        ? Tooltip(message: 'بحث وأوامر (Ctrl+K)', child: child)
        : child;
  }

  Widget _navList(BuildContext context, bool collapsed) {
    final prefs = DesktopPrefs.instance;
    final favorites = prefs.favorites
        .map(navItemForRoute)
        .whereType<DesktopNavItem>()
        .toList();
    final recents = prefs.recents
        .where((r) => !prefs.favorites.contains(r))
        .map(navItemForRoute)
        .whereType<DesktopNavItem>()
        .take(5)
        .toList();
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 7 : 8),
      children: [
        if (favorites.isNotEmpty) ...[
          _groupTitle(context, 'المثبتة', collapsed),
          for (final item in favorites) _item(context, item, collapsed),
        ],
        if (recents.isNotEmpty) ...[
          _groupTitle(context, 'الأخيرة', collapsed),
          for (final item in recents) _item(context, item, collapsed),
        ],
        for (final group in desktopNavGroups) ...[
          _groupTitle(context, group, collapsed),
          for (final item in desktopNavItems.where((i) => i.group == group))
            _item(context, item, collapsed),
        ],
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _groupTitle(BuildContext context, String title, bool collapsed) {
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Divider(
          height: 1,
          color: DortmunColors.fluentBorder(
            Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 11, 8, 3),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.2,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _item(BuildContext context, DesktopNavItem item, bool collapsed) {
    return _SidebarItem(
      item: item,
      selected: activeRoute == item.route,
      collapsed: collapsed,
      pinned: DesktopPrefs.instance.isFavorite(item.route),
      isStartup: DesktopPrefs.instance.startupRoute == item.route,
      onTap: () => onRoute(item.route),
    );
  }

  Widget _footer(BuildContext context, bool collapsed, bool dark) {
    final prefs = DesktopPrefs.instance;
    final buttons = <Widget>[
      _footerIcon(
        context,
        tooltip: dark ? 'المظهر الفاتح' : 'المظهر الداكن',
        icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        onPressed: () => toggleThemeMode(context, store),
      ),
      _footerIcon(
        context,
        tooltip: prefs.compact ? 'كثافة مريحة' : 'كثافة مدمجة',
        icon: prefs.compact
            ? Icons.density_medium_outlined
            : Icons.density_small_outlined,
        onPressed: () => setDensity(store, !prefs.compact),
      ),
      _footerIcon(
        context,
        tooltip: 'عن دورتمون — الإصدار $kDesktopVersion',
        icon: Icons.info_outline,
        onPressed: () => onRoute('about'),
      ),
      _footerIcon(
        context,
        tooltip: 'الإعدادات',
        icon: Icons.settings_outlined,
        onPressed: () => onRoute('settings'),
      ),
      _footerIcon(
        context,
        tooltip: 'تسجيل الخروج',
        icon: Icons.logout_outlined,
        onPressed: () => _confirmSignOut(context),
      ),
    ];
    return Container(
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 4 : 8, vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: DortmunColors.fluentBorder(dark)),
        ),
      ),
      child: collapsed
          ? Column(children: buttons)
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: buttons,
            ),
    );
  }

  Widget _footerIcon(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج؟'),
        content: Text(
          store.pendingChanges > 0
              ? 'فيه ${store.number(store.pendingChanges)} تغيير لسه ما اترفعش للخادم. الخروج مش هيضيّعه من الجهاز، بس الأفضل ترفعه الأول.'
              : 'هتخرج من حساب المالك على الجهاز ده.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تسجيل الخروج'),
          ),
        ],
      ),
    );
    if (ok == true) await store.signOut();
  }
}

class _KeyCap extends StatelessWidget {
  final String label;
  const _KeyCap(this.label);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: DortmunColors.fluentBorder(dark)),
      ),
      child: Text(
        label,
        textDirection: TextDirection.ltr,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// عنصر تنقل كثيف (~30px): مؤشر اختيار، hover، وقائمة كليك يمين
/// (تثبيت/إلغاء تثبيت، صفحة بداية).
class _SidebarItem extends StatefulWidget {
  final DesktopNavItem item;
  final bool selected;
  final bool collapsed;
  final bool pinned;
  final bool isStartup;
  final VoidCallback onTap;
  const _SidebarItem({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.pinned,
    required this.isStartup,
    required this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hover = false;

  Future<void> _contextMenu(Offset globalPos) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final prefs = DesktopPrefs.instance;
    final route = widget.item.route;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(globalPos, globalPos),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: 'open',
          height: 36,
          child: Row(
            children: [
              Icon(widget.item.icon, size: 17),
              const SizedBox(width: 9),
              Text('فتح ${widget.item.label}'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'pin',
          height: 36,
          child: Row(
            children: [
              Icon(
                widget.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                size: 17,
              ),
              const SizedBox(width: 9),
              Text(widget.pinned ? 'إلغاء التثبيت' : 'تثبيت في الأعلى'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'startup',
          height: 36,
          child: Row(
            children: [
              Icon(
                widget.isStartup ? Icons.home : Icons.home_outlined,
                size: 17,
              ),
              const SizedBox(width: 9),
              Text(
                widget.isStartup ? 'إلغاء صفحة البداية' : 'اجعلها صفحة البداية',
              ),
            ],
          ),
        ),
      ],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'open':
        widget.onTap();
      case 'pin':
        prefs.toggleFavorite(route);
        showSnack(
          context,
          widget.pinned
              ? 'اتشال التثبيت'
              : 'اتثبتت ${widget.item.label} في الأعلى',
        );
      case 'startup':
        prefs.setStartupRoute(widget.isStartup ? null : route);
        showSnack(
          context,
          widget.isStartup
              ? 'اتلغت صفحة البداية'
              : '${widget.item.label} هتبقى صفحة البداية',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = DortmunColors.accent(dark);
    final bg = widget.selected
        ? DortmunColors.selection(dark)
        : _hover
        ? DortmunColors.hoverOverlay(dark)
        : Colors.transparent;
    final content = GestureDetector(
      onSecondaryTapDown: (d) => _contextMenu(d.globalPosition),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(6),
          hoverColor: Colors.transparent,
          child: Container(
            height: widget.collapsed ? 36 : 30,
            margin: const EdgeInsets.symmetric(vertical: 0.5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisAlignment: widget.collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                if (!widget.collapsed) ...[
                  Container(
                    width: 3,
                    height: widget.selected ? 16 : 0,
                    margin: const EdgeInsetsDirectional.only(start: 4),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 7),
                ],
                Icon(
                  widget.selected ? item.activeIcon : item.icon,
                  size: 17,
                  color: widget.selected ? accent : item.color,
                ),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: widget.selected
                            ? FontWeight.w900
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.isStartup)
                    Tooltip(
                      message: 'صفحة البداية',
                      child: Icon(Icons.home, size: 13, color: accent),
                    ),
                  if (_hover || widget.pinned)
                    Tooltip(
                      message: widget.pinned ? 'إلغاء التثبيت' : 'تثبيت',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(5),
                        onTap: () =>
                            DesktopPrefs.instance.toggleFavorite(item.route),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            widget.pinned
                                ? Icons.push_pin
                                : Icons.push_pin_outlined,
                            size: 13,
                            color: widget.pinned
                                ? accent
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox(width: 21),
                  const SizedBox(width: 3),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return widget.collapsed
        ? Tooltip(message: item.label, child: content)
        : content;
  }
}

// ─────────────────── شريط الأوامر (Ribbon) العلوي ───────────────────

/// شريط أوامر مجمّع: مسار الصفحة (breadcrumb) + مجموعات إضافة/أدوات
/// بأزرار صغيرة معنونة + بحث Ctrl+K + تنبيهات/إعدادات.
class DesktopCommandBar extends StatelessWidget {
  final AppStore store;
  final String title;
  final String subtitle;
  final VoidCallback onSearch;
  final VoidCallback onQuickAdd;
  final VoidCallback onAlerts;
  final ValueChanged<String> onRoute;
  const DesktopCommandBar({
    super.key,
    required this.store,
    required this.title,
    required this.subtitle,
    required this.onSearch,
    required this.onQuickAdd,
    required this.onAlerts,
    required this.onRoute,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final labeled = w >= 1180; // أزرار الإضافة بعناوين
          final searchBox = w >= 980;
          return Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: DortmunColors.acrylic(dark),
              border: Border(
                bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
              ),
            ),
            child: Row(
              children: [
                // مسار الصفحة
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (subtitle.isNotEmpty) ...[
                          Flexible(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ),
                          Icon(Icons.chevron_left, size: 15, color: muted),
                        ],
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const _RibbonDivider(),
                // مجموعة الإضافة
                _groupLabel(context, 'إضافة'),
                _ribbonButton(
                  context,
                  icon: Icons.payments_outlined,
                  label: 'سلفة',
                  tooltip: 'تسجيل سلفة جديدة',
                  labeled: labeled,
                  onPressed: () => onRoute('advance-new'),
                ),
                _ribbonButton(
                  context,
                  icon: Icons.receipt_long_outlined,
                  label: 'مصروف',
                  tooltip: 'تسجيل مصروف جديد',
                  labeled: labeled,
                  onPressed: () => onRoute('expense-new'),
                ),
                _ribbonButton(
                  context,
                  icon: Icons.south_west,
                  label: 'وارد',
                  tooltip: 'تسجيل مقبوض وارد',
                  labeled: labeled,
                  onPressed: () => onRoute('incoming-new'),
                ),
                _ribbonButton(
                  context,
                  icon: Icons.person_add_alt_outlined,
                  label: 'عامل',
                  tooltip: 'إضافة عامل / نحات',
                  labeled: labeled,
                  onPressed: () => onRoute('worker-new'),
                ),
                _ribbonButton(
                  context,
                  icon: Icons.account_balance_outlined,
                  label: 'شيك',
                  tooltip: 'تسجيل شيك',
                  labeled: labeled,
                  onPressed: () => onRoute('check-new'),
                ),
                _ribbonButton(
                  context,
                  icon: Icons.add_circle_outline,
                  label: 'المزيد',
                  tooltip: 'إضافة سريعة (Ctrl+N)',
                  labeled: labeled,
                  onPressed: onQuickAdd,
                ),
                const _RibbonDivider(),
                // مجموعة الأدوات
                _ribbonButton(
                  context,
                  icon: Icons.table_chart_outlined,
                  label: 'تصدير',
                  tooltip: 'تصدير كل البيانات Excel (Ctrl+E)',
                  labeled: labeled,
                  onPressed: () => exportAllExcel(context, store),
                ),
                _ribbonButton(
                  context,
                  icon: store.syncStatus == SyncStatus.error
                      ? Icons.cloud_off_outlined
                      : store.pendingChanges > 0
                      ? Icons.cloud_upload_outlined
                      : Icons.sync,
                  label: 'مزامنة',
                  tooltip: store.pendingChanges > 0
                      ? 'المزامنة (Ctrl+R) — فيه ${store.number(store.pendingChanges)} تغيير لسه ما اترفعش'
                      : 'المزامنة (Ctrl+R) — البيانات على الخادم',
                  labeled: labeled,
                  badge: store.pendingChanges,
                  onPressed: () => syncNow(context, store),
                ),
                // بحث
                if (searchBox)
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          hoverColor: DortmunColors.hoverOverlay(dark),
                          onTap: onSearch,
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: dark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.white.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: DortmunColors.fluentBorder(dark),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.search, size: 16),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    'ابحث عن سجل أو أمر…',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                ),
                                const _KeyCap('Ctrl+K'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else ...[
                  const Spacer(),
                  IconButton(
                    tooltip: 'بحث وأوامر (Ctrl+K)',
                    icon: const Icon(Icons.search, size: 19),
                    onPressed: onSearch,
                  ),
                ],
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'التنبيهات والمتابعة',
                  icon: const Icon(
                    Icons.notifications_active_outlined,
                    size: 19,
                  ),
                  onPressed: onAlerts,
                ),
                IconButton(
                  tooltip: 'الإعدادات',
                  icon: const Icon(Icons.settings_outlined, size: 19),
                  onPressed: () => onRoute('settings'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _groupLabel(BuildContext context, String label) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w900,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _ribbonButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String tooltip,
    required bool labeled,
    required VoidCallback onPressed,
    int badge = 0,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final content = InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      hoverColor: DortmunColors.hoverOverlay(dark),
      child: Container(
        height: 34,
        padding: EdgeInsets.symmetric(horizontal: labeled ? 9 : 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Badge(
              isLabelVisible: badge > 0,
              label: Text(store.number(badge)),
              child: Icon(icon, size: 18),
            ),
            if (labeled) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Tooltip(message: tooltip, child: content);
  }
}

class _RibbonDivider extends StatelessWidget {
  const _RibbonDivider();
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: DortmunColors.fluentBorder(dark),
    );
  }
}

// ─────────────────── مساحة العمل بالتبويبات ───────────────────

/// تبويب في مساحة العمل. المثبتة (pinned) هي الأقسام الخمسة الرئيسية
/// ولا تُغلق؛ الباقي يُفتح ويُغلق بحرية مع الاحتفاظ بحالته.
class WorkspaceTab {
  final String route;
  final String label;
  final IconData icon;
  final Color color;
  final bool pinned;
  const WorkspaceTab({
    required this.route,
    required this.label,
    required this.icon,
    required this.color,
    this.pinned = false,
  });
}

/// شريط تبويبات مساحة العمل: نقر للتفعيل، × للإغلاق، نقر أوسط للإغلاق،
/// كليك يمين لقائمة (إغلاق / إغلاق الباقي / إغلاق الكل القابل للإغلاق).
class DesktopTabStrip extends StatelessWidget {
  final List<WorkspaceTab> tabs;
  final String activeRoute;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onClose;
  final ValueChanged<String> onCloseOthers;
  final VoidCallback onCloseAllClosable;
  const DesktopTabStrip({
    super.key,
    required this.tabs,
    required this.activeRoute,
    required this.onSelect,
    required this.onClose,
    required this.onCloseOthers,
    required this.onCloseAllClosable,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.03),
        border: Border(
          bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
        ),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: tabs.length,
        itemBuilder: (context, i) => _tab(context, tabs[i], dark),
      ),
    );
  }

  Widget _tab(BuildContext context, WorkspaceTab tab, bool dark) {
    final active = tab.route == activeRoute;
    final accent = DortmunColors.accent(dark);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 3, top: 5),
      child: Listener(
        onPointerDown: (event) {
          if (!tab.pinned && (event.buttons & kMiddleMouseButton) != 0) {
            onClose(tab.route);
          }
        },
        child: GestureDetector(
          onSecondaryTapDown: (d) => _menu(context, tab, d.globalPosition),
          child: InkWell(
            onTap: () => onSelect(tab.route),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
            hoverColor: DortmunColors.hoverOverlay(dark),
            child: Container(
              constraints: const BoxConstraints(minWidth: 104, maxWidth: 210),
              padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
              decoration: BoxDecoration(
                color: active
                    ? Theme.of(context).colorScheme.surface
                    : Colors.transparent,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(7),
                ),
                border: Border(
                  top: BorderSide(
                    color: active ? accent : Colors.transparent,
                    width: 2,
                  ),
                  left: BorderSide(
                    color: active
                        ? DortmunColors.fluentBorder(dark)
                        : Colors.transparent,
                  ),
                  right: BorderSide(
                    color: active
                        ? DortmunColors.fluentBorder(dark)
                        : Colors.transparent,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(tab.icon, size: 15, color: active ? accent : tab.color),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      tab.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
                  ),
                  if (tab.pinned)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(start: 6, end: 4),
                      child: Icon(Icons.push_pin, size: 11),
                    )
                  else
                    Tooltip(
                      message: 'إغلاق التبويب (Ctrl+W)',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => onClose(tab.route),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close, size: 14),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _menu(
    BuildContext context,
    WorkspaceTab tab,
    Offset globalPos,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(globalPos, globalPos),
        Offset.zero & overlay.size,
      ),
      items: [
        if (!tab.pinned)
          const PopupMenuItem(
            value: 'close',
            height: 36,
            child: Text('إغلاق التبويب'),
          ),
        const PopupMenuItem(
          value: 'others',
          height: 36,
          child: Text('إغلاق التبويبات الأخرى'),
        ),
        const PopupMenuItem(
          value: 'all',
          height: 36,
          child: Text('إغلاق كل القابلة للإغلاق'),
        ),
      ],
    );
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'close':
        onClose(tab.route);
      case 'others':
        onCloseOthers(tab.route);
      case 'all':
        onCloseAllClosable();
    }
  }
}

// ─────────────────────── شريط الحالة السفلي ───────────────────────

/// شريط حالة دائم: المزامنة والمعلّق وآخر مزامنة، إجماليات الأمناء
/// (فودافون/جيب)، أعداد السجلات، البريد، الكثافة/المظهر، والإصدار.
class DesktopStatusBar extends StatelessWidget {
  final AppStore store;
  final ValueChanged<String> onRoute;
  const DesktopStatusBar({
    super.key,
    required this.store,
    required this.onRoute,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final prefs = DesktopPrefs.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([store, prefs]),
      builder: (context, _) {
        final b = store.custodianBalances;
        final pending = store.pendingChanges;
        final (syncLabel, syncIcon, syncColor) = switch (store.syncStatus) {
          SyncStatus.connected when pending > 0 => (
            'بيترفع ${store.number(pending)} تغيير…',
            Icons.cloud_upload_outlined,
            DortmunColors.amberDark,
          ),
          SyncStatus.connected => (
            'متصل — البيانات على الخادم',
            Icons.cloud_done_outlined,
            DortmunColors.green,
          ),
          SyncStatus.syncing => (
            'جارٍ المزامنة…',
            Icons.sync,
            DortmunColors.blue,
          ),
          SyncStatus.offline => (
            pending > 0
                ? 'أوفلاين — ${store.number(pending)} تغيير مستني الرفع'
                : 'أوفلاين',
            Icons.cloud_off_outlined,
            DortmunColors.amberDark,
          ),
          SyncStatus.error => (
            pending > 0
                ? 'خطأ رفع — ${store.number(pending)} تغيير ما وصلش'
                : 'خطأ مزامنة',
            Icons.cloud_off_outlined,
            DortmunColors.rose,
          ),
          SyncStatus.localOnly => (
            'محلي فقط',
            Icons.phone_android,
            DortmunColors.slate,
          ),
        };
        final lastSync = store.lastPushAt.isNotEmpty
            ? store.lastPushAt
            : store.lastSyncAt;
        return Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: DortmunColors.acrylic(dark),
            border: Border(
              top: BorderSide(color: DortmunColors.fluentBorder(dark)),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              return Row(
                children: [
                  // المقاطع اليسرى قابلة للتمرير أفقياً عند ضيق النافذة
                  // بدل ما تفيض عن الشريط.
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _segment(
                            context,
                            icon: syncIcon,
                            iconColor: syncColor,
                            label: syncLabel,
                            tooltip: 'مركز المزامنة — مزامنة الآن Ctrl+R',
                            onTap: () => onRoute('sync'),
                          ),
                          if (lastSync.isNotEmpty && w >= 760)
                            _segment(
                              context,
                              icon: Icons.schedule_outlined,
                              label: 'آخر مزامنة $lastSync',
                            ),
                          const _StatusDivider(),
                          _segment(
                            context,
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'مع الأمناء ${store.money(b.totalBalance)}',
                            tooltip: 'حسابات الأمناء',
                            bold: true,
                            onTap: () => onRoute('custodians'),
                          ),
                          _segment(
                            context,
                            icon: Icons.phone_android,
                            iconColor: DortmunColors.amberDark,
                            label: 'فودافون ${store.money(b.totalVodafone)}',
                            onTap: () => onRoute('custodians'),
                          ),
                          _segment(
                            context,
                            icon: Icons.wallet_outlined,
                            iconColor: DortmunColors.green,
                            label: 'جيب ${store.money(b.totalPocket)}',
                            onTap: () => onRoute('custodians'),
                          ),
                          if (w >= 1150) ...[
                            const _StatusDivider(),
                            _segment(
                              context,
                              icon: Icons.engineering_outlined,
                              label:
                                  'عمال ${store.number(store.list('workers').length)}',
                              onTap: () => onRoute('workers'),
                            ),
                            _segment(
                              context,
                              icon: Icons.apartment_outlined,
                              label:
                                  'مشاريع ${store.number(store.list('projects').length)}',
                              onTap: () => onRoute('projects'),
                            ),
                            _segment(
                              context,
                              icon: Icons.payments_outlined,
                              label:
                                  'سلف ${store.number(store.list('advances').length)}',
                              onTap: () => onRoute('advances'),
                            ),
                            _segment(
                              context,
                              icon: Icons.account_balance_outlined,
                              label:
                                  'شيكات ${store.number(store.list('checks').length)}',
                              onTap: () => onRoute('checks'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (w >= 900 && (store.supabase.userEmail ?? '').isNotEmpty)
                    _segment(
                      context,
                      icon: Icons.mail_outline,
                      label: store.supabase.userEmail!,
                    ),
                  _segment(
                    context,
                    icon: prefs.compact
                        ? Icons.density_small_outlined
                        : Icons.density_medium_outlined,
                    label: prefs.compact ? 'مدمجة' : 'مريحة',
                    tooltip: 'تبديل كثافة العرض',
                    onTap: () => setDensity(store, !prefs.compact),
                  ),
                  _segment(
                    context,
                    icon: dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    label: dark ? 'فاتح' : 'داكن',
                    tooltip: 'تبديل المظهر',
                    onTap: () => toggleThemeMode(context, store),
                  ),
                  _segment(
                    context,
                    icon: Icons.info_outline,
                    label: 'v$kDesktopVersion',
                    tooltip: 'عن دورتمون',
                    onTap: () => onRoute('about'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _segment(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color? iconColor,
    String? tooltip,
    bool bold = false,
    VoidCallback? onTap,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final content = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      hoverColor: onTap == null
          ? Colors.transparent
          : DortmunColors.hoverOverlay(dark),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
    return tooltip == null
        ? content
        : Tooltip(message: tooltip, child: content);
  }
}

class _StatusDivider extends StatelessWidget {
  const _StatusDivider();
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 1,
      height: 16,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: DortmunColors.fluentBorder(dark),
    );
  }
}

// ───────────────────────── اختصارات لوحة المفاتيح ─────────────────────────

/// Ctrl+K لوحة الأوامر · Ctrl+N إضافة سريعة · Ctrl+E تصدير Excel ·
/// Ctrl+R/F5 مزامنة · Ctrl+1..5 التبويبات المثبتة ·
/// Ctrl+Tab / Ctrl+Shift+Tab التنقل بين تبويبات مساحة العمل ·
/// Ctrl+W إغلاق التبويب الحالي (غير المثبت).
/// تعمل حتى أثناء الكتابة في الحقول لأن هذه التركيبات لا تتعارض مع تحرير النص.
/// Esc يُعالج داخل الحوارات ولوحة الأوامر نفسها.
class ShellShortcuts extends StatelessWidget {
  final VoidCallback onPalette;
  final VoidCallback onQuickAdd;
  final VoidCallback onExport;
  final VoidCallback onSync;
  final ValueChanged<int> onTab;
  final ValueChanged<int>? onCycleTab;
  final VoidCallback? onCloseTab;
  final Widget child;
  const ShellShortcuts({
    super.key,
    required this.onPalette,
    required this.onQuickAdd,
    required this.onExport,
    required this.onSync,
    required this.onTab,
    this.onCycleTab,
    this.onCloseTab,
    required this.child,
  });

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.f5) {
      onSync();
      return KeyEventResult.handled;
    }
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final ctrl =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);
    if (!ctrl) return KeyEventResult.ignored;
    final shift =
        pressed.contains(LogicalKeyboardKey.shiftLeft) ||
        pressed.contains(LogicalKeyboardKey.shiftRight);
    switch (key) {
      case LogicalKeyboardKey.keyK:
        onPalette();
      case LogicalKeyboardKey.keyN:
        onQuickAdd();
      case LogicalKeyboardKey.keyE:
        onExport();
      case LogicalKeyboardKey.keyR:
        onSync();
      case LogicalKeyboardKey.keyW:
        if (onCloseTab == null) return KeyEventResult.ignored;
        onCloseTab!();
      case LogicalKeyboardKey.tab:
        if (onCycleTab == null) return KeyEventResult.ignored;
        onCycleTab!(shift ? -1 : 1);
      case LogicalKeyboardKey.digit1:
        onTab(0);
      case LogicalKeyboardKey.digit2:
        onTab(1);
      case LogicalKeyboardKey.digit3:
        onTab(2);
      case LogicalKeyboardKey.digit4:
        onTab(3);
      case LogicalKeyboardKey.digit5:
        onTab(4);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(autofocus: true, onKeyEvent: _onKey, child: child);
  }
}

// ───────────────────────── لوحة الأوامر Ctrl+K ─────────────────────────

class _PaletteEntry {
  final String section;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? shortcut;
  final void Function(BuildContext context) action;
  const _PaletteEntry({
    required this.section,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.shortcut,
    required this.action,
  });
}

/// تطبيع عربي بسيط للبحث: همزات وتاء مربوطة وألف مقصورة وتشكيل.
String _normalizeAr(String s) {
  var out = s.toLowerCase();
  const map = {
    'إ': 'ا',
    'أ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ة': 'ه',
    'ى': 'ي',
    'ؤ': 'و',
    'ئ': 'ي',
  };
  map.forEach((k, v) => out = out.replaceAll(k, v));
  out = out.replaceAll(RegExp(r'[ً-ٰٟ]'), '');
  return out.trim();
}

Future<void> showCommandPalette(
  BuildContext context, {
  required AppStore store,
  required ValueChanged<String> onRoute,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (dialogContext) =>
        _CommandPalette(store: store, outerContext: context, onRoute: onRoute),
  );
}

class _CommandPalette extends StatefulWidget {
  final AppStore store;
  final BuildContext outerContext;
  final ValueChanged<String> onRoute;
  const _CommandPalette({
    required this.store,
    required this.outerContext,
    required this.onRoute,
  });

  @override
  State<_CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<_CommandPalette> {
  String _query = '';
  int _selected = 0;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<_PaletteEntry> _entries() {
    final store = widget.store;
    final prefs = DesktopPrefs.instance;
    final q = _normalizeAr(_query);
    bool matches(String text) => q.isEmpty || _normalizeAr(text).contains(q);

    _PaletteEntry routeEntry(DesktopNavItem item, String section) =>
        _PaletteEntry(
          section: section,
          title: item.label,
          subtitle: item.group,
          icon: item.icon,
          color: item.color,
          action: (_) => widget.onRoute(item.route),
        );

    _PaletteEntry addEntry(
      String title,
      String route,
      IconData icon,
      Color color,
    ) => _PaletteEntry(
      section: 'إضافة',
      title: title,
      subtitle: 'يفتح نموذج الإدخال',
      icon: icon,
      color: color,
      action: (_) => widget.onRoute(route),
    );

    final actions = <_PaletteEntry>[
      addEntry(
        'سلفة جديدة',
        'advance-new',
        Icons.payments_outlined,
        DortmunColors.amberDark,
      ),
      addEntry(
        'مصروف جديد',
        'expense-new',
        Icons.receipt_long_outlined,
        DortmunColors.pink,
      ),
      addEntry(
        'مقبوض وارد جديد',
        'incoming-new',
        Icons.south_west,
        DortmunColors.green,
      ),
      addEntry(
        'عامل / نحات جديد',
        'worker-new',
        Icons.person_add_alt_outlined,
        DortmunColors.teal,
      ),
      addEntry(
        'شيك جديد',
        'check-new',
        Icons.account_balance_outlined,
        DortmunColors.blue,
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: 'إضافة سريعة',
        subtitle: 'سلفة، مصروف، مقبوض، حضور…',
        icon: Icons.add_circle_outline,
        color: DortmunColors.green,
        shortcut: 'Ctrl+N',
        action: (ctx) => showQuickAddSheet(ctx, store),
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: 'تصدير كل البيانات Excel',
        subtitle: 'ملف شامل بكل الشيتات',
        icon: Icons.table_chart_outlined,
        color: const Color(0xFF107C41),
        shortcut: 'Ctrl+E',
        action: (ctx) => exportAllExcel(ctx, store),
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: 'مزامنة الآن',
        subtitle: store.pendingChanges > 0
            ? 'رفع ${store.number(store.pendingChanges)} تغيير معلق'
            : 'جلب أحدث بيانات من الخادم',
        icon: Icons.sync,
        color: DortmunColors.blue,
        shortcut: 'Ctrl+R',
        action: (ctx) => syncNow(ctx, store),
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: 'تبديل المظهر فاتح/داكن',
        subtitle: 'المظهر الحالي: ${store.themeMode}',
        icon: Icons.contrast_outlined,
        color: DortmunColors.violet,
        action: (ctx) => toggleThemeMode(ctx, store),
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: prefs.compact ? 'كثافة مريحة' : 'كثافة مدمجة',
        subtitle: 'حجم عناصر الواجهة على سطح المكتب',
        icon: Icons.density_small_outlined,
        color: DortmunColors.teal,
        action: (_) => setDensity(store, !prefs.compact),
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: prefs.collapsed ? 'توسيع الشريط الجانبي' : 'طي الشريط الجانبي',
        subtitle: 'أيقونات فقط أو شريط كامل',
        icon: Icons.view_sidebar_outlined,
        color: DortmunColors.slate,
        action: (_) => prefs.setCollapsed(!prefs.collapsed),
      ),
    ];

    if (q.isEmpty) {
      final seen = <String>{};
      final out = <_PaletteEntry>[];
      for (final route in prefs.favorites) {
        if (route == 'search') continue;
        final item = navItemForRoute(route);
        if (item != null && seen.add(route)) {
          out.add(routeEntry(item, 'المثبتة'));
        }
      }
      for (final route in prefs.recents) {
        final item = navItemForRoute(route);
        if (item != null && seen.add(route)) {
          out.add(routeEntry(item, 'الأخيرة'));
        }
      }
      out.addAll(actions);
      for (final item in desktopNavItems) {
        if (item.route != 'search' && seen.add(item.route)) {
          out.add(routeEntry(item, 'كل الصفحات'));
        }
      }
      return out;
    }

    final out = <_PaletteEntry>[
      for (final a in actions)
        if (matches('${a.title} ${a.subtitle}')) a,
      for (final item in desktopNavItems)
        if (item.route != 'search' && matches('${item.label} ${item.group}'))
          routeEntry(item, 'الصفحات'),
    ];

    // بحث في السجلات — يفتح السجل في تبويب تفاصيل داخل مساحة العمل.
    void scan(
      String collection,
      String section,
      String Function(Rec) title,
      String Function(Rec) sub,
      IconData icon,
      Color color,
    ) {
      var added = 0;
      for (final r in store.list(collection)) {
        if (added >= 12) break;
        final t = title(r);
        final s = sub(r);
        if (matches('$t $s')) {
          added++;
          out.add(
            _PaletteEntry(
              section: section,
              title: t,
              subtitle: s,
              icon: icon,
              color: color,
              action: (_) =>
                  widget.onRoute('record:$collection:${intOf(r, 'id')}'),
            ),
          );
        }
      }
    }

    int? workerIdOf(Rec r) =>
        r['workerId'] is num ? (r['workerId'] as num).toInt() : null;
    scan(
      'workers',
      'العمال',
      (r) => strOf(r, 'name'),
      (r) => '${strOf(r, 'role')} · ${strOf(r, 'phone')}',
      Icons.engineering_outlined,
      DortmunColors.amberDark,
    );
    scan(
      'projects',
      'المشاريع',
      (r) => strOf(r, 'name'),
      (r) => strOf(r, 'notes'),
      Icons.apartment_outlined,
      DortmunColors.blue,
    );
    scan(
      'checks',
      'الشيكات',
      (r) => 'شيك ${strOf(r, 'number')}',
      (r) =>
          '${strOf(r, 'bank')} · ${strOf(r, 'status')} · ${store.money(numOf(r, 'amount'))}',
      Icons.account_balance_outlined,
      DortmunColors.blue,
    );
    scan(
      'advances',
      'السلف',
      (r) => 'سلفة ${store.workerName(workerIdOf(r))}',
      (r) =>
          '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))} · ${strOf(r, 'reason')}',
      Icons.payments_outlined,
      DortmunColors.amberDark,
    );
    scan(
      'expenses',
      'المصاريف',
      (r) => 'مصروف ${strOf(r, 'category')}',
      (r) =>
          '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))} · ${strOf(r, 'note')}',
      Icons.receipt_long_outlined,
      DortmunColors.pink,
    );
    scan(
      'incomingPayments',
      'المقبوضات',
      (r) => 'مقبوض من ${strOf(r, 'sourceName')}',
      (r) => '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))}',
      Icons.south_west,
      DortmunColors.green,
    );
    scan(
      'extracts',
      'المستخلصات',
      (r) => 'مستخلص ${strOf(r, 'number')}',
      (r) => store.projectName(intOf(r, 'projectId')),
      Icons.description_outlined,
      DortmunColors.blue,
    );
    scan(
      'deductions',
      'الخصومات',
      (r) => 'خصم ${store.workerName(workerIdOf(r))}',
      (r) =>
          '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))} · ${strOf(r, 'reason')}',
      Icons.remove_circle_outline,
      DortmunColors.rose,
    );
    return out;
  }

  void _activate(_PaletteEntry entry) {
    Navigator.pop(context);
    // التنفيذ بعد إغلاق الحوار وعلى سياق الشاشة الأصلية.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.outerContext.mounted) entry.action(widget.outerContext);
    });
  }

  void _move(int delta, int count) {
    if (count == 0) return;
    setState(() => _selected = (_selected + delta).clamp(0, count - 1));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final target = (_selected * 46.0).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if (target < _scroll.offset ||
          target > _scroll.offset + _scroll.position.viewportDimension - 80) {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries();
    if (_selected >= entries.length) {
      _selected = entries.isEmpty ? 0 : entries.length - 1;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);

    // صفوف مع عناوين أقسام.
    final rows = <Object>[];
    String? lastSection;
    for (final e in entries) {
      if (e.section != lastSection) {
        rows.add(e.section);
        lastSection = e.section;
      }
      rows.add(e);
    }

    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(20, 64, 20, 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: (size.height - 110).clamp(320.0, 580.0),
        ),
        child: Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }
            switch (event.logicalKey) {
              case LogicalKeyboardKey.arrowDown:
                _move(1, entries.length);
                return KeyEventResult.handled;
              case LogicalKeyboardKey.arrowUp:
                _move(-1, entries.length);
                return KeyEventResult.handled;
              case LogicalKeyboardKey.escape:
                Navigator.pop(context);
                return KeyEventResult.handled;
              default:
                return KeyEventResult.ignored;
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'ابحث عن سجل، صفحة، أو أمر…',
                    prefixIcon: Icon(Icons.search, size: 19),
                    suffixIcon: Padding(
                      padding: EdgeInsetsDirectional.only(end: 10),
                      child: _KeyCap('Esc'),
                    ),
                    suffixIconConstraints: BoxConstraints(
                      minWidth: 0,
                      minHeight: 0,
                    ),
                  ),
                  onChanged: (v) => setState(() {
                    _query = v;
                    _selected = 0;
                  }),
                  onSubmitted: (_) {
                    if (entries.isNotEmpty) _activate(entries[_selected]);
                  },
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: entries.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(28),
                        child: EmptyState(
                          'لا توجد نتائج مطابقة',
                          icon: Icons.search_off_outlined,
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        itemCount: rows.length,
                        itemBuilder: (context, i) {
                          final row = rows[i];
                          if (row is String) {
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                              child: Text(
                                row,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            );
                          }
                          final entry = row as _PaletteEntry;
                          final index = entries.indexOf(entry);
                          final selected = index == _selected;
                          return MouseRegion(
                            onEnter: (_) => setState(() => _selected = index),
                            cursor: SystemMouseCursors.click,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6),
                              hoverColor: Colors.transparent,
                              onTap: () => _activate(entry),
                              child: Container(
                                height: 44,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? DortmunColors.selection(dark)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      entry.icon,
                                      color: entry.color,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            entry.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: selected
                                                  ? FontWeight.w900
                                                  : FontWeight.w700,
                                            ),
                                          ),
                                          if (entry.subtitle.isNotEmpty)
                                            Text(
                                              entry.subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (entry.shortcut != null)
                                      _KeyCap(entry.shortcut!),
                                    if (selected) ...[
                                      const SizedBox(width: 7),
                                      const _KeyCap('Enter ↵'),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    const DortmunLogo(size: 20, radius: 5),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'الأسهم للتنقل · Enter للفتح · Esc للإغلاق · Ctrl+Tab بين التبويبات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      '${widget.store.number(entries.length)} نتيجة',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
