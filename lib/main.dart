import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';

import 'core/config.dart';
import 'core/excel_export.dart';
import 'core/models.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'features/alerts.dart';
import 'features/attendance.dart';
import 'features/daily_ops.dart';
import 'features/dashboard.dart';
import 'features/day_report.dart';
import 'features/desktop.dart';
import 'features/details.dart';
import 'features/excel_page.dart';
import 'features/misc_pages.dart';
import 'features/settlements_extracts.dart';
import 'features/specs.dart';
import 'features/zaki.dart';
import 'widgets/common.dart';
import 'widgets/quick_add.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await DesktopPrefs.instance.load();
  await store.init();
  runApp(DortmunApp(store: store));
}

class DortmunApp extends StatelessWidget {
  final AppStore store;
  const DortmunApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([store, DesktopPrefs.instance]),
      builder: (context, _) {
        // إعداد الكثافة واحد: لو اتغيّر من صفحة الإعدادات (store.density)
        // نزامن تفضيلات سطح المكتب عشان الثيم يتحدث فوراً.
        final prefs = DesktopPrefs.instance;
        final storeCompact = store.density == 'compact';
        if (prefs.compact != storeCompact) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (DesktopPrefs.instance.compact != storeCompact) {
              DesktopPrefs.instance.setCompact(storeCompact);
            }
          });
        }
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: dortmunTheme(Brightness.light, compact: prefs.compact),
          darkTheme: dortmunTheme(Brightness.dark, compact: prefs.compact),
          themeMode: switch (store.themeMode) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          home: store.supabase.signedIn
              ? HomeShell(store: store)
              : LoginPage(store: store),
        );
      },
    );
  }
}

/// دخول المالك: بطاقة مدمجة في المنتصف على خلفية كحلية هادئة.
class LoginPage extends StatefulWidget {
  final AppStore store;
  const LoginPage({super.key, required this.store});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController(text: AppConfig.ownerEmail);
  final _password = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: DortmunColors.navyGradient),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const DortmunLogo(size: 76, radius: 18),
                const SizedBox(height: 14),
                const Text(
                  'شركة دورتمون للمقاولات',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'نظام الإدارة الهندسية والمالية — نسخة ويندوز',
                  style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
                ),
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'دخول المالك',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'البريد الإلكتروني',
                              prefixIcon: Icon(Icons.mail_outline, size: 19),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _password,
                            obscureText: !_showPassword,
                            decoration: InputDecoration(
                              labelText: 'كلمة السر',
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                size: 19,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 19,
                                ),
                                onPressed: () => setState(
                                  () => _showPassword = !_showPassword,
                                ),
                              ),
                            ),
                            onSubmitted: (_) => _submit(),
                          ),
                          if (store.authError != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              store.authError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: store.authBusy ? null : _submit,
                            icon: store.authBusy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.login_outlined, size: 18),
                            label: const Text('تسجيل الدخول'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'نفس حساب المالك على الموقع والخادم. كلمة السر لا تُحفظ في التطبيق، والحذف ممنوع من التطبيق نهائياً.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () => showAboutDortmun(context, store),
                  icon: const Icon(
                    Icons.info_outline,
                    color: Color(0xFFCBD5E1),
                    size: 16,
                  ),
                  label: const Text(
                    'عن دورتمون — الإصدار $kDesktopVersion',
                    style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    await widget.store.signIn(_email.text, _password.text);
  }
}

/// هيكل التطبيق: على سطح المكتب مساحة عمل بتبويبات (الأقسام الخمسة
/// الرئيسية مثبتة، وباقي الصفحات والسجلات تُفتح كتبويبات قابلة للإغلاق
/// مع الاحتفاظ بحالتها)، وعلى النافذة الضيقة هيكل موبايل احتياطي.
class HomeShell extends StatefulWidget {
  final AppStore store;
  const HomeShell({super.key, required this.store});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// تبويب الهيكل الضيق (موبايل/نافذة صغيرة).
  int _tab = 0;

  /// تبويبات مساحة عمل سطح المكتب.
  final List<WorkspaceTab> _tabs = [
    for (final route in desktopTabRoutes)
      WorkspaceTab(
        route: route,
        label: navItemForRoute(route)!.label,
        icon: navItemForRoute(route)!.icon,
        color: navItemForRoute(route)!.color,
        pinned: true,
      ),
  ];
  String _activeRoute = 'dashboard';

  /// صفحات التبويبات مبنية مرة واحدة ومحتفظ بحالتها (IndexedStack).
  final Map<String, Widget> _tabPages = {};

  static const _channel = MethodChannel('dortmun/shortcuts');

  bool get _isDesktop => MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openRoute' && call.arguments is String) {
        _openRoute(call.arguments as String);
      }
    });
    _channel
        .invokeMethod<String>('getInitialRoute')
        .then((route) {
          if (route != null && route.isNotEmpty && mounted) _openRoute(route);
        })
        .catchError((_) => null);
    // صفحة البداية المحفوظة محلياً (كليك يمين على أي عنصر في الشريط الجانبي).
    final startup = DesktopPrefs.instance.startupRoute;
    if (startup != null && startup != 'dashboard') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRoute(startup, recordRecent: false);
      });
    }
    widget.store.notifications.scheduleDailyReminder(
      enabled: widget.store.notifDailyReminder,
      hour: widget.store.notifReminderHour,
    );
  }

  // ─────────────────────── التنقل والتبويبات ───────────────────────

  void _selectPinned(int i) {
    setState(() {
      _tab = i;
      _activeRoute = desktopTabRoutes[i];
    });
    DesktopPrefs.instance.recordRecent(desktopTabRoutes[i]);
  }

  void _openPalette() =>
      showCommandPalette(context, store: widget.store, onRoute: _openRoute);

  static const _formRoutes = {
    'advance-new',
    'expense-new',
    'incoming-new',
    'worker-new',
    'check-new',
  };

  void _openRoute(String route, {bool recordRecent = true}) {
    final store = widget.store;
    if (route == 'about') {
      showAboutDortmun(context, store);
      return;
    }
    // نماذج الإضافة: حوار مدمج على سطح المكتب، صفحة على الضيق.
    if (_formRoutes.contains(route)) {
      final spec = switch (route) {
        'advance-new' => advancesSpec(),
        'expense-new' => expensesSpec(),
        'incoming-new' => incomingSpec(),
        'worker-new' => workersSpec(),
        _ => checksSpec(),
      };
      openEntityForm(context, store, spec);
      return;
    }
    if (route == 'attendance') route = 'daily-ops';
    // على سطح المكتب البحث الشامل هو لوحة الأوامر Ctrl+K.
    if (route == 'search' && _isDesktop) {
      _openPalette();
      return;
    }
    if (recordRecent) DesktopPrefs.instance.recordRecent(route);

    if (_isDesktop) {
      _openTab(route);
      return;
    }
    // هيكل ضيق: التبويبات الرئيسية أو صفحة مدفوعة.
    final pinnedIndex = desktopTabRoutes.indexOf(route);
    if (pinnedIndex >= 0) {
      setState(() {
        _tab = pinnedIndex;
        _activeRoute = route;
      });
      return;
    }
    final page = _pageForRoute(route, embedded: false);
    if (page != null) {
      setState(() => _activeRoute = route);
      Navigator.push(context, MaterialPageRoute(builder: (_) => page)).then((
        _,
      ) {
        if (mounted) {
          setState(() => _activeRoute = desktopTabRoutes[_tab]);
        }
      });
    }
  }

  void _openTab(String route) {
    final existing = _tabs.indexWhere((t) => t.route == route);
    setState(() {
      if (existing < 0) {
        _tabs.add(_tabForRoute(route));
      }
      _activeRoute = route;
      final pinnedIndex = desktopTabRoutes.indexOf(route);
      if (pinnedIndex >= 0) _tab = pinnedIndex;
    });
  }

  WorkspaceTab _tabForRoute(String route) {
    final item = navItemForRoute(route);
    if (item != null) {
      return WorkspaceTab(
        route: route,
        label: item.label,
        icon: item.icon,
        color: item.color,
      );
    }
    if (route.startsWith('record:')) {
      final parts = route.split(':');
      final collection = parts.length > 1 ? parts[1] : '';
      final id = parts.length > 2 ? int.tryParse(parts[2]) : null;
      final record = widget.store.byId(collection, id);
      final spec = specForCollection(collection);
      final label = record != null && spec != null
          ? spec.tileTitle(widget.store, record)
          : 'تفاصيل سجل';
      return WorkspaceTab(
        route: route,
        label: label,
        icon: spec?.icon ?? Icons.description_outlined,
        color: DortmunColors.blue,
      );
    }
    if (route.startsWith('custodian-detail:')) {
      final id = route.substring('custodian-detail:'.length);
      return WorkspaceTab(
        route: route,
        label: custodianLabel(id),
        icon: Icons.account_balance_wallet_outlined,
        color: DortmunColors.violet,
      );
    }
    return WorkspaceTab(
      route: route,
      label: route,
      icon: Icons.tab_outlined,
      color: DortmunColors.slate,
    );
  }

  void _closeTab(String route) {
    final index = _tabs.indexWhere((t) => t.route == route);
    if (index < 0 || _tabs[index].pinned) return;
    setState(() {
      _tabs.removeAt(index);
      _tabPages.remove(route);
      if (_activeRoute == route) {
        final next = _tabs[(index - 1).clamp(0, _tabs.length - 1)];
        _activeRoute = next.route;
        final pinnedIndex = desktopTabRoutes.indexOf(next.route);
        if (pinnedIndex >= 0) _tab = pinnedIndex;
      }
    });
  }

  void _closeOtherTabs(String keepRoute) {
    setState(() {
      _tabs.removeWhere((t) {
        final remove = !t.pinned && t.route != keepRoute;
        if (remove) _tabPages.remove(t.route);
        return remove;
      });
      _activeRoute = keepRoute;
    });
  }

  void _closeAllClosableTabs() {
    setState(() {
      _tabs.removeWhere((t) {
        if (!t.pinned) _tabPages.remove(t.route);
        return !t.pinned;
      });
      if (!desktopTabRoutes.contains(_activeRoute)) {
        _activeRoute = 'dashboard';
        _tab = 0;
      }
    });
  }

  void _cycleTab(int direction) {
    if (_tabs.length < 2) return;
    final index = _tabs.indexWhere((t) => t.route == _activeRoute);
    final next = _tabs[(index + direction) % _tabs.length];
    setState(() {
      _activeRoute = next.route;
      final pinnedIndex = desktopTabRoutes.indexOf(next.route);
      if (pinnedIndex >= 0) _tab = pinnedIndex;
    });
  }

  void _closeActiveTab() => _closeTab(_activeRoute);

  /// صفحة مسار ما. [embedded] داخل تبويب: القوائم بدون Scaffold/AppBar.
  Widget? _pageForRoute(String route, {required bool embedded}) {
    final store = widget.store;
    void openRecord(String collection, Rec record) =>
        _openRoute('record:$collection:${intOf(record, 'id')}');
    AdaptiveEntityListPage listPage(spec) => AdaptiveEntityListPage(
      store: store,
      spec: spec,
      embedded: embedded,
      onOpenRecord: embedded ? openRecord : null,
    );
    switch (route) {
      case 'dashboard':
        return DashboardPage(store: store, openRoute: _openRoute);
      case 'daily-ops':
        return DailyOpsPage(store: store);
      case 'custodians':
        return CustodiansPage(store: store);
      case 'excel':
        return LiveExcelPage(store: store);
      case 'zaki':
        return ZakiPage(store: store);
      case 'workers':
        return listPage(workersSpec());
      case 'projects':
        return listPage(projectsSpec());
      case 'bulk':
        return BulkPage(store: store);
      case 'advances':
        return listPage(advancesSpec());
      case 'checks':
        return listPage(checksSpec());
      case 'expenses':
        return listPage(expensesSpec());
      case 'incoming':
        return listPage(incomingSpec());
      case 'extracts':
        return ExtractsPage(store: store);
      case 'extras':
        return listPage(extrasSpec());
      case 'deductions':
        return listPage(deductionsSpec());
      case 'settlements':
        return SettlementsPage(store: store);
      case 'reports':
        return ReportsPage(store: store);
      case 'ledger':
        return LedgerPage(store: store);
      case 'daily':
      case 'day-report':
        return DayReportPage(store: store);
      case 'alerts':
        return AlertsPage(store: store);
      case 'sync':
        return SyncCenterPage(store: store);
      case 'notifications':
        return NotificationsPage(store: store);
      case 'settings':
        return SettingsPage(store: store);
      case 'search':
        return GlobalSearchPage(store: store);
    }
    if (route.startsWith('record:')) {
      final parts = route.split(':');
      if (parts.length == 3) {
        final collection = parts[1];
        final id = int.tryParse(parts[2]);
        if (id != null) {
          return switch (collection) {
            'workers' => WorkerDetailPage(store: store, workerId: id),
            'projects' => ProjectDetailPage(store: store, projectId: id),
            'checks' => CheckDetailPage(store: store, checkId: id),
            _ => RecordDetailPage(
              store: store,
              collection: collection,
              recordId: id,
            ),
          };
        }
      }
    }
    if (route.startsWith('custodian-detail:')) {
      return CustodianDetailPage(
        store: store,
        custodianId: route.substring('custodian-detail:'.length),
      );
    }
    return null;
  }

  Widget _tabPage(String route) {
    return _tabPages.putIfAbsent(
      route,
      () => KeyedSubtree(
        key: ValueKey('tab-$route'),
        child: _pageForRoute(route, embedded: true) ?? const SizedBox.shrink(),
      ),
    );
  }

  /// المسار المظلّل في الشريط الجانبي (تبويب سجل يظلّل قسمه).
  String get _sidebarRoute {
    if (_activeRoute.startsWith('custodian-detail:')) return 'custodians';
    if (_activeRoute.startsWith('record:')) {
      final collection = _activeRoute.split(':').elementAtOrNull(1);
      return switch (collection) {
        'workers' => 'workers',
        'projects' => 'projects',
        'checks' => 'checks',
        'advances' => 'advances',
        'expenses' => 'expenses',
        'incomingPayments' => 'incoming',
        'deductions' => 'deductions',
        'extras' => 'extras',
        'extracts' => 'extracts',
        'custodianTransfers' => 'custodians',
        _ => _activeRoute,
      };
    }
    return _activeRoute;
  }

  (String, String) get _breadcrumb {
    final tab = _tabs.where((t) => t.route == _activeRoute).firstOrNull;
    final item = navItemForRoute(_activeRoute);
    if (item != null) return (item.label, item.group);
    if (_activeRoute.startsWith('record:')) {
      final collection = _activeRoute.split(':').elementAtOrNull(1) ?? '';
      final spec = specForCollection(collection);
      return (tab?.label ?? 'تفاصيل', spec?.title ?? 'سجلات');
    }
    if (_activeRoute.startsWith('custodian-detail:')) {
      return (tab?.label ?? 'أمين', 'الأمناء');
    }
    return (tab?.label ?? 'دورتمون', companyNameOf(widget.store));
  }

  static const _phoneTabs = [
    (Icons.dashboard_outlined, Icons.dashboard, 'اللوحة'),
    (Icons.how_to_reg_outlined, Icons.how_to_reg, 'تشغيل اليوم'),
    (
      Icons.account_balance_wallet_outlined,
      Icons.account_balance_wallet,
      'الأمناء',
    ),
    (Icons.table_chart_outlined, Icons.table_chart, 'إكسيل'),
    (Icons.smart_toy_outlined, Icons.smart_toy, 'زكي'),
  ];

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final shell = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= kDesktopBreakpoint) {
          return _desktopShell(context);
        }
        return _phoneShell(context);
      },
    );
    return ShellShortcuts(
      onPalette: _openPalette,
      onQuickAdd: () => showQuickAddSheet(context, store),
      onExport: () => exportAllExcel(context, store),
      onSync: () => syncNow(context, store),
      onTab: _selectPinned,
      onCycleTab: _cycleTab,
      onCloseTab: _closeActiveTab,
      child: shell,
    );
  }

  /// هيكل سطح المكتب: شريط جانبي كثيف + Ribbon + تبويبات + محتوى + شريط حالة.
  Widget _desktopShell(BuildContext context) {
    final store = widget.store;
    final (title, group) = _breadcrumb;
    final activeIndex = _tabs
        .indexWhere((t) => t.route == _activeRoute)
        .clamp(0, _tabs.length - 1);
    return Scaffold(
      body: MicaBackground(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopSidebar(
              store: store,
              activeRoute: _sidebarRoute,
              onRoute: _openRoute,
              onSearch: _openPalette,
            ),
            Expanded(
              child: Column(
                children: [
                  DesktopCommandBar(
                    store: store,
                    title: title,
                    subtitle: group,
                    onSearch: _openPalette,
                    onQuickAdd: () => showQuickAddSheet(context, store),
                    onAlerts: () => _openRoute('alerts'),
                    onRoute: _openRoute,
                  ),
                  DesktopTabStrip(
                    tabs: _tabs,
                    activeRoute: _activeRoute,
                    onSelect: (route) => setState(() {
                      _activeRoute = route;
                      final pinnedIndex = desktopTabRoutes.indexOf(route);
                      if (pinnedIndex >= 0) _tab = pinnedIndex;
                    }),
                    onClose: _closeTab,
                    onCloseOthers: _closeOtherTabs,
                    onCloseAllClosable: _closeAllClosableTabs,
                  ),
                  AnimatedBuilder(
                    animation: store,
                    builder: (context, _) =>
                        (store.pendingChanges > 0 ||
                            store.syncStatus == SyncStatus.error)
                        ? _syncBanner(context)
                        : const SizedBox.shrink(),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: activeIndex,
                      children: [for (final tab in _tabs) _tabPage(tab.route)],
                    ),
                  ),
                  DesktopStatusBar(store: store, onRoute: _openRoute),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// هيكل النافذة الضيقة الاحتياطي (أقل من 900px) — لا يظهر على سطح المكتب.
  Widget _phoneShell(BuildContext context) {
    final store = widget.store;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pages = [
      DashboardPage(store: store, openRoute: _openRoute),
      DailyOpsPage(store: store),
      CustodiansPage(store: store),
      LiveExcelPage(store: store),
      ZakiPage(store: store),
    ];
    return Scaffold(
      extendBody: true,
      drawer: _drawer(context),
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DortmunLogo(size: 34, radius: 9),
            SizedBox(width: 9),
            Text('دورتمون'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'بحث شامل',
            icon: const Icon(Icons.search),
            onPressed: () => _openRoute('search'),
          ),
          IconButton(
            tooltip: 'تصدير كل البيانات Excel',
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: () async {
              await shareXlsx(buildFullWorkbook(store), fullWorkbookFilename());
            },
          ),
          IconButton(
            tooltip: 'الإشعارات',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => _openRoute('notifications'),
          ),
          AnimatedBuilder(
            animation: store,
            builder: (context, _) => IconButton(
              tooltip: store.pendingChanges > 0
                  ? 'المزامنة — فيه ${store.number(store.pendingChanges)} تغيير لسه ما اترفعش'
                  : 'المزامنة — البيانات على الخادم',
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
              onPressed: () => _openRoute('sync'),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) => Column(
          children: [
            if (store.pendingChanges > 0 ||
                store.syncStatus == SyncStatus.error)
              _syncBanner(context),
            Expanded(
              child: IndexedStack(index: _tab, children: pages),
            ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          heroTag: 'quick-add',
          onPressed: () => showQuickAddSheet(context, store),
          icon: const Icon(Icons.add),
          label: const Text(
            'إضافة سريعة',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: dark
                  ? [const Color(0xFF16264A), const Color(0xFF0B1226)]
                  : [DortmunColors.navy2, DortmunColors.navy],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Row(
            children: [
              for (var i = 0; i < _phoneTabs.length; i++)
                Expanded(child: _phoneNavItem(i)),
            ],
          ),
        ),
      ),
    );
  }

  /// شريط بيبان بس لما فيه بيانات لسه ما وصلتش الخادم أو خطأ رفع —
  /// عشان محمود يشوف بعينه البيانات وهي طالعة أو واقفة ليه.
  Widget _syncBanner(BuildContext context) {
    final store = widget.store;
    final isError = store.syncStatus == SyncStatus.error;
    final color = isError ? DortmunColors.rose : DortmunColors.amberDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border(bottom: BorderSide(color: color.withValues(alpha: 0.4))),
      ),
      child: Row(
        children: [
          Icon(
            store.syncStatus == SyncStatus.syncing
                ? Icons.sync
                : Icons.cloud_upload_outlined,
            color: color,
            size: 17,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isError && store.lastSyncError != null
                  ? store.lastSyncError!
                  : store.syncStatus == SyncStatus.syncing
                  ? 'جارٍ رفع ${store.number(store.pendingChanges)} تغيير للخادم…'
                  : 'فيه ${store.number(store.pendingChanges)} تغيير لسه ما وصلش الخادم — هيترفع تلقائياً',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              final ok = await store.retryPushNow();
              if (context.mounted) {
                showSnack(
                  context,
                  ok
                      ? 'اترفعت البيانات للخادم ✓'
                      : 'لسه ما اترفعتش — شوف مركز المزامنة',
                );
              }
            },
            child: const Text(
              'ارفع دلوقتي',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _phoneNavItem(int i) {
    final selected = _tab == i;
    final (icon, activeIcon, label) = _phoneTabs[i];
    return InkWell(
      onTap: () => _selectPinned(i),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: selected ? DortmunColors.amber : null,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? activeIcon : icon,
              color: selected ? DortmunColors.navy : const Color(0xFFCBD5E1),
              size: 21,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: selected ? DortmunColors.navy : const Color(0xFFCBD5E1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawer(BuildContext context) {
    final store = widget.store;
    final b = store.custodianBalances;
    Widget item(String route, String label, IconData icon, Color color) {
      return ListTile(
        leading: Icon(icon, color: color, size: 20),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        trailing: const Icon(Icons.chevron_left, size: 18),
        onTap: () {
          Navigator.pop(context);
          _openRoute(route);
        },
      );
    }

    Widget groupTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w900,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return Drawer(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 44, 16, 16),
              decoration: const BoxDecoration(
                gradient: DortmunColors.navyGradient,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const DortmunLogo(size: 48, radius: 13),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strOf(store.settings, 'companyName').isEmpty
                                  ? 'دورتمون للمقاولات'
                                  : strOf(store.settings, 'companyName'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              store.supabase.userEmail ?? '',
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'إجمالي اللي مع الأمناء',
                              style: TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 11.5,
                              ),
                            ),
                            Text(
                              store.money(b.totalBalance),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'فودافون ${store.money(b.totalVodafone)} · جيب ${store.money(b.totalPocket)}',
                              style: const TextStyle(
                                color: Color(0xFFDBEAFE),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SyncChip(store, onDark: true),
                    ],
                  ),
                ],
              ),
            ),
            groupTitle('التشغيل اليومي'),
            item(
              'daily-ops',
              'تشغيل اليوم',
              Icons.how_to_reg_outlined,
              DortmunColors.green,
            ),
            item(
              'bulk',
              'إضافة جماعية',
              Icons.groups_outlined,
              DortmunColors.teal,
            ),
            item(
              'workers',
              'العمال والنحاتية',
              Icons.engineering_outlined,
              DortmunColors.amberDark,
            ),
            item(
              'projects',
              'المشاريع',
              Icons.apartment_outlined,
              DortmunColors.blue,
            ),
            item(
              'daily',
              'كشف اليوم بالتفصيل',
              Icons.today_outlined,
              DortmunColors.rose,
            ),
            item(
              'alerts',
              'التنبيهات والمتابعة',
              Icons.notifications_active_outlined,
              DortmunColors.amberDark,
            ),
            groupTitle('الفلوس والحسابات'),
            item(
              'custodians',
              'حسابات الأمناء',
              Icons.account_balance_wallet_outlined,
              DortmunColors.violet,
            ),
            item(
              'advances',
              'السلف',
              Icons.payments_outlined,
              DortmunColors.amberDark,
            ),
            item(
              'deductions',
              'الخصومات والجزاءات',
              Icons.remove_circle_outline,
              DortmunColors.rose,
            ),
            item(
              'settlements',
              'قبض يوم ١٥ والتسويات',
              Icons.event_available_outlined,
              DortmunColors.green,
            ),
            item(
              'checks',
              'الشيكات',
              Icons.account_balance_outlined,
              DortmunColors.blue,
            ),
            item(
              'incoming',
              'المقبوضات الواردة',
              Icons.south_west,
              DortmunColors.green,
            ),
            item(
              'expenses',
              'المصاريف',
              Icons.receipt_long_outlined,
              DortmunColors.pink,
            ),
            item(
              'extracts',
              'المستخلصات',
              Icons.description_outlined,
              DortmunColors.blue,
            ),
            item(
              'extras',
              'الإضافي والناش',
              Icons.add_task_outlined,
              DortmunColors.teal,
            ),
            item(
              'ledger',
              'حسابي الشامل والخزنة',
              Icons.account_balance,
              DortmunColors.violet,
            ),
            groupTitle('تقارير وذكاء'),
            item(
              'excel',
              'إكسيل مباشر',
              Icons.table_chart_outlined,
              const Color(0xFF107C41),
            ),
            item(
              'reports',
              'التقارير',
              Icons.bar_chart_outlined,
              DortmunColors.blue,
            ),
            item(
              'zaki',
              'المساعد الذكي زكي',
              Icons.smart_toy_outlined,
              DortmunColors.amberDark,
            ),
            item('search', 'بحث شامل', Icons.search, DortmunColors.sky),
            groupTitle('النظام'),
            item(
              'sync',
              'مركز المزامنة',
              Icons.sync_outlined,
              DortmunColors.blue,
            ),
            item(
              'notifications',
              'مركز الإشعارات',
              Icons.notifications_outlined,
              DortmunColors.rose,
            ),
            item(
              'settings',
              'الإعدادات',
              Icons.settings_outlined,
              DortmunColors.slate,
            ),
            item('about', 'عن دورتمون', Icons.info_outline, DortmunColors.sky),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'system', label: Text('حسب الجهاز')),
                  ButtonSegment(value: 'light', label: Text('فاتح')),
                  ButtonSegment(value: 'dark', label: Text('داكن')),
                ],
                selected: {store.themeMode},
                onSelectionChanged: (s) async {
                  store.themeMode = s.first;
                  await store.savePrefs();
                },
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await store.signOut();
                },
                icon: const Icon(Icons.logout_outlined),
                label: const Text('تسجيل الخروج'),
              ),
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'الحذف ممنوع من التطبيق نهائياً — الحذف من Supabase بس.\nالإصدار $kDesktopVersion',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5),
              ),
            ),
            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}

/// بحث شامل في كل البيانات — دوس على أي نتيجة تفتح تفاصيلها.
/// (على سطح المكتب البحث الأساسي هو لوحة الأوامر Ctrl+K.)
class GlobalSearchPage extends StatefulWidget {
  final AppStore store;
  const GlobalSearchPage({super.key, required this.store});

  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final results = <(String, Rec, String, String, IconData)>[];
    if (_query.trim().length >= 2) {
      final q = _query.trim();
      void scan(
        String collection,
        String Function(Rec) title,
        String Function(Rec) sub,
        IconData icon,
      ) {
        for (final r in store.list(collection)) {
          final t = title(r);
          final s = sub(r);
          if (t.contains(q) || s.contains(q)) {
            results.add((collection, r, t, s, icon));
          }
        }
      }

      scan(
        'workers',
        (r) => strOf(r, 'name'),
        (r) => '${strOf(r, 'role')} · ${strOf(r, 'phone')}',
        Icons.engineering_outlined,
      );
      scan(
        'projects',
        (r) => strOf(r, 'name'),
        (r) => strOf(r, 'notes'),
        Icons.apartment_outlined,
      );
      scan(
        'checks',
        (r) => 'شيك ${strOf(r, 'number')}',
        (r) =>
            '${strOf(r, 'bank')} · ${strOf(r, 'status')} · ${store.money(numOf(r, 'amount'))}',
        Icons.account_balance_outlined,
      );
      scan(
        'advances',
        (r) =>
            'سلفة ${store.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
        (r) =>
            '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))} · ${strOf(r, 'reason')}',
        Icons.payments_outlined,
      );
      scan(
        'expenses',
        (r) => 'مصروف ${strOf(r, 'category')}',
        (r) =>
            '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))} · ${strOf(r, 'note')}',
        Icons.receipt_long_outlined,
      );
      scan(
        'incomingPayments',
        (r) => 'مقبوض من ${strOf(r, 'sourceName')}',
        (r) => '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))}',
        Icons.south_west,
      );
      scan(
        'extracts',
        (r) => 'مستخلص ${strOf(r, 'number')}',
        (r) => store.projectName(intOf(r, 'projectId')),
        Icons.description_outlined,
      );
      scan(
        'deductions',
        (r) =>
            'خصم ${store.workerName(r['workerId'] is num ? (r['workerId'] as num).toInt() : null)}',
        (r) =>
            '${strOf(r, 'date')} · ${store.money(numOf(r, 'amount'))} · ${strOf(r, 'reason')}',
        Icons.remove_circle_outline,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('بحث شامل')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'ابحث عن عامل، مشروع، شيك، سلفة…',
                prefixIcon: Icon(Icons.search, size: 19),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: _query.trim().length < 2
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: EmptyState(
                      'اكتب حرفين على الأقل للبحث في كل البيانات',
                      icon: Icons.search,
                    ),
                  )
                : results.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: EmptyState(
                      'لا توجد نتائج مطابقة',
                      icon: Icons.search_off_outlined,
                    ),
                  )
                : ListView.builder(
                    itemCount: results.length.clamp(0, 80),
                    itemBuilder: (context, i) {
                      final (collection, r, title, sub, icon) = results[i];
                      return DenseTableRow(
                        height: 40,
                        zebra: i.isOdd,
                        flexes: const [1],
                        onTap: () =>
                            openRecordDetail(context, store, collection, r),
                        cells: [
                          Row(
                            children: [
                              Icon(icon, size: 18, color: DortmunColors.blue),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TableCellText(title, bold: true),
                                    TableCellText(sub, muted: true),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_left, size: 17),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
