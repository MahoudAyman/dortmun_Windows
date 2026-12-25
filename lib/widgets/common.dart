import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/theme.dart';

/// عنوان قسم مدمج على طراز سطح المكتب.
class SectionTitle extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.icon, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 7),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: DortmunColors.amberDark),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// بطاقة إحصائية مدمجة: أيقونة صغيرة + قيمة + عنوان في صف واحد.
/// نفس التوقيع القديم — تُستخدم في صفحات كثيرة خارج ملفات سطح المكتب.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final VoidCallback? onTap;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: color),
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

class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;
  const EmptyState(this.message, {super.key, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: DortmunColors.amber),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class MoneyText extends StatelessWidget {
  final AppStore store;
  final num value;
  final TextStyle? style;
  const MoneyText(this.store, this.value, {super.key, this.style});

  @override
  Widget build(BuildContext context) => Text(
    store.money(value),
    style:
        style ?? const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
  );
}

/// حقل اختيار أمين عهدة + اسم حر عند «أخرى».
class CustodianField extends StatelessWidget {
  final String label;
  final String value;
  final String customName;
  final void Function(String id, String name) onChanged;
  const CustodianField({
    super.key,
    required this.label,
    required this.value,
    required this.customName,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          initialValue: custodianIds.contains(value) ? value : 'mahmoud_ayman',
          decoration: InputDecoration(labelText: label),
          items: custodianIds
              .map(
                (id) => DropdownMenuItem(
                  value: id,
                  child: Text(custodianNames[id]!),
                ),
              )
              .toList(),
          onChanged: (v) => onChanged(v ?? 'mahmoud_ayman', customName),
        ),
        if (value == 'other') ...[
          const SizedBox(height: 8),
          TextFormField(
            initialValue: customName,
            decoration: const InputDecoration(
              labelText: 'اسم الأمين (أخرى)',
              hintText: 'اكتب الاسم',
            ),
            onChanged: (v) => onChanged(value, v),
          ),
        ],
      ],
    );
  }
}

/// اختيار مصدر الدفع: جيب / فودافون كاش.
class PaidFromField extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const PaidFromField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(
          value: 'pocket',
          label: Text('من الجيب'),
          icon: Icon(Icons.wallet_outlined, size: 16),
        ),
        ButtonSegment(
          value: 'vodafone',
          label: Text('فودافون كاش'),
          icon: Icon(Icons.phone_android, size: 16),
        ),
      ],
      selected: {value == 'vodafone' ? 'vodafone' : 'pocket'},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

Future<String?> pickDate(BuildContext context, String current) async {
  final initial = DateTime.tryParse(current) ?? DateTime.now();
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2020),
    lastDate: DateTime(2035),
    locale: const Locale('ar'),
  );
  if (picked == null) return null;
  return '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
}

class DateField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final d = await pickDate(context, value);
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_month_outlined, size: 18),
        ),
        child: Text(value.isEmpty ? todayIso() : value),
      ),
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
  );
}

/// شريط حالة المزامنة — بيبين كمان التغييرات اللي لسه ما اترفعتش.
class SyncChip extends StatelessWidget {
  final AppStore store;
  final bool onDark;
  final VoidCallback? onTap;
  const SyncChip(this.store, {super.key, this.onDark = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pending = store.pendingChanges;
    final (label, icon, color) = switch (store.syncStatus) {
      SyncStatus.connected when pending > 0 => (
        'فيه ${store.number(pending)} تغيير بيترفع…',
        Icons.cloud_upload_outlined,
        DortmunColors.amberDark,
      ),
      SyncStatus.connected => (
        'متصل والبيانات على الخادم ✓',
        Icons.cloud_done,
        DortmunColors.green,
      ),
      SyncStatus.syncing => (
        'جارٍ الرفع للخادم…',
        Icons.sync,
        DortmunColors.blue,
      ),
      SyncStatus.offline => (
        pending > 0
            ? 'أوفلاين — ${store.number(pending)} تغيير مستني الرفع'
            : 'أوفلاين — هيتزامن لما النت يرجع',
        Icons.cloud_off,
        DortmunColors.amberDark,
      ),
      SyncStatus.error => (
        pending > 0
            ? 'خطأ في الرفع — ${store.number(pending)} تغيير ما وصلش'
            : 'خطأ مزامنة',
        Icons.cloud_off,
        DortmunColors.rose,
      ),
      SyncStatus.localOnly => (
        'محلي فقط',
        Icons.phone_android,
        DortmunColors.slate,
      ),
    };
    return ActionChip(
      avatar: Icon(icon, size: 15, color: onDark ? Colors.white : color),
      label: Text(
        label,
        style: TextStyle(
          color: onDark ? Colors.white : null,
          fontWeight: FontWeight.w800,
          fontSize: 11.5,
        ),
      ),
      backgroundColor: onDark ? Colors.white.withValues(alpha: 0.16) : null,
      side: onDark
          ? BorderSide(color: Colors.white.withValues(alpha: 0.25))
          : null,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onPressed: onTap,
    );
  }
}

/// أفاتار ملون بحرف الاسم الأول — بدون ظلال.
class NameAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final Color? color;
  const NameAvatar(this.name, {super.key, this.radius = 24, this.color});
  @override
  Widget build(BuildContext context) {
    final c =
        color ??
        DortmunColors.forIndex(name.codeUnits.fold(0, (a, b) => a + b));
    final letter = name.trim().isEmpty ? '؟' : name.trim().characters.first;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.85,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
  const DetailRow(
    this.label,
    this.value, {
    super.key,
    this.icon,
    this.valueColor,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4.5),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: DortmunColors.blue),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: valueColor,
            ),
          ),
        ),
      ],
    ),
  );
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const StatusPill(this.label, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

/// رسم أعمدة متحرك بدون مكتبات.
class MiniBarChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final double height;
  final String Function(double)? format;
  const MiniBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 150,
    this.format,
  });
  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<double>(0, (m, v) => math.max(m, v.abs()));
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      format?.call(values[i]) ?? values[i].toStringAsFixed(0),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: maxV == 0
                            ? 0.04
                            : (values[i].abs() / maxV).clamp(0.04, 1),
                      ),
                      duration: Duration(milliseconds: 500 + i * 70),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => Container(
                        height: (height - 48) * t,
                        decoration: BoxDecoration(
                          color: DortmunColors.forIndex(i),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                            bottom: Radius.circular(2),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DonutChart extends StatelessWidget {
  final double a;
  final double b;
  final Color colorA;
  final Color colorB;
  final double size;
  final Widget? center;
  const DonutChart({
    super.key,
    required this.a,
    required this.b,
    this.colorA = DortmunColors.blue,
    this.colorB = DortmunColors.green,
    this.size = 130,
    this.center,
  });
  @override
  Widget build(BuildContext context) {
    final total = a.abs() + b.abs();
    final frac = total == 0 ? 0.5 : a.abs() / total;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: frac),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          painter: _DonutPainter(
            t,
            colorA,
            colorB,
            Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          child: Center(child: center),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double frac;
  final Color a;
  final Color b;
  final Color track;
  _DonutPainter(this.frac, this.a, this.b, this.track);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.14;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    paint.color = track;
    canvas.drawArc(rect.deflate(stroke / 2), 0, math.pi * 2, false, paint);
    paint.color = b;
    canvas.drawArc(
      rect.deflate(stroke / 2),
      -math.pi / 2,
      math.pi * 2,
      false,
      paint,
    );
    paint.color = a;
    canvas.drawArc(
      rect.deflate(stroke / 2),
      -math.pi / 2,
      math.pi * 2 * frac,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.frac != frac || old.a != a || old.b != b;
}

class GradientProgress extends StatelessWidget {
  final double value;
  final Color color;
  const GradientProgress({
    super.key,
    required this.value,
    this.color = DortmunColors.blue,
  });
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => LinearProgressIndicator(
        value: t,
        minHeight: 7,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    ),
  );
}

/// ترويسة مدمجة بحدّ خفيف — لا تدرجات ضخمة ولا ظلال.
class GradientHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final Gradient gradient;
  const GradientHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.gradient = DortmunColors.heroGradient,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        ?leading,
        if (leading != null) const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: Color(0xFFDBEAFE),
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

// ─────────────────── إضافات سطح المكتب المدمجة ───────────────────

/// لوحة بعنوان وحدّ خفيف — وحدة البناء الأساسية في لوحة المعلومات والجداول.
class PanelCard extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Color? iconColor;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;
  const PanelCard({
    super.key,
    required this.title,
    this.icon,
    this.iconColor,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 10),
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
              ),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 16,
                    color: iconColor ?? DortmunColors.amberDark,
                  ),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// بلاطة KPI صغيرة لشريط المؤشرات — قيمة كبيرة نسبياً وعنوان تحتها.
class KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final VoidCallback? onTap;
  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: color),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر شريط أدوات صغير: أيقونة + عنوان + تلميح اختصار.
class CompactButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? tooltip;
  final Color? color;
  final bool filled;
  final VoidCallback? onPressed;
  const CompactButton({
    super.key,
    required this.icon,
    required this.label,
    this.tooltip,
    this.color,
    this.filled = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = filled
        ? Colors.white
        : (color ?? Theme.of(context).colorScheme.onSurface);
    final button = InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      hoverColor: DortmunColors.hoverOverlay(dark),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: filled ? DortmunColors.blueDeep : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: filled
              ? null
              : Border.all(color: DortmunColors.fluentBorder(dark)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// صف جدول كثيف: خلايا نصية بارتفاع ثابت وحدّ سفلي خفيف، مع تظليل متناوب.
class DenseTableRow extends StatelessWidget {
  final List<Widget> cells;
  final List<int> flexes;
  final bool header;
  final bool zebra;
  final bool selected;
  final double height;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final void Function(Offset globalPosition)? onSecondaryTap;
  const DenseTableRow({
    super.key,
    required this.cells,
    required this.flexes,
    this.header = false,
    this.zebra = false,
    this.selected = false,
    this.height = 32,
    this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? DortmunColors.selection(dark)
        : header
        ? (dark
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.black.withValues(alpha: 0.03))
        : zebra
        ? (dark
              ? Colors.white.withValues(alpha: 0.025)
              : Colors.black.withValues(alpha: 0.018))
        : Colors.transparent;
    return GestureDetector(
      onSecondaryTapDown: onSecondaryTap == null
          ? null
          : (d) => onSecondaryTap!(d.globalPosition),
      child: InkWell(
        onTap: onTap,
        onDoubleTap: onDoubleTap,
        hoverColor: DortmunColors.hoverOverlay(dark),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              bottom: BorderSide(color: DortmunColors.fluentBorder(dark)),
            ),
          ),
          child: Row(
            children: [
              for (var i = 0; i < cells.length; i++)
                Expanded(flex: flexes[i], child: cells[i]),
            ],
          ),
        ),
      ),
    );
  }
}

/// نص خلية جدول قياسي.
class TableCellText extends StatelessWidget {
  final String text;
  final bool bold;
  final bool muted;
  final Color? color;
  final TextAlign align;
  const TableCellText(
    this.text, {
    super.key,
    this.bold = false,
    this.muted = false,
    this.color,
    this.align = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
    style: TextStyle(
      fontSize: 12.5,
      fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
      color:
          color ??
          (muted ? Theme.of(context).colorScheme.onSurfaceVariant : null),
    ),
  );
}
