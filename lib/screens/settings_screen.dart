import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';

class SettingsScreen extends StatefulWidget {
  final AppState appState;
  const SettingsScreen({super.key, required this.appState});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _editLotNamesDialog() async {
    final s = widget.appState.settings;
    final c1 = TextEditingController(text: s.lot1Name);
    final c2 = TextEditingController(text: s.lot2Name);
    final c3 = TextEditingController(text: s.lot3Name);
    final c4 = TextEditingController(text: s.lot4Name);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Sub-Lot Headers'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: c1,
                  decoration: const InputDecoration(labelText: 'Lot 1 Name')),
              const SizedBox(height: 8),
              TextField(
                  controller: c2,
                  decoration: const InputDecoration(labelText: 'Lot 2 Name')),
              const SizedBox(height: 8),
              TextField(
                  controller: c3,
                  decoration:
                      const InputDecoration(labelText: 'Lot 3 (+ Add) Name')),
              const SizedBox(height: 8),
              TextField(
                  controller: c4,
                  decoration: const InputDecoration(
                      labelText: 'Lot 4 (- Remove) Name')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      s.lot1Name = c1.text.trim().isEmpty ? s.lot1Name : c1.text.trim();
      s.lot2Name = c2.text.trim().isEmpty ? s.lot2Name : c2.text.trim();
      s.lot3Name = c3.text.trim().isEmpty ? s.lot3Name : c3.text.trim();
      s.lot4Name = c4.text.trim().isEmpty ? s.lot4Name : c4.text.trim();
      await widget.appState.updateSettings(s);
    }

    c1.dispose();
    c2.dispose();
    c3.dispose();
    c4.dispose();
  }

  Future<void> _renameCategoryDialog(SizeCategory cat) async {
    final ctrl = TextEditingController(text: cat.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Size Category'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newName != null && newName.trim().isNotEmpty) {
      await widget.appState.renameCategory(cat.id, newName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final s = state.settings;
    final fs = s.fontSize;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text('Currency & Number Formatting',
            style: TextStyle(fontSize: fs + 2, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                title: Text('Currency', style: TextStyle(fontSize: fs)),
                subtitle: Text(
                    s.currencyCode == 'INR'
                        ? 'Indian Rupee (₹)'
                        : 'US Dollar (\$)',
                    style: TextStyle(fontSize: fs - 2)),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'INR', label: Text('₹ INR')),
                    ButtonSegment(value: 'USD', label: Text('\$ USD')),
                  ],
                  selected: {s.currencyCode},
                  onSelectionChanged: (val) {
                    s.currencyCode = val.first;
                    state.updateSettings(s);
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title: Text('Carats (Cts) Decimals',
                    style: TextStyle(fontSize: fs)),
                subtitle: Text(
                    s.ctsDecimals == 2 ? '0.00 (2 decimals)' : '0.000 (3 decimals)',
                    style: TextStyle(fontSize: fs - 2)),
                trailing: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('0.00')),
                    ButtonSegment(value: 3, label: Text('0.000')),
                  ],
                  selected: {s.ctsDecimals},
                  onSelectionChanged: (val) {
                    s.ctsDecimals = val.first;
                    state.updateSettings(s);
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                title:
                    Text('Rate Decimals', style: TextStyle(fontSize: fs)),
                subtitle: Text(
                    s.rateDecimals == 0 ? 'Whole number' : '2 decimals (.00)',
                    style: TextStyle(fontSize: fs - 2)),
                trailing: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('0')),
                    ButtonSegment(value: 2, label: Text('0.00')),
                  ],
                  selected: {s.rateDecimals},
                  onSelectionChanged: (val) {
                    s.rateDecimals = val.first;
                    state.updateSettings(s);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Appearance & Font Size',
            style: TextStyle(fontSize: fs + 2, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                title: Text('Font Size (${s.fontSize.toStringAsFixed(0)} px)',
                    style: TextStyle(fontSize: fs)),
                subtitle: Slider(
                  value: s.fontSize,
                  min: 12.0,
                  max: 20.0,
                  divisions: 8,
                  label: '${s.fontSize.toStringAsFixed(0)} px',
                  onChanged: (v) {
                    s.fontSize = v;
                    state.updateSettings(s);
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text('Dark Mode', style: TextStyle(fontSize: fs)),
                value: s.isDarkMode,
                onChanged: (v) {
                  s.isDarkMode = v;
                  state.updateSettings(s);
                },
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Color Theme',
                        style: TextStyle(
                            fontSize: fs, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AppThemePreset.values.map((preset) {
                        final selected = s.themePreset == preset;
                        return ChoiceChip(
                          avatar: CircleAvatar(
                            backgroundColor: preset.seedColor,
                            radius: 10,
                          ),
                          label: Text(preset.label,
                              style: TextStyle(fontSize: fs - 1)),
                          selected: selected,
                          onSelected: (_) {
                            s.themePreset = preset;
                            state.updateSettings(s);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Sub-Lots & Size Categories',
            style: TextStyle(fontSize: fs + 2, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.edit_note),
                title: Text('Rename 4 Sub-Lot Headers',
                    style: TextStyle(fontSize: fs)),
                subtitle: Text(
                    '${s.lot1Name} | ${s.lot2Name} | ${s.lot3Name} | ${s.lot4Name}',
                    style: TextStyle(fontSize: fs - 2)),
                trailing: const Icon(Icons.chevron_right),
                onTap: _editLotNamesDialog,
              ),
              const Divider(height: 1),
              ...state.categories.map((cat) => ListTile(
                    title: Text('Size: ${cat.name} (${cat.rows.length} rows)',
                        style: TextStyle(fontSize: fs)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, size: 18),
                          onPressed: () => _renameCategoryDialog(cat),
                        ),
                        if (state.categories.length > 1)
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: Colors.red),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text('Delete "${cat.name}"?'),
                                  content: const Text(
                                      'All rows inside this size category will be removed.'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                          backgroundColor: Colors.red.shade700),
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await state.deleteCategory(cat.id);
                              }
                            },
                          ),
                      ],
                    ),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Data Management',
            style: TextStyle(fontSize: fs + 2, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.dataset_outlined),
                title: Text('Load Sample Data (S Thesiya 13)',
                    style: TextStyle(fontSize: fs)),
                onTap: () async {
                  await state.loadSampleData();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Sample data loaded')),
                    );
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading:
                    const Icon(Icons.cleaning_services_outlined, color: Colors.red),
                title: Text('Reset to Blank Template',
                    style: TextStyle(fontSize: fs, color: Colors.red)),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Reset to Blank?'),
                      content: const Text(
                          'All current lot numbers will be cleared to 0.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await state.resetToBlank();
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

