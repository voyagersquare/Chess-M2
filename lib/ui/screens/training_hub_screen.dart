import 'package:material_ui/material_ui.dart';
import '../../data/famous_games_loader.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import 'board_vision_screen.dart';
import 'online_play_screen.dart';
import 'opening_explorer_screen.dart';
import 'puzzles_screen.dart';

class TrainingHubScreen extends StatelessWidget {
  final void Function(String fen) onPlayFromOpening;
  final void Function(FamousGameEntry game)? onAnalyzeOnlineGame;

  const TrainingHubScreen({
    super.key,
    required this.onPlayFromOpening,
    this.onAnalyzeOnlineGame,
  });

  @override
  Widget build(BuildContext context) {
    final storage = StorageService.instance;
    return ValueListenableBuilder<AppSettings>(
      valueListenable: storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        return ValueListenableBuilder<PlayerStats>(
          valueListenable: storage.stats,
          builder: (_, stats, _) {
            return SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Text(
                    s.navTraining,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  // Compact personal progress summary
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStat(
                          label: s.rating,
                          value: '${stats.puzzleRating}',
                          color: AppColors.gold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'Rush',
                          value: '${stats.puzzleRushBest}',
                          color: AppColors.accentBright,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(
                          label: 'W/D/L',
                          value: '${stats.gamesWon}/${stats.gamesDrawn}/${stats.gamesLost}',
                          color: AppColors.teal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _TrainingCard(
                    icon: Icons.extension_rounded,
                    color: AppColors.accentBright,
                    title: s.tacticalPuzzles,
                    subtitle: s.tacticalPuzzlesDesc,
                    badge: '${s.rating} ${stats.puzzleRating}',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PuzzlesScreen()),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _TrainingCard(
                    icon: Icons.bolt_rounded,
                    color: AppColors.gold,
                    title: s.puzzleRush,
                    subtitle: s.puzzleRushDesc,
                    badge: '${s.best}: ${stats.puzzleRushBest}',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PuzzlesScreen(rushMode: true, rushDurationSec: 180),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _TrainingCard(
                    icon: Icons.grid_on_rounded,
                    color: AppColors.teal,
                    title: s.boardVision,
                    subtitle: s.boardVisionDesc,
                    badge: '30s: ${stats.visionBest30s} · 60s: ${stats.visionBest60s}',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BoardVisionScreen()),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _TrainingCard(
                    icon: Icons.menu_book_rounded,
                    color: const Color(0xFFB39DDB),
                    title: s.openingExplorer,
                    subtitle: s.openingExplorerDesc,
                    badge: '3,865 ECO + GM',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OpeningExplorerScreen(
                          onPlayFromOpening: onPlayFromOpening,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _TrainingCard(
                    icon: Icons.public_rounded,
                    color: const Color(0xFF81B64C),
                    title: s.onlinePlay,
                    subtitle: settings.isCroatian
                        ? 'Lichess, PlayStrategy, PyChess, Chess.com, FICS & live TV.'
                        : 'Lichess, PlayStrategy, PyChess, Chess.com, FICS & live TV.',
                    badge: 'FREE',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OnlinePlayScreen(
                          onAnalyzeGame: (game) => onAnalyzeOnlineGame?.call(game),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
      decoration: depthDecoration(
        radius: 13,
        borderColor: color.withValues(alpha: 0.38),
        glowColor: color,
        elevation: 0.85,
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String badge;
  final VoidCallback onTap;

  const _TrainingCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: depthDecoration(radius: 15, elevation: 1.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        color.withValues(alpha: 0.32),
                        color.withValues(alpha: 0.1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: color.withValues(alpha: 0.55), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: color, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.bg.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: color.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              badge,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
