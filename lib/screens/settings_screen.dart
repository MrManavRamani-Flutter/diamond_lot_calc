import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../services/excel_service.dart';
import '../state/app_state.dart';
import '../widgets/text_prompt_dialog.dart';

class SettingsScreen extends StatefulWidget {
  final AppState appState;
  final VoidCallback onExportExcel;
  final VoidCallback onPdfPreview;

  const SettingsScreen({
    super.key,
    required this.appState,
    required this.onExportExcel,
    required this.onPdfPreview,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double? _draggingFontSize;

  Future<void> _editLotNamesDialog() async {
    final s = widget.appState.settings;
    final names = await showDialog<List<String>>(
      context: context,
      builder: (_) => _LotNamesDialog(
        lot1: s.lot1Name,
        lot2: s.lot2Name,
        lot3: s.lot3Name,
        lot4: s.lot4Name,
      ),
    );
    if (names != null && names.length == 4) {
      s.lot1Name = names[0].isEmpty ? s.lot1Name : names[0];
      s.lot2Name = names[1].isEmpty ? s.lot2Name : names[1];
      s.lot3Name = names[2].isEmpty ? s.lot3Name : names[2];
      s.lot4Name = names[3].isEmpty ? s.lot4Name : names[3];
      await widget.appState.updateSettings(s);
    }
  }

  Future<void> _renameCategoryDialog(SizeCategory cat) async {
    final newName = await TextPromptDialog.show(
      context,
      title: 'Rename Size Category',
      initialValue: cat.name,
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await widget.appState.renameCategory(cat.id, newName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final s = state.settings;
    final fs = s.fontSize;
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Material(
            color: theme.colorScheme.surface,
            elevation: 0.5,
            child: TabBar(
              isScrollable: false,
              labelStyle: TextStyle(
                fontSize: (fs - 2).clamp(11.0, 15.0),
                fontWeight: FontWeight.bold,
              ),
              tabs: const [
                Tab(icon: Icon(Icons.tune, size: 18), text: 'Format'),
                Tab(icon: Icon(Icons.palette_outlined, size: 18), text: 'Theme'),
                Tab(icon: Icon(Icons.table_rows_outlined, size: 18), text: 'Tables'),
                Tab(icon: Icon(Icons.import_export, size: 18), text: 'Data'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                // 1. Format Tab
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.currency_rupee),
                            title: Text('Currency', style: TextStyle(fontSize: fs)),
                            subtitle: Text('Indian Rupee (₹) — Offline Ready',
                                style: TextStyle(fontSize: fs - 2)),
                          ),
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Carats (Cts) Decimals',
                                    style: TextStyle(
                                        fontSize: fs,
                                        fontWeight: FontWeight.w500)),
                                const SizedBox(height: 4),
                                Text(
                                  s.ctsDecimals == 2
                                      ? '0.00 (2 decimals)'
                                      : '0.000 (3 decimals)',
                                  style: TextStyle(
                                      fontSize: fs - 2,
                                      color: theme.colorScheme.onSurfaceVariant),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: SegmentedButton<int>(
                                    segments: const [
                                      ButtonSegment(
                                          value: 2, label: Text('0.00 (2 dec)')),
                                      ButtonSegment(
                                          value: 3, label: Text('0.000 (3 dec)')),
                                    ],
                                    selected: {s.ctsDecimals},
                                    onSelectionChanged: (val) {
                                      s.ctsDecimals = val.first;
                                      state.updateSettings(s);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Rate Decimals',
                                    style: TextStyle(
                                        fontSize: fs,
                                        fontWeight: FontWeight.w500)),
                                const SizedBox(height: 4),
                                Text(
                                  s.rateDecimals == 0
                                      ? 'Whole number (₹1,250)'
                                      : '2 decimals (₹1,250.00)',
                                  style: TextStyle(
                                      fontSize: fs - 2,
                                      color: theme.colorScheme.onSurfaceVariant),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: SegmentedButton<int>(
                                    segments: const [
                                      ButtonSegment(
                                          value: 0, label: Text('0 (Whole)')),
                                      ButtonSegment(
                                          value: 2, label: Text('0.00 (2 dec)')),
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
                        ],
                      ),
                    ),
                  ],
                ),

                // 2. Theme Tab
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            title: Text(
                                'Font Size (${(_draggingFontSize ?? s.fontSize).toStringAsFixed(0)} px)',
                                style: TextStyle(fontSize: fs)),
                            subtitle: Slider(
                              value: _draggingFontSize ?? s.fontSize,
                              min: 12.0,
                              max: 20.0,
                              divisions: 8,
                              label:
                                  '${(_draggingFontSize ?? s.fontSize).toStringAsFixed(0)} px',
                              onChanged: (v) {
                                setState(() => _draggingFontSize = v);
                              },
                              onChangeEnd: (v) {
                                setState(() => _draggingFontSize = null);
                                s.fontSize = v;
                                state.updateSettings(s);
                              },
                            ),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            title: Text('Dark Mode',
                                style: TextStyle(fontSize: fs)),
                            secondary: Icon(s.isDarkMode
                                ? Icons.dark_mode
                                : Icons.light_mode),
                            value: s.isDarkMode,
                            onChanged: (v) {
                              s.isDarkMode = v;
                              state.updateSettings(s);
                            },
                          ),
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Color Theme',
                                    style: TextStyle(
                                        fontSize: fs,
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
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
                  ],
                ),

                // 3. Tables Tab
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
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
                                title: Text(
                                    'Size: ${cat.name} (${cat.rows.length} rows)',
                                    style: TextStyle(fontSize: fs)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit, size: 18),
                                      tooltip: 'Rename Size',
                                      onPressed: () =>
                                          _renameCategoryDialog(cat),
                                    ),
                                    if (state.categories.length > 1)
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline,
                                            size: 18, color: Colors.red),
                                        tooltip: 'Delete Size',
                                        onPressed: () async {
                                          final confirm =
                                              await showDialog<bool>(
                                            context: context,
                                            builder: (ctx) => AlertDialog(
                                              title:
                                                  Text('Delete "${cat.name}"?'),
                                              content: const Text(
                                                  'All rows inside this size category will be removed.'),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.of(ctx)
                                                          .pop(false),
                                                  child: const Text('Cancel'),
                                                ),
                                                FilledButton(
                                                  style:
                                                      FilledButton.styleFrom(
                                                          backgroundColor:
                                                              Colors.red
                                                                  .shade700),
                                                  onPressed: () =>
                                                      Navigator.of(ctx)
                                                          .pop(true),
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
                  ],
                ),

                // 4. Data & Export Tab
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(Icons.file_download_outlined,
                                color: theme.colorScheme.primary),
                            title: Text('Export Excel (.xlsx)',
                                style: TextStyle(
                                    fontSize: fs, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                'Includes live formulas & number formatting',
                                style: TextStyle(fontSize: fs - 2)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: widget.onExportExcel,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(Icons.picture_as_pdf_outlined,
                                color: theme.colorScheme.primary),
                            title: Text('PDF Preview & Share',
                                style: TextStyle(
                                    fontSize: fs, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                'View, print, or share formatted PDF report',
                                style: TextStyle(fontSize: fs - 2)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: widget.onPdfPreview,
                          ),
                          const Divider(height: 1),
                          Builder(
                            builder: (btnCtx) => ListTile(
                              leading: Icon(Icons.backup_outlined,
                                  color: theme.colorScheme.primary),
                              title: Text('Export Full Backup (.json)',
                                  style: TextStyle(
                                      fontSize: fs,
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  'Save all sheets, settings, history & Bin offline',
                                  style: TextStyle(fontSize: fs - 2)),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () async {
                                try {
                                  final path =
                                      await ExcelService.exportJsonBackup(
                                          btnCtx, state);
                                  if (path != null && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content:
                                              Text('Backup saved:\n$path')),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text('Backup failed: $e')),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(Icons.restore_page_outlined,
                                color: theme.colorScheme.primary),
                            title: Text('Restore Full Backup (.json)',
                                style: TextStyle(
                                    fontSize: fs, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                'Import a previously saved .json backup file',
                                style: TextStyle(fontSize: fs - 2)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              final res =
                                  await ExcelService.importJsonBackup(state);
                              if (res.cancelled || !context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    res.error ??
                                        'Backup restored (${state.sheets.length} sheet(s))!',
                                  ),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                                Icons.cleaning_services_outlined,
                                color: Colors.red),
                            title: Text('Reset All Entries to 0',
                                style: TextStyle(
                                    fontSize: fs,
                                    color: Colors.red,
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                'Clears all entries and keeps the default blank tables',
                                style: TextStyle(fontSize: fs - 2)),
                            onTap: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Reset to Blank?'),
                                  content: const Text(
                                      'All current lot numbers will be cleared to 0.'),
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
                                      child: const Text('Reset'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await state.resetToBlank();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('All entries reset to 0')),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LotNamesDialog extends StatefulWidget {
  final String lot1;
  final String lot2;
  final String lot3;
  final String lot4;

  const _LotNamesDialog({
    required this.lot1,
    required this.lot2,
    required this.lot3,
    required this.lot4,
  });

  @override
  State<_LotNamesDialog> createState() => _LotNamesDialogState();
}

class _LotNamesDialogState extends State<_LotNamesDialog> {
  late final TextEditingController _c1;
  late final TextEditingController _c2;
  late final TextEditingController _c3;
  late final TextEditingController _c4;

  @override
  void initState() {
    super.initState();
    _c1 = TextEditingController(text: widget.lot1);
    _c2 = TextEditingController(text: widget.lot2);
    _c3 = TextEditingController(text: widget.lot3);
    _c4 = TextEditingController(text: widget.lot4);
  }

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    _c3.dispose();
    _c4.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename Sub-Lot Headers'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _c1,
                decoration: const InputDecoration(labelText: 'Lot 1 Name')),
            const SizedBox(height: 8),
            TextField(
                controller: _c2,
                decoration: const InputDecoration(labelText: 'Lot 2 Name')),
            const SizedBox(height: 8),
            TextField(
                controller: _c3,
                decoration:
                    const InputDecoration(labelText: 'Lot 3 (+ Add) Name')),
            const SizedBox(height: 8),
            TextField(
                controller: _c4,
                decoration:
                    const InputDecoration(labelText: 'Lot 4 (- Remove) Name')),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.of(context).pop([
              _c1.text.trim(),
              _c2.text.trim(),
              _c3.text.trim(),
              _c4.text.trim(),
            ]);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
