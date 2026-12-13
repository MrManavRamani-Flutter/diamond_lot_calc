import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'screens/history_screen.dart';
import 'screens/pdf_preview_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/spreadsheet_screen.dart';
import 'services/export_service.dart';
import 'state/app_state.dart';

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
          title: 'Diamond Lot Calc',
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
  bool _exporting = false;

  Future<void> _handleExcelExport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final path = await ExportService.exportExcel(widget.appState);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel exported with live formulas:\n$path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _handleExcelImport() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      final bytes =
          file.path != null ? await File(file.path!).readAsBytes() : null;
      if (bytes == null) return;

      final parsed = ExportService.parseExcelBytes(bytes);
      if (parsed.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('No valid lot categories found in this .xlsx')),
          );
        }
        return;
      }

      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Import Excel Data?'),
          content: Text(
              'Found ${parsed.length} size categories in "${file.name}". Replace current sheet data?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Import'),
            ),
          ],
        ),
      );
      if (confirm == true) {
        await widget.appState.importCategories(parsed, file.name);
        if (mounted) {
          setState(() => _tabIndex = 0);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Imported "${file.name}" successfully!')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<void> _handlePdfExport() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewScreen(appState: widget.appState),
      ),
    );
  }

  void _selectTab(int idx) {
    setState(() => _tabIndex = idx);
    Navigator.of(context).pop(); // close sidebar drawer
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      SpreadsheetScreen(appState: widget.appState),
      HistoryScreen(appState: widget.appState),
      SettingsScreen(appState: widget.appState),
    ];

    final titles = ['Diamond Lot Calc', 'History Log', 'Settings'];
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: [
          if (_exporting)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else ...[
            TextButton.icon(
              icon: const Icon(Icons.file_download_outlined, size: 18),
              label: const Text('Excel'),
              onPressed: _handleExcelExport,
            ),
            IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              tooltip: 'Export PDF',
              onPressed: _handlePdfExport,
            ),
          ],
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
                            'Diamond Lot Calc',
                            style: TextStyle(
                              color: theme.colorScheme.onPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Excel Valuation & Assortment',
                            style: TextStyle(
                              color: theme.colorScheme.onPrimary
                                  .withValues(alpha: 0.85),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.table_view),
                title: const Text('Excel Sheet'),
                selected: _tabIndex == 0,
                onTap: () => _selectTab(0),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('History Log'),
                trailing: widget.appState.history.isEmpty
                    ? null
                    : CircleAvatar(
                        radius: 12,
                        child: Text(
                          '${widget.appState.history.length}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                selected: _tabIndex == 1,
                onTap: () => _selectTab(1),
              ),
              ListTile(
                leading: const Icon(Icons.settings),
                title: const Text('Settings'),
                selected: _tabIndex == 2,
                onTap: () => _selectTab(2),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('Import Excel (.xlsx)'),
                subtitle: const Text('Load data from .xlsx file'),
                onTap: () {
                  Navigator.of(context).pop();
                  _handleExcelImport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: const Text('Export Excel (.xlsx)'),
                subtitle: const Text('With live Excel formulas'),
                onTap: () {
                  Navigator.of(context).pop();
                  _handleExcelExport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('Export PDF Report'),
                onTap: () {
                  Navigator.of(context).pop();
                  _handlePdfExport();
                },
              ),
            ],
          ),
        ),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: IndexedStack(
          index: _tabIndex,
          children: screens,
        ),
      ),
    );
  }
}
