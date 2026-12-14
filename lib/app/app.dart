import 'package:material_ui/material_ui.dart';
import '../screens/splash_screen.dart';
import '../state/app_state.dart';
import 'home_shell.dart';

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

