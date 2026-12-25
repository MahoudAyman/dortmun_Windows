import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/store.dart';
import '../core/theme.dart';
import '../features/specs.dart';
import 'entity_form.dart';

/// إضافة سريعة: شبكة إجراءات كبيرة تفتح نموذج الإدخال المناسب مباشرة.
/// الاستخدام: زر عائم (FAB) بينادي [showQuickAddSheet].
Future<void> showQuickAddSheet(BuildContext context, AppStore store) {
  final actions = <_QuickAction>[
    _QuickAction(
      label: 'سلفة',
      subtitle: 'للعامل',
      icon: Icons.payments_outlined,
      color: DortmunColors.amberDark,
      spec: advancesSpec,
    ),
    _QuickAction(
      label: 'مصروف',
      subtitle: 'مواصلات / أكل…',
      icon: Icons.receipt_long_outlined,
      color: DortmunColors.rose,
      spec: expensesSpec,
    ),
    _QuickAction(
      label: 'مقبوض وارد',
      subtitle: 'دفعة وصلتك',
      icon: Icons.south_west,
      color: DortmunColors.green,
      spec: incomingSpec,
    ),
    _QuickAction(
      label: 'عامل جديد',
      subtitle: 'عامل أو نحات',
      icon: Icons.person_add_alt_outlined,
      color: DortmunColors.blue,
      spec: workersSpec,
    ),
    _QuickAction(
      label: 'شيك',
      subtitle: 'وارد أو صادر',
      icon: Icons.account_balance_outlined,
      color: DortmunColors.violet,
      spec: checksSpec,
    ),
    _QuickAction(
      label: 'خصم',
      subtitle: 'جزاء على عامل',
      icon: Icons.remove_circle_outline,
      color: DortmunColors.pink,
      spec: deductionsSpec,
    ),
    _QuickAction(
      label: 'مشروع',
      subtitle: 'فيلا / موقع جديد',
      icon: Icons.apartment_outlined,
      color: DortmunColors.teal,
      spec: projectsSpec,
    ),
    _QuickAction(
      label: 'تحويل / سحب جيب',
      subtitle: 'بين الأمناء',
      icon: Icons.swap_horiz,
      color: DortmunColors.sky,
      spec: transfersSpec,
    ),
  ];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (sheetContext) {
      final bottomInset = MediaQuery.of(sheetContext).padding.bottom;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // مقبض السحب
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext)
                        .colorScheme
                        .onSurfaceVariant
                        .withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // ترويسة متدرجة
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: DortmunColors.navyGradient,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: DortmunColors.navy.withValues(alpha: 0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        gradient: DortmunColors.amberGradient,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.bolt,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إضافة سريعة',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'سجّل أي حركة في ثواني',
                            style: TextStyle(color: Color(0xFFBFDBFE)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: actions.length,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemBuilder: (context, i) {
                  final action = actions[i];
                  return TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: 280 + i * 45),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) => Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 14 * (1 - t)),
                        child: child,
                      ),
                    ),
                    child: _QuickTile(
                      action: action,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        final navigator = Navigator.of(sheetContext);
                        navigator.pop();
                        navigator.push(
                          MaterialPageRoute(
                            builder: (_) => EntityFormPage(
                              store: store,
                              spec: action.spec(),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _QuickAction {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final EntitySpec Function() spec;
  const _QuickAction({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.spec,
  });
}

class _QuickTile extends StatelessWidget {
  final _QuickAction action;
  final VoidCallback onTap;
  const _QuickTile({required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = action.color;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.72)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.38),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(action.icon, color: Colors.white, size: 27),
              ),
              const SizedBox(height: 9),
              Text(
                action.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                action.subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
