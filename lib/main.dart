import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';

import 'core/config.dart';
import 'core/excel_export.dart';
import 'core/models.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'features/attendance.dart';
import 'features/alerts.dart';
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
import 'widgets/entity_form.dart';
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
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: dortmunTheme(
            Brightness.light,
            compact: DesktopPrefs.instance.compact,
          ),
          darkTheme: dortmunTheme(
            Brightness.dark,
            compact: DesktopPrefs.instance.compact,
          ),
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
        child: Stack(
          children: [
            Positioned(
              top: -70,
              left: -50,
              child: _glow(220, DortmunColors.blue),
            ),
            Positioned(
              bottom: -90,
              right: -60,
              child: _glow(260, DortmunColors.amber),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DortmunLogo(size: 136, radius: 36),
                      const SizedBox(height: 20),
                      const Text(
                        'شركة دورتمون للمقاولات',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'نظام الإدارة الهندسية والمالية الحديث',
                        style: TextStyle(color: Color(0xFFCBD5E1)),
                      ),
                      const SizedBox(height: 30),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'دخول المالك',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TextField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    labelText: 'البريد الإلكتروني',
                                    prefixIcon: Icon(Icons.mail_outline),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _password,
                                  obscureText: !_showPassword,
                                  decoration: InputDecoration(
                                    labelText: 'كلمة السر',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _showPassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                      onPressed: () => setState(
                                        () => _showPassword = !_showPassword,
                                      ),
                                    ),
                                  ),
                                  onSubmitted: (_) => _submit(),
                                ),
                                if (store.authError != null) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    store.authError!,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                FilledButton.icon(
                                  onPressed: store.authBusy ? null : _submit,
                                  icon: store.authBusy
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.login_outlined),
                                  label: const Text('تسجيل الدخول'),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'نفس حساب المالك على الموقع والخادم. كلمة السر لا تُحفظ في التطبيق، والحذف ممنوع من التطبيق نهائياً.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextButton.icon(
                        onPressed: () => showAboutDortmun(context, store),
                        icon: const Icon(
                          Icons.info_outline,
                          color: Color(0xFFCBD5E1),
                          size: 18,
                        ),
                        label: const Text(
                          'عن دورتمون — الإصدار $kDesktopVersion',
                          style: TextStyle(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color.withValues(alpha: 0.4), Colors.transparent],
      ),
    ),
  );

  Future<void> _submit() async {
    await widget.store.signIn(_email.text, _password.text);
  }
}

class HomeShell extends StatefulWidget {
  final AppStore store;
  const HomeShell({super.key, required this.store});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  String _activeRoute = 'dashboard';
  static const _channel = MethodChannel('dortmun/shortcuts');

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

  void _selectTab(int i) {
    setState(() {
      _tab = i;
      _activeRoute = desktopTabRoutes[i];
    });
    DesktopPrefs.instance.recordRecent(desktopTabRoutes[i]);
  }

  void _openPalette() =>
      showCommandPalette(context, store: widget.store, onRoute: _openRoute);

  void _openRoute(String route, {bool recordRecent = true}) {
    final store = widget.store;
    if (route == 'about') {
      showAboutDortmun(context, store);
      return;
    }
    // على سطح المكتب البحث الشامل هو لوحة الأوامر Ctrl+K.
    if (route == 'search' &&
        MediaQuery.sizeOf(context).width >= kDesktopBreakpoint) {
      _openPalette();
      return;
    }
    if (recordRecent) DesktopPrefs.instance.recordRecent(route);
    // تبويبات رئيسية
    const tabRoutes = {
      'dashboard': 0,
      'daily-ops': 1,
      'attendance': 1,
      'custodians': 2,
      'excel': 3,
      'zaki': 4,
    };
    if (tabRoutes.containsKey(route)) {
      setState(() {
        _tab = tabRoutes[route]!;
        _activeRoute = desktopTabRoutes[_tab];
      });
      return;
    }
    Widget? page;
    switch (route) {
      case 'workers':
        page = AdaptiveEntityListPage(store: store, spec: workersSpec());
      case 'projects':
        page = AdaptiveEntityListPage(store: store, spec: projectsSpec());
      case 'bulk':
        page = BulkPage(store: store);
      case 'advances':
        page = AdaptiveEntityListPage(store: store, spec: advancesSpec());
      case 'checks':
        page = AdaptiveEntityListPage(store: store, spec: checksSpec());
      case 'expenses':
        page = AdaptiveEntityListPage(store: store, spec: expensesSpec());
      case 'incoming':
        page = AdaptiveEntityListPage(store: store, spec: incomingSpec());
      case 'extracts':
        page = ExtractsPage(store: store);
      case 'extras':
        page = AdaptiveEntityListPage(store: store, spec: extrasSpec());
      case 'deductions':
        page = AdaptiveEntityListPage(store: store, spec: deductionsSpec());
      case 'settlements':
        page = SettlementsPage(store: store);
      case 'reports':
        page = ReportsPage(store: store);
      case 'ledger':
        page = LedgerPage(store: store);
      case 'daily':
      case 'day-report':
        page = DayReportPage(store: store);
      case 'alerts':
        page = AlertsPage(store: store);
      case 'sync':
        page = SyncCenterPage(store: store);
      case 'notifications':
        page = NotificationsPage(store: store);
      case 'settings':
        page = SettingsPage(store: store);
      case 'search':
        page = GlobalSearchPage(store: store);
      case 'advance-new':
        page = EntityFormPage(store: store, spec: advancesSpec());
      case 'expense-new':
        page = EntityFormPage(store: store, spec: expensesSpec());
    }
    if (page != null) {
      setState(() => _activeRoute = route);
      Navigator.push(context, MaterialPageRoute(builder: (_) => page!)).then((
        _,
      ) {
        if (mounted) {
          setState(() => _activeRoute = desktopTabRoutes[_tab]);
        }
      });
    }
  }

  static const _tabs = [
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
    final pages = [
      DashboardPage(store: store, openRoute: _openRoute),
      DailyOpsPage(store: store),
      CustodiansPage(store: store),
      LiveExcelPage(store: store),
      ZakiPage(store: store),
    ];
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shell = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= kDesktopBreakpoint) {
          return _desktopShell(context, pages);
        }
        return _phoneShell(context, pages, dark);
      },
    );
    return ShellShortcuts(
      onPalette: _openPalette,
      onQuickAdd: () => showQuickAddSheet(context, store),
      onExport: () => exportAllExcel(context, store),
      onSync: () => syncNow(context, store),
      onTab: _selectTab,
      child: shell,
    );
  }

  /// هيكل ويندوز 11: شريط جانبي + شريط أوامر + محتوى على خلفية Mica.
  Widget _desktopShell(BuildContext context, List<Widget> pages) {
    final store = widget.store;
    final active = navItemForRoute(_activeRoute);
    return Scaffold(
      body: MicaBackground(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopSidebar(
              store: store,
              activeRoute: _activeRoute,
              onRoute: _openRoute,
              onSearch: _openPalette,
            ),
            Expanded(
              child: Column(
                children: [
                  DesktopCommandBar(
                    store: store,
                    title: active?.label ?? 'دورتمون',
                    subtitle:
                        '${active?.group ?? ''} · ${companyNameOf(store)}',
                    onSearch: _openPalette,
                    onQuickAdd: () => showQuickAddSheet(context, store),
                    onAlerts: () => _openRoute('alerts'),
                  ),
                  Expanded(
                    child: AnimatedBuilder(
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
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _phoneShell(BuildContext context, List<Widget> pages, bool dark) {
    final store = widget.store;
    return Scaffold(
      extendBody: true,
      drawer: _drawer(context),
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DortmunLogo(size: 40, radius: 12),
            SizedBox(width: 10),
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
        padding: const EdgeInsets.only(bottom: 92),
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
      // شريط سفلي طائر بكيرف — تصميم حديث
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: dark
                  ? [const Color(0xFF16264A), const Color(0xFF0B1226)]
                  : [DortmunColors.navy2, DortmunColors.navy],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: DortmunColors.navy.withValues(alpha: 0.45),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(child: _navItem(i)),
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
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(
            store.syncStatus == SyncStatus.syncing
                ? Icons.sync
                : Icons.cloud_upload_outlined,
            color: color,
            size: 21,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              isError && store.lastSyncError != null
                  ? store.lastSyncError!
                  : store.syncStatus == SyncStatus.syncing
                  ? 'جارٍ رفع ${store.number(store.pendingChanges)} تغيير للخادم…'
                  : 'فيه ${store.number(store.pendingChanges)} تغيير لسه ما وصلش الخادم — هيترفع تلقائياً',
              style: TextStyle(
                fontSize: 12.5,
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
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(int i) {
    final selected = _tab == i;
    final (icon, activeIcon, label) = _tabs[i];
    return InkWell(
      onTap: () => _selectTab(i),
      borderRadius: BorderRadius.circular(26),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          gradient: selected ? DortmunColors.amberGradient : null,
          borderRadius: BorderRadius.circular(26),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: DortmunColors.amber.withValues(alpha: 0.5),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? activeIcon : icon,
              color: selected ? DortmunColors.navy : const Color(0xFFCBD5E1),
              size: 23,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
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
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        trailing: const Icon(Icons.chevron_left, size: 19),
        onTap: () {
          Navigator.pop(context);
          _openRoute(route);
        },
      );
    }

    Widget groupTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 12.5,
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
              padding: const EdgeInsets.fromLTRB(20, 52, 20, 22),
              decoration: const BoxDecoration(
                gradient: DortmunColors.navyGradient,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(34),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const DortmunLogo(size: 58, radius: 17),
                      const SizedBox(width: 12),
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
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              store.supabase.userEmail ?? '',
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              store.money(b.totalBalance),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'فودافون ${store.money(b.totalVodafone)} · جيب ${store.money(b.totalPocket)}',
                              style: const TextStyle(
                                color: Color(0xFFDBEAFE),
                                fontSize: 12,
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
              padding: const EdgeInsets.symmetric(horizontal: 20),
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
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await store.signOut();
                },
                icon: const Icon(Icons.logout_outlined),
                label: const Text('تسجيل الخروج'),
              ),
            ),
            const SizedBox(height: 14),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'الحذف ممنوع من التطبيق نهائياً — الحذف من Supabase بس.\nالإصدار $kDesktopVersion',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 26),
          ],
        ),
      ),
    );
  }
}

/// بحث شامل في كل البيانات — دوس على أي نتيجة تفتح تفاصيلها.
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          TextField(
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'ابحث عن عامل، مشروع، شيك، سلفة…',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 14),
          if (_query.trim().length < 2)
            const EmptyState(
              'اكتب حرفين على الأقل للبحث في كل البيانات',
              icon: Icons.search,
            )
          else if (results.isEmpty)
            const EmptyState(
              'لا توجد نتائج مطابقة',
              icon: Icons.search_off_outlined,
            )
          else
            for (final (collection, r, title, sub, icon) in results.take(
              80,
            )) ...[
              Card(
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: DortmunColors.blue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: DortmunColors.blue, size: 21),
                  ),
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(sub),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => openRecordDetail(context, store, collection, r),
                ),
              ),
              const SizedBox(height: 9),
            ],
        ],
      ),
    );
  }
}
