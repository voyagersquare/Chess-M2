import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../data/openings_data.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';
import '../widgets/chess_board_widget.dart';

class OpeningExplorerScreen extends StatefulWidget {
  final void Function(String fen) onPlayFromOpening;

  const OpeningExplorerScreen({super.key, required this.onPlayFromOpening});

  @override
  State<OpeningExplorerScreen> createState() => _OpeningExplorerScreenState();
}

class _OpeningExplorerScreenState extends State<OpeningExplorerScreen> {
  final _storage = StorageService.instance;
  OpeningEntry _selected = kOpeningsCatalog.first;
  int _ply = 0;
  String _query = '';

  ChessPosition get _pos {
    final p = ChessPosition.initial();
    for (var i = 0; i < _ply && i < _selected.movesSan.length; i++) {
      final m = p.parseSan(_selected.movesSan[i]);
      if (m == null) break;
      p.makeMove(m);
    }
    return p;
  }

  PlayedMove? get _lastPlayed {
    if (_ply == 0) return null;
    final p = ChessPosition.initial();
    PlayedMove? last;
    for (var i = 0; i < _ply && i < _selected.movesSan.length; i++) {
      final m = p.parseSan(_selected.movesSan[i]);
      if (m == null) break;
      last = p.makeMove(m);
    }
    return last;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.isCroatian);
        final hr = settings.isCroatian;
        final filtered = kOpeningsCatalog.where((o) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return o.name(hr).toLowerCase().contains(q) ||
              o.eco.toLowerCase().contains(q);
        }).toList();
        final pos = _pos;
        final last = _lastPlayed;

        return Scaffold(
          appBar: AppBar(title: Text(s.openingExplorer)),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ChessBoardWidget(
                        position: pos,
                        orientation: Side.white,
                        theme: BoardThemeConfig.byId(settings.boardThemeId),
                        pieceStyle: PieceStyle.byId(settings.pieceStyleId),
                        showCoords: settings.showCoords,
                        interactive: false,
                        lastMoveFrom: last?.move.from,
                        lastMoveTo: last?.move.to,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_left_rounded),
                            onPressed: _ply > 0
                                ? () {
                                    setState(() => _ply--);
                                    SoundService.instance.playMove();
                                  }
                                : null,
                          ),
                          Expanded(
                            child: Text(
                              '${_selected.eco} · ${_selected.name(hr)}',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_right_rounded),
                            onPressed: _ply < _selected.movesSan.length
                                ? () {
                                    setState(() => _ply++);
                                    SoundService.instance.playMove();
                                  }
                                : null,
                          ),
                        ],
                      ),
                      Text(
                        _selected.plan(hr),
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: SizedBox(
                                height: 8,
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: _selected.whiteWinPct,
                                      child: Container(color: const Color(0xFFF0F2EE)),
                                    ),
                                    Expanded(
                                      flex: _selected.drawPct,
                                      child: Container(color: const Color(0xFF7B8794)),
                                    ),
                                    Expanded(
                                      flex: _selected.blackWinPct,
                                      child: Container(color: const Color(0xFF282D30)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_selected.whiteWinPct}/${_selected.drawPct}/${_selected.blackWinPct}%',
                            style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              widget.onPlayFromOpening(pos.fen);
                              Navigator.pop(context);
                            },
                            child: Text(s.playFromHere, style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: hr ? 'Traži ECO ili naziv...' : 'Search ECO or name...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppColors.border),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final o = filtered[idx];
                      final sel = o.eco == _selected.eco && o.nameEn == _selected.nameEn;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 5),
                        color: sel
                            ? AppColors.accent.withValues(alpha: 0.16)
                            : AppColors.surface,
                        child: ListTile(
                          dense: true,
                          leading: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              o.eco,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                                color: AppColors.gold,
                              ),
                            ),
                          ),
                          title: Text(
                            o.name(hr),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          subtitle: Text(
                            o.movesSan.take(6).join(' '),
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                          onTap: () => setState(() {
                            _selected = o;
                            _ply = o.movesSan.length;
                          }),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
