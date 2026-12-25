import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/pgn_codec.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../widgets/buffer_sheet.dart';

class HistoryScreen extends StatelessWidget {
  final void Function(ParsedPgn parsed, bool autoAnalyze) onOpenSavedGame;
  final void Function(String fen)? onPlayFromFen;

  const HistoryScreen({
    super.key,
    required this.onOpenSavedGame,
    this.onPlayFromFen,
  });

  @override
  Widget build(BuildContext context) {
    final storage = StorageService.instance;
    return ValueListenableBuilder<AppSettings>(
      valueListenable: storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        return ValueListenableBuilder<List<SavedGameRecord>>(
          valueListenable: storage.history,
          builder: (_, games, _) {
            return SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.navHistory} (${games.length})',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                        ),
                        ValueListenableBuilder<List<BufferEntry>>(
                          valueListenable: storage.buffer,
                          builder: (_, buf, _) => TextButton.icon(
                            onPressed: () => showBufferSheet(
                              context: context,
                              s: s,
                              onLoadEntry: (entry) {
                                if (entry.isFen) {
                                  onPlayFromFen?.call(entry.content);
                                } else {
                                  try {
                                    final parsed = PgnCodec.parse(entry.content);
                                    onOpenSavedGame(parsed, false);
                                  } catch (_) {}
                                }
                              },
                              onPlayFen: onPlayFromFen,
                            ),
                            icon: Badge(
                              isLabelVisible: buf.isNotEmpty,
                              label: Text('${buf.length}', style: const TextStyle(fontSize: 9)),
                              child: const Icon(Icons.inventory_2_outlined,
                                  color: AppColors.teal, size: 19),
                            ),
                            label: Text(
                              'Buffer',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: games.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                s.noSavedGames,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.textSecondary, height: 1.5),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: games.length,
                            itemBuilder: (_, idx) {
                              final g = games[idx];
                              final dateStr =
                                  '${g.date.day.toString().padLeft(2, '0')}.${g.date.month.toString().padLeft(2, '0')}.${g.date.year}.';
                              final badgeColor = g.result == '1-0'
                                  ? AppColors.accentBright
                                  : (g.result == '0-1' ? AppColors.danger : AppColors.textSecondary);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  leading: Container(
                                    width: 48,
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        g.result,
                                        style: TextStyle(
                                          color: badgeColor,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    '${g.whiteName} vs ${g.blackName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                  ),
                                  subtitle: Text(
                                    '${g.termination} · ${g.moveCount} ${s.hr ? "pot." : "mv"} · $dateStr${g.chess960 ? " · 960" : ""}',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'review') {
                                        try {
                                          final parsed = PgnCodec.parse(g.pgn);
                                          onOpenSavedGame(parsed, true);
                                        } catch (_) {}
                                      } else if (action == 'buffer') {
                                        final messenger = ScaffoldMessenger.of(context);
                                        await storage.saveToBuffer(
                                          type: 'pgn',
                                          content: g.pgn,
                                          label: '${g.whiteName} vs ${g.blackName} (${g.result})',
                                        );
                                        messenger.showSnackBar(
                                          SnackBar(content: Text(s.savedToBuffer)),
                                        );
                                      } else if (action == 'share') {
                                        SoundService.instance.shareText(g.pgn, title: 'Chess trAIner PGN');
                                      } else if (action == 'delete') {
                                        storage.deleteGame(g.id);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(value: 'review', child: Text(s.openInReview)),
                                      PopupMenuItem(
                                        value: 'buffer',
                                        child: Text(s.savePgnToBuffer),
                                      ),
                                      PopupMenuItem(value: 'share', child: Text('${s.share} PGN')),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text(s.delete, style: const TextStyle(color: AppColors.danger)),
                                      ),
                                    ],
                                  ),
                                  onTap: () {
                                    try {
                                      final parsed = PgnCodec.parse(g.pgn);
                                      onOpenSavedGame(parsed, false);
                                    } catch (_) {}
                                  },
                                ),
                              );
                            },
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
