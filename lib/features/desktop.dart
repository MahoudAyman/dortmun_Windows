import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/excel_export.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/quick_add.dart';
import 'details.dart';

/// طبقة سطح المكتب (Windows 11 / Fluent) لدورتمون.
///
/// ملحوظة تكامل: الـ store الحالي لا يحتوي حقول density/startupPage/
/// pinnedRoutes، فكل تفضيلات سطح المكتب محفوظة محلياً هنا عبر
/// SharedPreferences (مفاتيح win_*) ولا تلمس بيانات المزامنة إطلاقاً.

const double kDesktopBreakpoint = 900;

/// إصدار واجهة ويندوز المعروض في «عن التطبيق» (pubspec/config عند الوالد).
const String kDesktopVersion = '2.2.0';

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

/// مسارات التبويبات الخمسة الرئيسية بالترتيب (Ctrl+1..5).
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
  bool compact = false;
  String? startupRoute;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      favorites = prefs.getStringList('win_favorites') ?? [];
      recents = prefs.getStringList('win_recents') ?? [];
      collapsed = prefs.getBool('win_collapsed') ?? false;
      compact = prefs.getString('density') == 'compact';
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
    compact = value;
    notifyListeners();
    _save();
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

/// الشعار الحقيقي من الأصول، مع بديل حرفي لو فشل تحميل الصورة.
class DortmunLogo extends StatelessWidget {
  final double size;
  final double radius;
  const DortmunLogo({super.key, this.size = 40, this.radius = 10});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: DortmunColors.amber.withValues(alpha: 0.35),
            blurRadius: size * 0.28,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/icon/app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) => Container(
            decoration: const BoxDecoration(
              gradient: DortmunColors.amberGradient,
            ),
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
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DortmunLogo(size: 96, radius: 24),
            const SizedBox(height: 16),
            Text(
              companyNameOf(store),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            const Text(
              'نظام الإدارة الهندسية والمالية — نسخة ويندوز',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                Chip(
                  avatar: const Icon(Icons.info_outline, size: 17),
                  label: Text('الإصدار $kDesktopVersion'),
                ),
                if (email.isNotEmpty)
                  Chip(
                    avatar: const Icon(Icons.mail_outline, size: 17),
                    label: Text(email),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'الحذف ممنوع من التطبيق نهائياً — الحذف من Supabase بس. '
              'كل جنيه متتبع بالأمين، وفودافون كاش منفصل عن كاش الجيب.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5),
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

// ───────────────────────── خلفية Mica ─────────────────────────

/// خلفية طبقات شفافة على طراز Mica في ويندوز 11.
class MicaBackground extends StatelessWidget {
  final Widget child;
  const MicaBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: DortmunColors.micaGradient(dark)),
      child: Stack(
        children: [
          Positioned(
            top: -160,
            left: -120,
            child: _blob(420, DortmunColors.blue, dark ? 0.20 : 0.13),
          ),
          Positioned(
            bottom: -200,
            right: -100,
            child: _blob(460, DortmunColors.amber, dark ? 0.13 : 0.10),
          ),
          Positioned(
            top: 240,
            right: -220,
            child: _blob(380, DortmunColors.sky, dark ? 0.10 : 0.08),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }

  Widget _blob(double size, Color color, double alpha) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            Colors.transparent,
          ],
        ),
      ),
    ),
  );
}

// ───────────────────────── الشريط الجانبي ─────────────────────────

/// شريط جانبي قابل للطي على طراز NavigationView في ويندوز 11.
/// في RTL يظهر في جهة البداية (اليمين) لأنه أول عنصر في الـ Row.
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
        return AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          width: collapsed ? 78 : 284,
          decoration: BoxDecoration(
            color: DortmunColors.acrylic(dark),
            border: BorderDirectional(
              end: BorderSide(color: DortmunColors.fluentBorder(dark)),
            ),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context, collapsed),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    collapsed ? 12 : 14,
                    2,
                    collapsed ? 12 : 14,
                    10,
                  ),
                  child: _searchButton(context, collapsed),
                ),
                Expanded(child: _navList(context, collapsed)),
                _footer(context, collapsed, dark),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, bool collapsed) {
    final prefs = DesktopPrefs.instance;
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
        child: Column(
          children: [
            Tooltip(
              message: companyNameOf(store),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onRoute('about'),
                child: const DortmunLogo(size: 46, radius: 13),
              ),
            ),
            const SizedBox(height: 6),
            IconButton(
              tooltip: 'توسيع الشريط الجانبي',
              icon: const Icon(Icons.keyboard_double_arrow_left),
              onPressed: () => prefs.setCollapsed(false),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 10),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onRoute('about'),
            child: const DortmunLogo(size: 54, radius: 15),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  companyNameOf(store),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  store.supabase.userEmail ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'طي الشريط الجانبي',
            icon: const Icon(Icons.keyboard_double_arrow_right),
            onPressed: () => prefs.setCollapsed(true),
          ),
        ],
      ),
    );
  }

  Widget _searchButton(BuildContext context, bool collapsed) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final child = InkWell(
      borderRadius: BorderRadius.circular(8),
      hoverColor: DortmunColors.hoverOverlay(dark),
      onTap: onSearch,
      child: Container(
        height: 38,
        padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
        decoration: BoxDecoration(
          color: dark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: DortmunColors.fluentBorder(dark)),
        ),
        child: collapsed
            ? const Icon(Icons.search, size: 20)
            : Row(
                children: [
                  const Icon(Icons.search, size: 19),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'ابحث أو نفّذ أمراً…',
                      style: TextStyle(
                        fontSize: 13,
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
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 10 : 12),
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
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _groupTitle(BuildContext context, String title, bool collapsed) {
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Divider(
          height: 1,
          color: DortmunColors.fluentBorder(
            Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 5),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11.5,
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
    final b = store.custodianBalances;
    final prefs = DesktopPrefs.instance;
    return Container(
      padding: EdgeInsets.fromLTRB(
        collapsed ? 10 : 14,
        10,
        collapsed ? 10 : 14,
        14,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: DortmunColors.fluentBorder(dark)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!collapsed) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                gradient: DortmunColors.navyGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'إجمالي اللي مع الأمناء',
                    style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5),
                  ),
                  Text(
                    store.money(b.totalBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(
                        Icons.phone_android,
                        size: 13,
                        color: Color(0xFFFBBF24),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'فودافون ${store.money(b.totalVodafone)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFDBEAFE),
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.wallet_outlined,
                        size: 13,
                        color: Color(0xFF7DD3FC),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'جيب ${store.money(b.totalPocket)}',
                        style: const TextStyle(
                          color: Color(0xFFDBEAFE),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SyncChip(store, onTap: () => onRoute('sync')),
            ),
            const SizedBox(height: 8),
          ],
          if (collapsed)
            Column(
              children: [
                _footerIcon(
                  context,
                  tooltip:
                      'مع الأمناء: ${store.money(b.totalBalance)} (فودافون ${store.money(b.totalVodafone)} · جيب ${store.money(b.totalPocket)})',
                  icon: Icons.account_balance_wallet_outlined,
                  onPressed: () => onRoute('custodians'),
                ),
                _footerIcon(
                  context,
                  tooltip: store.pendingChanges > 0
                      ? 'المزامنة — ${store.number(store.pendingChanges)} تغيير معلق'
                      : 'المزامنة — البيانات على الخادم',
                  icon: store.syncStatus == SyncStatus.error
                      ? Icons.cloud_off_outlined
                      : store.pendingChanges > 0
                      ? Icons.cloud_upload_outlined
                      : Icons.cloud_done_outlined,
                  badge: store.pendingChanges,
                  onPressed: () => onRoute('sync'),
                ),
                _footerIcon(
                  context,
                  tooltip: dark ? 'المظهر الفاتح' : 'المظهر الداكن',
                  icon: dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  onPressed: () => toggleThemeMode(context, store),
                ),
                _footerIcon(
                  context,
                  tooltip: prefs.compact ? 'كثافة مريحة' : 'كثافة مدمجة',
                  icon: prefs.compact
                      ? Icons.density_medium_outlined
                      : Icons.density_small_outlined,
                  onPressed: () => prefs.setCompact(!prefs.compact),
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
              ],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _footerIcon(
                  context,
                  tooltip: dark ? 'المظهر الفاتح' : 'المظهر الداكن',
                  icon: dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  onPressed: () => toggleThemeMode(context, store),
                ),
                _footerIcon(
                  context,
                  tooltip: prefs.compact ? 'كثافة مريحة' : 'كثافة مدمجة',
                  icon: prefs.compact
                      ? Icons.density_medium_outlined
                      : Icons.density_small_outlined,
                  onPressed: () => prefs.setCompact(!prefs.compact),
                ),
                _footerIcon(
                  context,
                  tooltip: 'عن دورتمون',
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
              ],
            ),
        ],
      ),
    );
  }

  Widget _footerIcon(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    int badge = 0,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: badge > 0,
        label: Text(store.number(badge)),
        child: Icon(icon, size: 21),
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: DortmunColors.fluentBorder(dark)),
      ),
      child: Text(
        label,
        textDirection: TextDirection.ltr,
        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// عنصر تنقل: مؤشر اختيار على طراز ويندوز 11، hover، وقائمة كليك يمين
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
          child: ListTile(
            dense: true,
            leading: Icon(widget.item.icon, size: 19),
            title: Text('فتح ${widget.item.label}'),
          ),
        ),
        PopupMenuItem(
          value: 'pin',
          child: ListTile(
            dense: true,
            leading: Icon(
              widget.pinned ? Icons.push_pin : Icons.push_pin_outlined,
              size: 19,
            ),
            title: Text(widget.pinned ? 'إلغاء التثبيت' : 'تثبيت في الأعلى'),
          ),
        ),
        PopupMenuItem(
          value: 'startup',
          child: ListTile(
            dense: true,
            leading: Icon(
              widget.isStartup ? Icons.home : Icons.home_outlined,
              size: 19,
            ),
            title: Text(
              widget.isStartup ? 'إلغاء صفحة البداية' : 'اجعلها صفحة البداية',
            ),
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
    final accent = dark ? DortmunColors.amber : DortmunColors.blueDeep;
    final bg = widget.selected
        ? accent.withValues(alpha: dark ? 0.20 : 0.12)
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
          borderRadius: BorderRadius.circular(8),
          hoverColor: Colors.transparent,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: widget.collapsed ? 46 : 42,
            margin: const EdgeInsets.symmetric(vertical: 1.5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: widget.selected
                  ? Border.all(color: accent.withValues(alpha: 0.35))
                  : null,
            ),
            child: Row(
              mainAxisAlignment: widget.collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                if (!widget.collapsed) ...[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 3.5,
                    height: widget.selected ? 20 : 0,
                    margin: const EdgeInsetsDirectional.only(start: 5),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Icon(
                  widget.selected ? item.activeIcon : item.icon,
                  size: 21,
                  color: widget.selected ? accent : item.color,
                ),
                if (!widget.collapsed) ...[
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: widget.selected
                            ? FontWeight.w900
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.isStartup)
                    Tooltip(
                      message: 'صفحة البداية',
                      child: Icon(Icons.home, size: 14, color: accent),
                    ),
                  if (_hover || widget.pinned)
                    Tooltip(
                      message: widget.pinned ? 'إلغاء التثبيت' : 'تثبيت',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () =>
                            DesktopPrefs.instance.toggleFavorite(item.route),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Icon(
                            widget.pinned
                                ? Icons.push_pin
                                : Icons.push_pin_outlined,
                            size: 15,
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
                    const SizedBox(width: 25),
                  const SizedBox(width: 4),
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

// ───────────────────────── شريط الأوامر العلوي ─────────────────────────

class DesktopCommandBar extends StatelessWidget {
  final AppStore store;
  final String title;
  final String subtitle;
  final VoidCallback onSearch;
  final VoidCallback onQuickAdd;
  final VoidCallback onAlerts;
  const DesktopCommandBar({
    super.key,
    required this.store,
    required this.title,
    required this.subtitle,
    required this.onSearch,
    required this.onQuickAdd,
    required this.onAlerts,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final medium = constraints.maxWidth >= 600;
          return Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: DortmunColors.acrylic(dark),
              border: Border(
                bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
              ),
            ),
            child: Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 250 : 170),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                if (!wide) ...[
                  const Spacer(),
                  IconButton(
                    tooltip: 'بحث وأوامر (Ctrl+K)',
                    icon: const Icon(Icons.search),
                    onPressed: onSearch,
                  ),
                ] else
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          hoverColor: DortmunColors.hoverOverlay(dark),
                          onTap: onSearch,
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            decoration: BoxDecoration(
                              color: dark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.white.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: DortmunColors.fluentBorder(dark),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.search, size: 19),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    'ابحث عن عامل، مشروع، شيك، أو نفّذ أمراً…',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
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
                  ),
                const SizedBox(width: 14),
                FilledButton.icon(
                  onPressed: onQuickAdd,
                  icon: const Icon(Icons.add, size: 19),
                  label: medium
                      ? const Text('إضافة سريعة')
                      : const SizedBox.shrink(),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'تصدير كل البيانات Excel (Ctrl+E)',
                  icon: const Icon(Icons.table_chart_outlined),
                  onPressed: () => exportAllExcel(context, store),
                ),
                IconButton(
                  tooltip: 'التنبيهات والمتابعة',
                  icon: const Icon(Icons.notifications_active_outlined),
                  onPressed: onAlerts,
                ),
                IconButton(
                  tooltip: store.pendingChanges > 0
                      ? 'المزامنة (Ctrl+R) — فيه ${store.number(store.pendingChanges)} تغيير لسه ما اترفعش'
                      : 'المزامنة (Ctrl+R) — البيانات على الخادم',
                  icon: Badge(
                    isLabelVisible: store.pendingChanges > 0,
                    label: Text(store.number(store.pendingChanges)),
                    child: Icon(
                      store.syncStatus == SyncStatus.error
                          ? Icons.cloud_off_outlined
                          : store.pendingChanges > 0
                          ? Icons.cloud_upload_outlined
                          : Icons.cloud_done_outlined,
                    ),
                  ),
                  onPressed: () => syncNow(context, store),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── اختصارات لوحة المفاتيح ─────────────────────────

/// Ctrl+K لوحة الأوامر · Ctrl+N إضافة سريعة · Ctrl+E تصدير Excel ·
/// Ctrl+R/F5 مزامنة · Ctrl+1..5 التبويبات. تعمل حتى أثناء الكتابة في
/// الحقول لأن هذه التركيبات لا تتعارض مع تحرير النص.
class ShellShortcuts extends StatelessWidget {
  final VoidCallback onPalette;
  final VoidCallback onQuickAdd;
  final VoidCallback onExport;
  final VoidCallback onSync;
  final ValueChanged<int> onTab;
  final Widget child;
  const ShellShortcuts({
    super.key,
    required this.onPalette,
    required this.onQuickAdd,
    required this.onExport,
    required this.onSync,
    required this.onTab,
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
    switch (key) {
      case LogicalKeyboardKey.keyK:
        onPalette();
      case LogicalKeyboardKey.keyN:
        onQuickAdd();
      case LogicalKeyboardKey.keyE:
        onExport();
      case LogicalKeyboardKey.keyR:
        onSync();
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

    final actions = <_PaletteEntry>[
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
        title: 'سلفة جديدة',
        subtitle: 'فتح نموذج سلفة',
        icon: Icons.payments_outlined,
        color: DortmunColors.amberDark,
        action: (_) => widget.onRoute('advance-new'),
      ),
      _PaletteEntry(
        section: 'إجراءات سريعة',
        title: 'مصروف جديد',
        subtitle: 'فتح نموذج مصروف',
        icon: Icons.receipt_long_outlined,
        color: DortmunColors.pink,
        action: (_) => widget.onRoute('expense-new'),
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
        action: (_) => prefs.setCompact(!prefs.compact),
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

    // بحث في السجلات — نفس منطق البحث الشامل.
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
              action: (ctx) => openRecordDetail(ctx, store, collection, r),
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
      final target = (_selected * 58.0).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if (target < _scroll.offset ||
          target > _scroll.offset + _scroll.position.viewportDimension - 90) {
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
      insetPadding: const EdgeInsets.fromLTRB(20, 72, 20, 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 660,
          maxHeight: (size.height - 130).clamp(320.0, 600.0),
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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'ابحث عن سجل، صفحة، أو أمر…',
                    prefixIcon: Icon(Icons.search),
                    suffixIcon: Padding(
                      padding: EdgeInsetsDirectional.only(end: 12),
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
                        padding: EdgeInsets.all(36),
                        child: EmptyState(
                          'لا توجد نتائج مطابقة',
                          icon: Icons.search_off_outlined,
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        itemCount: rows.length,
                        itemBuilder: (context, i) {
                          final row = rows[i];
                          if (row is String) {
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(10, 12, 10, 5),
                              child: Text(
                                row,
                                style: TextStyle(
                                  fontSize: 11.5,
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
                              borderRadius: BorderRadius.circular(8),
                              hoverColor: Colors.transparent,
                              onTap: () => _activate(entry),
                              child: Container(
                                height: 54,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? (dark
                                            ? DortmunColors.amber.withValues(
                                                alpha: 0.18,
                                              )
                                            : DortmunColors.blue.withValues(
                                                alpha: 0.10,
                                              ))
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: selected
                                      ? Border.all(
                                          color:
                                              (dark
                                                      ? DortmunColors.amber
                                                      : DortmunColors.blue)
                                                  .withValues(alpha: 0.4),
                                        )
                                      : null,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: entry.color.withValues(
                                          alpha: 0.13,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        entry.icon,
                                        color: entry.color,
                                        size: 19,
                                      ),
                                    ),
                                    const SizedBox(width: 11),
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
                                              fontSize: 14,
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
                                                fontSize: 11.5,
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
                                      const SizedBox(width: 8),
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
                  horizontal: 16,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    const DortmunLogo(size: 22, radius: 6),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'الأسهم للتنقل · Enter للفتح · Esc للإغلاق',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      '${widget.store.number(entries.length)} نتيجة',
                      style: TextStyle(
                        fontSize: 11.5,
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
