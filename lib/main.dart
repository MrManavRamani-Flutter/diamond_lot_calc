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
  final FocusNode _shortcutFocusNode = FocusNode(debugLabel: 'HomeShortcuts');

  @override
  void initState() {
    super.initState();
    // Single sheet -> open Excel Sheet directly; multiple sheets -> open Saved Sheets section.
    _tabIndex = widget.appState.sheets.length > 1 ? 1 : 0;
  }

  @override
  void dispose() {
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  Future<List<SavedLotSheet>?> _selectSheetsToExportDialog() async {
    final sheets = widget.appState.sheets;
    final selectedIds = <String>{widget.appState.activeSheet.id};

    return showDialog<List<SavedLotSheet>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final allSelected = selectedIds.length == sheets.length;
          return AlertDialog(
            title: const Text('Select Sheets to Export'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${selectedIds.length} of ${sheets.length} selected',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                        TextButton(
                          onPressed: () {
                            setDlgState(() {
                              if (allSelected) {
                                selectedIds.clear();
                              } else {
                                selectedIds.addAll(sheets.map((s) => s.id));
                              }
                            });
                          },
                          child: Text(allSelected ? 'Clear All' : 'Select All'),
                        ),
                      ],
                    ),
                    const Divider(height: 1),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 260),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: sheets.length,
                        itemBuilder: (_, i) {
                          final s = sheets[i];
                          final checked = selectedIds.contains(s.id);
                          return CheckboxListTile(
                            value: checked,
                            dense: true,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              s.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text('${s.entryCount} entries'),
                            onChanged: (v) {
                              setDlgState(() {
                                if (v == true) {
                                  selectedIds.add(s.id);
                                } else {
                                  selectedIds.remove(s.id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: selectedIds.isEmpty
                    ? null
                    : () {
                        final picked = sheets
                            .where((s) => selectedIds.contains(s.id))
                            .toList();
                        Navigator.of(ctx).pop(picked);
                      },
                icon: const Icon(Icons.file_download_outlined, size: 18),
                label: const Text('Export'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleExcelExport([
    BuildContext? anchorContext,
    List<SavedLotSheet>? explicitSheets,
  ]) async {
    if (_busy) return;
    final box = (anchorContext ?? context).findRenderObject() as RenderBox?;
    final shareOrigin = box != null
        ? (box.localToGlobal(Offset.zero) & box.size)
        : const Rect.fromLTWH(0, 0, 100, 100);

    List<SavedLotSheet> targets;
    if (explicitSheets != null) {
      targets = explicitSheets;
    } else if (widget.appState.sheets.length <= 1) {
      targets = [widget.appState.activeSheet];
    } else {
      final picked = await _selectSheetsToExportDialog();
      if (picked == null || picked.isEmpty || !mounted) return;
      targets = picked;
    }

    setState(() => _busy = true);
    try {
      final path = await ExcelService.exportSheets(
        context,
        targets,
        widget.appState.settings,
        shareOrigin: shareOrigin,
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

  Future<void> _handlePdfPreview() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewScreen(appState: widget.appState),
      ),
    );
  }

  void _selectTab(int idx) {
    setState(() => _tabIndex = idx);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openSheetFromHome(int index) async {
    await widget.appState.switchSheet(index);
    if (mounted) {
      setState(() => _tabIndex = 0);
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
      title: 'New Sheet',
      labelText: 'Sheet Name (e.g. Lot 101)',
      confirmLabel: 'Create',
    );
    if (name != null && name.trim().isNotEmpty) {
      await widget.appState.createSheet(name);
      if (mounted) {
        setState(() => _tabIndex = 0);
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
      if (mounted && widget.appState.sheets.length <= 1 && _tabIndex == 1) {
        setState(() => _tabIndex = 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final screens = [
      SpreadsheetScreen(appState: state),
      SheetsHomeScreen(
        appState: state,
        onOpenSheet: _openSheetFromHome,
        onCreateSheet: _createSheetDialog,
        onRenameSheet: _renameSheetDialog,
        onDuplicateSheet: (s) async {
          await state.duplicateSheet(s.id);
          if (mounted) setState(() => _tabIndex = 0);
        },
        onDeleteSheet: _deleteSheetDialog,
        onShareSheet: (btnCtx, sheet) =>
            _handleExcelExport(btnCtx, [sheet]),
      ),
      AnalyticsScreen(appState: state),
      HistoryScreen(appState: state),
      SettingsScreen(
        appState: state,
        onExportExcel: () => _handleExcelExport(),
        onPdfPreview: _handlePdfPreview,
      ),
    ];

    final titles = [
      state.activeSheet.name == 'Main Sheet'
          ? 'Diamond Lot Calculator'
          : state.activeSheet.name,
      'Saved Sheets (${state.sheets.length})',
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
          if (_tabIndex == 0 && state.sheets.length > 1)
            IconButton(
              icon: const Icon(Icons.folder_copy_outlined),
              tooltip: 'Saved Sheets',
              onPressed: () => setState(() => _tabIndex = 1),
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
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.table_view),
                      title: const Text('Excel Sheet'),
                      selected: _tabIndex == 0,
                      onTap: () => _selectTab(0),
                    ),
                    ListTile(
                      leading: const Icon(Icons.folder_copy_outlined),
                      title: const Text('Saved Sheets'),
                      trailing: CircleAvatar(
                        radius: 12,
                        child: Text(
                          '${state.sheets.length}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      selected: _tabIndex == 1,
                      onTap: () => _selectTab(1),
                    ),
                    ListTile(
                      leading: const Icon(Icons.bar_chart_rounded),
                      title: const Text('Progress & Charts'),
                      selected: _tabIndex == 2,
                      onTap: () => _selectTab(2),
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
                      selected: _tabIndex == 3,
                      onTap: () => _selectTab(3),
                    ),
                    ListTile(
                      leading: const Icon(Icons.settings),
                      title: const Text('Settings'),
                      selected: _tabIndex == 4,
                      onTap: () => _selectTab(4),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.add_box_outlined),
                      title: const Text('New Sheet'),
                      onTap: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        _createSheetDialog();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.file_download_outlined),
                      title: const Text('Export Excel (.xlsx)'),
                      onTap: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        _handleExcelExport();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.picture_as_pdf_outlined),
                      title: const Text('PDF Preview & Share'),
                      onTap: () {
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                        _handlePdfPreview();
                      },
                    ),
                  ],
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
                  NavigationRailDestination(
                    icon: Badge(
                      label: Text('${state.sheets.length}'),
                      child: const Icon(Icons.folder_copy_outlined),
                    ),
                    selectedIcon: const Icon(Icons.folder_copy),
                    label: const Text('Sheets'),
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
