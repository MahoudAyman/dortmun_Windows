import 'package:material_ui/material_ui.dart';

import '../core/calculations.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/excel_export.dart';
import '../features/details.dart';
import 'common.dart';

enum FieldType {
  text,
  number,
  date,
  select,
  worker,
  project,
  check,
  custodian,
  paidFrom,
  boolean,
  textarea,
}

class FieldSpec {
  final String key;
  final String label;
  final FieldType type;
  final List<String> options;
  final bool required;
  final String? nameKey; // لحقل الأمين: حقل الاسم الحر
  const FieldSpec(this.key, this.label, this.type,
      {this.options = const [], this.required = false, this.nameKey});
}

class EntitySpec {
  final String collection;
  final String title;
  final String addTitle;
  final IconData icon;
  final List<FieldSpec> fields;
  final Rec Function(AppStore store) defaults;
  final String Function(AppStore store, Rec r) tileTitle;
  final String Function(AppStore store, Rec r) tileSubtitle;
  final num? Function(Rec r) tileAmount;
  final String Function(AppStore store, Rec r, bool isNew) describe;
  const EntitySpec({
    required this.collection,
    required this.title,
    required this.addTitle,
    required this.icon,
    required this.fields,
    required this.defaults,
    required this.tileTitle,
    required this.tileSubtitle,
    required this.tileAmount,
    required this.describe,
  });
}

/// نموذج إضافة/تعديل عام — بدون أي حذف.
class EntityFormPage extends StatefulWidget {
  final AppStore store;
  final EntitySpec spec;
  final Rec? existing;
  const EntityFormPage(
      {super.key, required this.store, required this.spec, this.existing});

  @override
  State<EntityFormPage> createState() => _EntityFormPageState();
}

class _EntityFormPageState extends State<EntityFormPage> {
  late Rec values;
  final _controllers = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    values = {
      ...widget.spec.defaults(widget.store),
      ...?widget.existing,
    };
    for (final f in widget.spec.fields) {
      if (f.type == FieldType.text ||
          f.type == FieldType.number ||
          f.type == FieldType.textarea) {
        final v = values[f.key];
        _controllers[f.key] =
            TextEditingController(text: v == null ? '' : '$v');
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    for (final f in widget.spec.fields) {
      if (f.type == FieldType.number) {
        values[f.key] =
            double.tryParse(toEnglishDigits(_controllers[f.key]!.text)) ?? 0;
      } else if (f.type == FieldType.text || f.type == FieldType.textarea) {
        values[f.key] = _controllers[f.key]!.text.trim();
      }
      if (f.required) {
        final v = values[f.key];
        if (v == null || (v is String && v.isEmpty) || (v is num && v == 0)) {
          showSnack(context, 'من فضلك املأ حقل «${f.label}»');
          return;
        }
      }
    }
    final isNew = widget.existing == null;
    final description = widget.spec.describe(widget.store, values, isNew);
    if (isNew) {
      await widget.store.addRecord(widget.spec.collection, values, description);
    } else {
      await widget.store
          .updateRecord(widget.spec.collection, values, description);
    }
    if (mounted) {
      showSnack(context, 'اتحفظ واتزامن ✓');
      Navigator.pop(context, true);
    }
  }

  Widget _field(FieldSpec f) {
    final store = widget.store;
    switch (f.type) {
      case FieldType.text:
      case FieldType.textarea:
        return TextFormField(
          controller: _controllers[f.key],
          maxLines: f.type == FieldType.textarea ? 3 : 1,
          decoration: InputDecoration(labelText: f.label),
        );
      case FieldType.number:
        return TextFormField(
          controller: _controllers[f.key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: f.label),
        );
      case FieldType.date:
        return DateField(
          label: f.label,
          value: strOf(values, f.key).isEmpty
              ? todayIso()
              : strOf(values, f.key),
          onChanged: (d) => setState(() => values[f.key] = d),
        );
      case FieldType.select:
        final current = strOf(values, f.key);
        return DropdownButtonFormField<String>(
          initialValue: f.options.contains(current)
              ? current
              : (f.options.isEmpty ? null : f.options.first),
          decoration: InputDecoration(labelText: f.label),
          items: f.options
              .map((o) => DropdownMenuItem(value: o, child: Text(o)))
              .toList(),
          onChanged: (v) => setState(() => values[f.key] = v),
        );
      case FieldType.worker:
      case FieldType.project:
      case FieldType.check:
        final collection = switch (f.type) {
          FieldType.worker => 'workers',
          FieldType.project => 'projects',
          _ => 'checks',
        };
        final items = store.list(collection);
        String labelOf(Rec r) => switch (f.type) {
              FieldType.worker => '${strOf(r, 'name')} — ${strOf(r, 'role')}',
              FieldType.project => strOf(r, 'name'),
              _ =>
                'شيك ${strOf(r, 'number')} — ${strOf(r, 'direction')} ${store.money(numOf(r, 'amount'))}',
            };
        final current = values[f.key] is num
            ? (values[f.key] as num).toInt()
            : null;
        return DropdownButtonFormField<int?>(
          initialValue: items.any((r) => intOf(r, 'id') == current)
              ? current
              : null,
          decoration: InputDecoration(labelText: f.label),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('بدون')),
            ...items.map((r) => DropdownMenuItem<int?>(
                value: intOf(r, 'id'), child: Text(labelOf(r)))),
          ],
          onChanged: (v) => setState(() => values[f.key] = v),
        );
      case FieldType.custodian:
        return CustodianField(
          label: f.label,
          value: strOf(values, f.key).isEmpty
              ? 'mahmoud_ayman'
              : strOf(values, f.key),
          customName: f.nameKey == null ? '' : strOf(values, f.nameKey!),
          onChanged: (id, name) => setState(() {
            values[f.key] = id;
            if (f.nameKey != null) values[f.nameKey!] = name;
          }),
        );
      case FieldType.paidFrom:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.label,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            PaidFromField(
              value: strOf(values, f.key),
              onChanged: (v) => setState(() => values[f.key] = v),
            ),
          ],
        );
      case FieldType.boolean:
        return SwitchListTile(
          title: Text(f.label),
          value: values[f.key] == true,
          onChanged: (v) => setState(() => values[f.key] = v),
          contentPadding: EdgeInsets.zero,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return Scaffold(
      appBar: AppBar(
          title: Text(isNew ? widget.spec.addTitle : 'تعديل — ${widget.spec.title}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final f in widget.spec.fields) ...[
            _field(f),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(isNew ? 'حفظ وتسجيل' : 'حفظ التعديل'),
          ),
          const SizedBox(height: 12),
          Text(
            'الحذف ممنوع من التطبيق — الحذف من Supabase بس.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ),
    );
  }
}

/// قائمة كيان مع بحث وإضافة وتعديل.
class EntityListPage extends StatefulWidget {
  final AppStore store;
  final EntitySpec spec;
  final Widget? header;
  const EntityListPage(
      {super.key, required this.store, required this.spec, this.header});

  @override
  State<EntityListPage> createState() => _EntityListPageState();
}

class _EntityListPageState extends State<EntityListPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final spec = widget.spec;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        var items = [...store.list(spec.collection)];
        items.sort((a, b) =>
            strOf(b, 'date').compareTo(strOf(a, 'date')));
        if (_query.isNotEmpty) {
          items = items
              .where((r) =>
                  spec.tileTitle(store, r).contains(_query) ||
                  spec.tileSubtitle(store, r).contains(_query))
              .toList();
        }
        final total = items.fold<double>(
            0, (s, r) => s + (spec.tileAmount(r)?.toDouble() ?? 0));
        return Scaffold(
          appBar: AppBar(title: Text(spec.title), actions: [
            IconButton(
              tooltip: 'تصدير القسم Excel',
              icon: const Icon(Icons.table_chart_outlined),
              onPressed: () async {
                await shareXlsx(buildSheetWorkbook(store, spec.collection, items),
                    '${spec.title}.xlsx');
              },
            ),
          ]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => EntityFormPage(store: store, spec: spec)),
            ),
            icon: const Icon(Icons.add),
            label: Text(spec.addTitle),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (widget.header != null) widget.header!,
              TextField(
                decoration: const InputDecoration(
                  hintText: 'ابحث…',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
              const SizedBox(height: 12),
              if (items.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: Icon(spec.icon),
                    title: Text('${store.number(items.length)} سجل'),
                    trailing: MoneyText(store, total,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const EmptyState('لا توجد سجلات بعد — البيانات مصفّرة للإنتاج، ابدأ بالإضافة من الزر تحت')
              else
                for (final r in items) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Icon(spec.icon, size: 20)),
                      title: Text(spec.tileTitle(store, r),
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(spec.tileSubtitle(store, r)),
                      trailing: spec.tileAmount(r) == null
                          ? const Icon(Icons.chevron_left)
                          : MoneyText(store, spec.tileAmount(r)!),
                      onTap: () => openRecordDetail(context, store, spec.collection, r),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}
