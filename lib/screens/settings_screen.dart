import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

class SettingsScreen extends StatefulWidget {
  final AppState appState;
  final VoidCallback onImportExcel;
  final VoidCallback onExportExcel;
  final VoidCallback onPdfPreview;

  const SettingsScreen({
    super.key,
    required this.appState,
    required this.onImportExcel,
    required this.onExportExcel,
    required this.onPdfPreview,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _fetchingRate = false;

  Future<void> _refreshRate() async {
    if (_fetchingRate) return;
    setState(() => _fetchingRate = true);
    final rate = await widget.appState.refreshLiveUsdRate();
    if (mounted) {
      setState(() => _fetchingRate = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            rate != null
                ? 'Live rate updated: 1 USD = ₹${rate.toStringAsFixed(2)}'
                : 'Could not fetch live rate (offline). Using saved rate ₹${widget.appState.settings.usdRate.toStringAsFixed(2)}.',
          ),
        ),
      );
    }
  }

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

  Future<void> _editUsdRateDialog() async {
    final s = widget.appState.settings;
    final ctrl = TextEditingController(text: s.usdRate.toStringAsFixed(2));
    final rateStr = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('USD Exchange Rate'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: '1 USD = ? INR (₹)',
            border: OutlineInputBorder(),
          ),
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
    final parsed = double.tryParse((rateStr ?? '').trim());
    if (parsed != null && parsed > 0) {
      s.usdRate = parsed;
      await widget.appState.updateSettings(s);
    }
  }

  Future<void> _switchCurrency(String nextCode) async {
    final state = widget.appState;
    final s = state.settings;
    if (s.currencyCode == nextCode) return;

    // Fetch latest live rate before converting
    setState(() => _fetchingRate = true);
    await state.refreshLiveUsdRate(silent: true);
    if (!mounted) return;
    setState(() => _fetchingRate = false);

    final hasData = state.sheets.any((sh) =>
        sh.categories.any((c) => c.totalAmt != 0.0 || c.totalCts != 0.0));

    String? choice = 'symbol';
    if (hasData) {
      choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Switch to $nextCode?'),
          content: Text(
            nextCode == 'USD'
                ? 'Convert all existing ₹ amounts to \$ using 1 USD = ₹${s.usdRate.toStringAsFixed(2)}?'
                : 'Convert all existing \$ amounts to ₹ using 1 USD = ₹${s.usdRate.toStringAsFixed(2)}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop('symbol'),
              child: const Text('Symbol Only'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('convert'),
              child: const Text('Convert Values'),
            ),
          ],
        ),
      );
    }

    if (choice == null) return;
    if (choice == 'convert') {
      final factor = nextCode == 'USD' ? (1.0 / s.usdRate) : s.usdRate;
      await state.convertAllRates(factor);
    }
    s.currencyCode = nextCode;
    await state.updateSettings(s);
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
                              onSelectionChanged: (val) =>
                                  _switchCurrency(val.first),
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            title: Text('Live USD Rate',
                                style: TextStyle(fontSize: fs)),
                            subtitle: Text(
                              s.usdRateUpdatedAt != null
                                  ? '1 USD = ₹${s.usdRate.toStringAsFixed(2)} • ${AppFormatters.formatDateTime(s.usdRateUpdatedAt!)}'
                                  : '1 USD = ₹${s.usdRate.toStringAsFixed(2)} (Tap refresh for live)',
                              style: TextStyle(fontSize: fs - 2),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_fetchingRate)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                else
                                  IconButton(
                                    icon: const Icon(Icons.refresh, size: 20),
                                    tooltip: 'Fetch Live USD/INR Rate',
                                    onPressed: _refreshRate,
                                  ),
                                IconButton(
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 18),
                                  tooltip: 'Manual Override',
                                  onPressed: _editUsdRateDialog,
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            title: Text('Carats (Cts) Decimals',
                                style: TextStyle(fontSize: fs)),
                            subtitle: Text(
                                s.ctsDecimals == 2
                                    ? '0.00 (2 decimals)'
                                    : '0.000 (3 decimals)',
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
                            title: Text('Rate Decimals',
                                style: TextStyle(fontSize: fs)),
                            subtitle: Text(
                                s.rateDecimals == 0
                                    ? 'Whole number'
                                    : '2 decimals (.00)',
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
                                'Font Size (${s.fontSize.toStringAsFixed(0)} px)',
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
                            leading: Icon(Icons.upload_file_outlined,
                                color: theme.colorScheme.primary),
                            title: Text('Import Excel (.xlsx)',
                                style: TextStyle(
                                    fontSize: fs, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                'Load S Thesiya or exported .xlsx files',
                                style: TextStyle(fontSize: fs - 2)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: widget.onImportExcel,
                          ),
                          const Divider(height: 1),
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
                                'Keeps the 3 default tables (-2, -6.5, +6.5-9)',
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
