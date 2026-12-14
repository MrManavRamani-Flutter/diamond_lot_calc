import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'models/lot_models.dart';
import 'screens/analytics_screen.dart';
import 'screens/history_screen.dart';
import 'screens/pdf_preview_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sheets_home_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/spreadsheet_screen.dart';
import 'services/excel_service.dart';
import 'state/app_state.dart';
import 'utils/formatters.dart';
import 'widgets/text_prompt_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExcelLotApp());
}

class ExcelLotApp extends StatefulWidget {
  const ExcelLotApp({super.key});

  @override
  State<ExcelLotApp> createState() => _ExcelLotAppState();
}

class _ExcelLotAppState extends State<ExcelLotApp> {
  final AppState _appState = AppState();
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _appState.init();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _appState,
      builder: (context, _) {
        final settings = _appState.settings;
        final brightness =
            settings.isDarkMode ? Brightness.dark : Brightness.light;
        final colorScheme = ColorScheme.fromSeed(
          seedColor: settings.themePreset.seedColor,
          brightness: brightness,
        );

        return MaterialApp(
          title: 'Diamond Lot Calculator',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: colorScheme,
            brightness: brightness,
          ),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: _showSplash
                ? SplashScreen(
                    key: const ValueKey('splash'),
                    isDataLoaded: _appState.isLoaded,
                    onFinished: () {
                      if (mounted) setState(() => _showSplash = false);
                    },
                  )
                : HomeShell(
                    key: const ValueKey('home'),
                    appState: _appState,
                  ),
          ),
        );
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppState appState;
  const HomeShell({super.key, required this.appState});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  bool _busy = false;
  late bool _showSheetsHome;
  final FocusNode _shortcutFocusNode = FocusNode(debugLabel: 'HomeShortcuts');

  @override
  void initState() {
    super.initState();
    // Single sheet -> open directly; multiple sheets -> show Sheets Home list.
    _showSheetsHome = widget.appState.sheets.length > 1;
  }

  @override
  void dispose() {
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleExcelExport([BuildContext? anchorContext]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await ExcelService.exportExcel(
        anchorContext ?? context,
        widget.appState,
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel saved:\n$path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleExcelImport() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final files = await FilePicker.pickFiles(
        type: Platform.isIOS ? FileType.any : FileType.custom,
        allowedExtensions: Platform.isIOS ? null : ['xlsx'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      if (!file.name.toLowerCase().endsWith('.xlsx')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please select an .xlsx Excel file')),
          );
        }
        return;
      }
      if (file.path == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not read the selected file')),
          );
        }
        return;
      }
      final bytes = await File(file.path!).readAsBytes();
      final parsed = ExcelService.parseExcelBytes(bytes);
      if (parsed.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('No valid lot tables found in this .xlsx file')),
          );
        }
        return;
      }

      if (!mounted) return;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Import Excel Data'),
          content: Text(
            'Found ${parsed.length} size tables (${parsed.map((c) => c.name).join(', ')}) in "${file.name}".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop('replace'),
              child: const Text('Replace Current'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('new'),
              child: const Text('Open as New Sheet'),
            ),
          ],
        ),
      );
      if (choice == null) return;
      await widget.appState.importCategories(
        parsed,
        file.name,
        asNewSheet: choice == 'new',
      );
      if (mounted) {
        setState(() {
          _tabIndex = 0;
          _showSheetsHome = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported "${file.name}" successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handlePdfPreview() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewScreen(appState: widget.appState),
      ),
    );
  }

  void _selectTab(int idx, {bool showHome = false}) {
    setState(() {
      _tabIndex = idx;
      _showSheetsHome = showHome;
    });
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openSheetFromHome(int index) async {
    await widget.appState.switchSheet(index);
    if (mounted) {
      setState(() {
        _tabIndex = 0;
        _showSheetsHome = false;
      });
    }
  }

  Future<void> _quickUndo() async {
    final target = widget.appState.history.where((h) => h.canUndo).firstOrNull;
    if (target == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nothing to undo')),
        );
      }
      return;
    }
    final ok = await widget.appState.undoHistoryEntry(target);
    if (mounted && ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Undid: ${target.lotLabel} (${target.categoryName})')),
      );
    }
  }

  Future<void> _createSheetDialog() async {
    final name = await TextPromptDialog.show(
      context,
      title: 'New Sheet / Kapan',
      labelText: 'Sheet Name (e.g. Kapan 101)',
      confirmLabel: 'Create',
    );
    if (name != null && name.trim().isNotEmpty) {
      await widget.appState.createSheet(name);
      if (mounted) {
        setState(() {
          _tabIndex = 0;
          _showSheetsHome = false;
        });
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  Future<void> _renameSheetDialog(SavedLotSheet sheet) async {
    final name = await TextPromptDialog.show(
      context,
      title: 'Rename Sheet',
      initialValue: sheet.name,
    );
    if (name != null && name.trim().isNotEmpty) {
      await widget.appState.renameSheet(sheet.id, name);
    }
  }

  Future<void> _deleteSheetDialog(SavedLotSheet sheet) async {
    final isLast = widget.appState.sheets.length <= 1;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${sheet.name}"?'),
        content: Text(
          isLast
              ? 'This is the last sheet. Deleting it will reset to a fresh blank default sheet with empty tables and formulas.'
              : 'All categories, entries, and history in this sheet will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.appState.deleteSheet(sheet.id);
      if (mounted && widget.appState.sheets.length <= 1) {
        setState(() => _showSheetsHome = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final isShowingHome =
        _tabIndex == 0 && _showSheetsHome && state.sheets.length > 1;
    final screens = [
      isShowingHome
          ? SheetsHomeScreen(
              appState: state,
              onOpenSheet: _openSheetFromHome,
              onCreateSheet: _createSheetDialog,
              onRenameSheet: _renameSheetDialog,
              onDuplicateSheet: (s) async {
                await state.duplicateSheet(s.id);
                if (mounted) {
                  setState(() {
                    _tabIndex = 0;
                    _showSheetsHome = false;
                  });
                }
              },
              onDeleteSheet: _deleteSheetDialog,
            )
          : SpreadsheetScreen(appState: state),
      AnalyticsScreen(appState: state),
      HistoryScreen(appState: state),
      SettingsScreen(
        appState: state,
        onImportExcel: _handleExcelImport,
        onExportExcel: () => _handleExcelExport(),
        onPdfPreview: _handlePdfPreview,
      ),
    ];

    final titles = [
      isShowingHome
          ? 'Saved Sheets (${state.sheets.length})'
          : (state.activeSheet.name == 'Main Sheet'
              ? 'Diamond Lot Calculator'
              : state.activeSheet.name),
      'Progress & Charts',
      'History Log',
      'Settings',
    ];
    final theme = Theme.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _quickUndo,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            _quickUndo,
        const SingleActivator(LogicalKeyboardKey.keyE, meta: true):
            () => _handleExcelExport(),
        const SingleActivator(LogicalKeyboardKey.keyE, control: true):
            () => _handleExcelExport(),
      },
      child: Focus(
        focusNode: _shortcutFocusNode,
        autofocus: true,
        child: Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: [
          if (_tabIndex == 0 && !_showSheetsHome && state.sheets.length > 1)
            IconButton(
              icon: const Icon(Icons.folder_open_outlined),
              tooltip: 'All Sheets',
              onPressed: () => setState(() => _showSheetsHome = true),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.upload_file_outlined),
              tooltip: 'Import Excel (.xlsx)',
              onPressed: _handleExcelImport,
            ),
            Builder(
              builder: (btnCtx) => IconButton(
                icon: const Icon(Icons.file_download_outlined),
                tooltip: 'Export Excel (.xlsx)',
                onPressed: () => _handleExcelExport(btnCtx),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'PDF Preview & Share',
              onPressed: _handlePdfPreview,
            ),
          ],
          if (_tabIndex == 0 && state.sheets.length > 1)
            PopupMenuButton<int>(
              icon: const Icon(Icons.layers_outlined),
              tooltip: 'Switch Sheet',
              onSelected: (idx) => state.switchSheet(idx),
              itemBuilder: (_) => [
                for (int i = 0; i < state.sheets.length; i++)
                  PopupMenuItem(
                    value: i,
                    child: Row(
                      children: [
                        Icon(
                          i == state.activeSheetIndex
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          size: 16,
                          color: i == state.activeSheetIndex
                              ? theme.colorScheme.primary
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Text(state.sheets[i].name),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Diamond Lot Calculator',
                            style: TextStyle(
                              color: theme.colorScheme.onPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Active: ${state.activeSheet.name}',
                            style: TextStyle(
                              color: theme.colorScheme.onPrimary
                                  .withValues(alpha: 0.85),
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (state.sheets.length > 1)
                ListTile(
                  leading: const Icon(Icons.folder_copy_outlined),
                  title: const Text('All Sheets (Home)'),
                  selected: _tabIndex == 0 && _showSheetsHome,
                  onTap: () => _selectTab(0, showHome: true),
                ),
              ListTile(
                leading: const Icon(Icons.table_view),
                title: const Text('Excel Sheet'),
                selected: _tabIndex == 0 && !_showSheetsHome,
                onTap: () => _selectTab(0, showHome: false),
              ),
              ListTile(
                leading: const Icon(Icons.bar_chart_rounded),
                title: const Text('Progress & Charts'),
                selected: _tabIndex == 1,
                onTap: () => _selectTab(1),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('History Log'),
                trailing: state.history.isEmpty
                    ? null
                    : CircleAvatar(
                        radius: 12,
                        child: Text(
                          '${state.history.length}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                selected: _tabIndex == 2,
                onTap: () => _selectTab(2),
              ),
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Settings'),
                selected: _tabIndex == 3,
                onTap: () => _selectTab(3),
              ),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('Import Excel (.xlsx)'),
                onTap: () {
                  Navigator.of(context).pop();
                  _handleExcelImport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: const Text('Export Excel (.xlsx)'),
                onTap: () {
                  Navigator.of(context).pop();
                  _handleExcelExport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('PDF Preview & Share'),
                onTap: () {
                  Navigator.of(context).pop();
                  _handlePdfPreview();
                },
              ),
              const Divider(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Saved Sheets (${state.sheets.length})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.hintColor,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _createSheetDialog,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('New Sheet'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: state.sheets.length,
                  itemBuilder: (ctx, i) {
                    final s = state.sheets[i];
                    final isCurrent = i == state.activeSheetIndex;
                    final cts = s.categories
                        .fold(0.0, (sum, c) => sum + c.totalCts);
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        isCurrent
                            ? Icons.description
                            : Icons.description_outlined,
                        color: isCurrent ? theme.colorScheme.primary : null,
                      ),
                      title: Text(
                        s.name,
                        style: TextStyle(
                          fontWeight:
                              isCurrent ? FontWeight.bold : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${AppFormatters.formatCts(cts, state.settings)} Cts',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: isCurrent,
                        onTap: () async {
                          await state.switchSheet(i);
                          if (mounted) _selectTab(0, showHome: false);
                        },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.copy_all_outlined, size: 16),
                              tooltip: 'Duplicate Sheet',
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                await state.duplicateSheet(s.id);
                                if (mounted) _selectTab(0, showHome: false);
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              tooltip: 'Rename Sheet',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _renameSheetDialog(s),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  size: 16, color: Colors.red),
                              tooltip: 'Delete Sheet',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _deleteSheetDialog(s),
                            ),
                          ],
                        ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          final focus = FocusManager.instance.primaryFocus;
          if (focus != null && focus != _shortcutFocusNode) {
            focus.unfocus();
          }
          _shortcutFocusNode.requestFocus();
        },
        child: Row(
          children: [
            if (isWide)
              NavigationRail(
                selectedIndex: _tabIndex,
                onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  const NavigationRailDestination(
                    icon: Icon(Icons.table_view_outlined),
                    selectedIcon: Icon(Icons.table_view),
                    label: Text('Sheet'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.bar_chart_outlined),
                    selectedIcon: Icon(Icons.bar_chart_rounded),
                    label: Text('Progress'),
                  ),
                  NavigationRailDestination(
                    icon: Badge(
                      isLabelVisible: state.history.isNotEmpty,
                      label: Text('${state.history.length}'),
                      child: const Icon(Icons.history_outlined),
                    ),
                    selectedIcon: const Icon(Icons.history),
                    label: const Text('History'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
                    label: Text('Settings'),
                  ),
                ],
              ),
            if (isWide) const VerticalDivider(width: 1),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: screens,
              ),
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}
