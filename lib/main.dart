import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'core/chess_types.dart';
import 'core/pgn_codec.dart';
import 'data/famous_games_loader.dart';
import 'data/opening_database_service.dart';
import 'data/storage_service.dart';
import 'engine/stockfish_service.dart';
import 'l10n/app_strings.dart';
import 'theme/app_theme.dart';
import 'ui/screens/analysis_screen.dart';
import 'ui/screens/history_screen.dart';
import 'ui/screens/home_play_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/splash_screen.dart';
import 'ui/screens/training_hub_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.surface,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  await StorageService.instance.init();
  final settings = StorageService.instance.settings.value;
  // Launch native Stockfish 19 ARM64 process & load GM opening books during the 5s splash
  StockfishService.instance.initialize(
    threads: settings.sfThreads,
    hashMb: settings.sfHashMb,
  );
  OpeningDatabaseService.instance.ensureLoaded();

  runApp(const ChessM2App());
}

class ChessM2App extends StatefulWidget {
  const ChessM2App({super.key});

  @override
  State<ChessM2App> createState() => _ChessM2AppState();
}

class _ChessM2AppState extends State<ChessM2App> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chess trAIner',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: _showSplash
          ? SplashScreen(onFinished: () => setState(() => _showSplash = false))
          : const _MainShell(),
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell();

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _tab = 0;
  final _launchNotifier = ValueNotifier<GameLaunchRequest?>(null);
  final _analysisNotifier = ValueNotifier<AnalysisLoadRequest?>(null);

  @override
  void dispose() {
    _launchNotifier.dispose();
    _analysisNotifier.dispose();
    super.dispose();
  }

  void _openReview({
    required String initialFen,
    required bool chess960,
    required List<PlayedMove> moves,
    required String whiteName,
    required String blackName,
    required String result,
    int? whiteElo,
    int? blackElo,
    bool autoAnalyze = false,
  }) {
    _analysisNotifier.value = AnalysisLoadRequest(
      initialFen: initialFen,
      chess960: chess960,
      moves: moves,
      whiteName: whiteName,
      blackName: blackName,
      result: result,
      autoAnalyze: autoAnalyze,
    );
    setState(() => _tab = 1);
  }

  void _analyzeFamousGame(FamousGameEntry game) {
    try {
      final parsed = PgnCodec.parse(game.pgn);
      _openReview(
        initialFen: parsed.initialFen,
        chess960: parsed.chess960,
        moves: parsed.moves,
        whiteName: parsed.headers['White'] ?? game.white,
        blackName: parsed.headers['Black'] ?? game.black,
        result: parsed.result,
        autoAnalyze: false,
      );
    } catch (_) {}
  }

  void _playFromFen(String fen, {bool chess960 = false}) {
    _launchNotifier.value = GameLaunchRequest(
      initialFen: fen,
      chess960: chess960,
      humanSide: Side.white,
    );
    setState(() => _tab = 0);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: StorageService.instance.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        return Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              HomePlayScreen(
                launchNotifier: _launchNotifier,
                onOpenReview: _openReview,
                onAnalyzeOnlineGame: _analyzeFamousGame,
              ),
              AnalysisScreen(
                loadNotifier: _analysisNotifier,
                onPlayFromHere: (fen, chess960) =>
                    _playFromFen(fen, chess960: chess960),
              ),
              TrainingHubScreen(
                onPlayFromOpening: (fen) => _playFromFen(fen),
                onAnalyzeOnlineGame: _analyzeFamousGame,
              ),
              HistoryScreen(
                onPlayFromFen: (fen) => _playFromFen(fen),
                onOpenSavedGame: (parsed, autoAnalyze) {
                  _openReview(
                    initialFen: parsed.initialFen,
                    chess960: parsed.chess960,
                    moves: parsed.moves,
                    whiteName: parsed.headers['White'] ?? 'White',
                    blackName: parsed.headers['Black'] ?? 'Black',
                    result: parsed.result,
                    autoAnalyze: autoAnalyze,
                  );
                },
              ),
              const SettingsScreen(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.sports_esports_outlined),
                selectedIcon: const Icon(Icons.sports_esports_rounded),
                label: s.navPlay,
              ),
              NavigationDestination(
                icon: const Icon(Icons.analytics_outlined),
                selectedIcon: const Icon(Icons.analytics_rounded),
                label: s.navAnalyze,
              ),
              NavigationDestination(
                icon: const Icon(Icons.school_outlined),
                selectedIcon: const Icon(Icons.school_rounded),
                label: s.navTraining,
              ),
              NavigationDestination(
                icon: const Icon(Icons.history_outlined),
                selectedIcon: const Icon(Icons.history_rounded),
                label: s.navHistory,
              ),
              NavigationDestination(
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings_rounded),
                label: s.navSettings,
              ),
            ],
          ),
        );
      },
    );
  }
}
