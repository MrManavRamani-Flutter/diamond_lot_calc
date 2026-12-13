import 'package:flutter/material.dart';
import 'screens/history_screen.dart';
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

  Future<void> _handlePdfExport() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await ExportService.exportPdf(widget.appState);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      SpreadsheetScreen(appState: widget.appState),
      HistoryScreen(appState: widget.appState),
      SettingsScreen(appState: widget.appState),
    ];

    final titles = ['Diamond Lot Calc', 'History Log', 'Settings'];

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
      body: IndexedStack(
        index: _tabIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.table_view_outlined),
            selectedIcon: Icon(Icons.table_view),
            label: 'Sheet',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
