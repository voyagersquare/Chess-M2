import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../data/opening_database_service.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/opening_book_panel.dart';

class OpeningExplorerScreen extends StatefulWidget {
  final void Function(String fen) onPlayFromOpening;

  const OpeningExplorerScreen({super.key, required this.onPlayFromOpening});

  @override
  State<OpeningExplorerScreen> createState() => _OpeningExplorerScreenState();
}

class _OpeningExplorerScreenState extends State<OpeningExplorerScreen> {
  final _storage = StorageService.instance;
  final _db = OpeningDatabaseService.instance;

  List<String> _movesSan = [];
  String _selectedLabel = 'Startpos';
  String _query = '';
  bool _loaded = false;
  String? _highlightUci;

  @override
  void initState() {
    super.initState();
    _db.ensureLoaded().then((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  ChessPosition get _pos {
    final p = ChessPosition.initial();
    for (final san in _movesSan) {
      final m = p.parseSan(san);
      if (m == null) break;
      p.makeMove(m);
    }
    return p;
  }

  PlayedMove? get _lastPlayed {
    if (_movesSan.isEmpty) return null;
    final p = ChessPosition.initial();
    PlayedMove? last;
    for (final san in _movesSan) {
      final m = p.parseSan(san);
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
        final pos = _pos;
        final last = _lastPlayed;
        final filtered = _db.allEcoOpenings.where((o) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return o.name.toLowerCase().contains(q) || o.eco.toLowerCase().contains(q);
        }).take(60).toList();

        final arrows = <BoardArrow>[];
        if (_highlightUci != null) {
          final m = pos.parseUci(_highlightUci!);
          if (m != null) {
            arrows.add(BoardArrow(from: m.from, to: m.to, colorArgb: 0xDDE9C46A, thickness: 1.05));
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text('${s.openingExplorer} (${_db.allEcoOpenings.length})'),
            actions: [
              TextButton(
                onPressed: () {
                  widget.onPlayFromOpening(pos.fen);
                  Navigator.pop(context);
                },
                child: Text(s.playFromHere, style: const TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
          body: SafeArea(
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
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
                          interactive: true,
                          lastMoveFrom: last?.move.from,
                          lastMoveTo: last?.move.to,
                          arrows: arrows,
                          onMove: (mv) {
                            final played = pos.makeMove(mv);
                            SoundService.instance.playMove(capture: played.captured != null);
                            setState(() {
                              _movesSan = [..._movesSan, played.san];
                              _highlightUci = null;
                              final info = _db.identifyBySanMoves(_movesSan);
                              _selectedLabel = info != null ? '${info.eco} · ${info.name}' : _movesSan.join(' ');
                            });
                          },
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.first_page_rounded),
                              onPressed: _movesSan.isNotEmpty
                                  ? () => setState(() {
                                        _movesSan = [];
                                        _selectedLabel = 'Startpos';
                                        _highlightUci = null;
                                      })
                                  : null,
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chevron_left_rounded),
                              onPressed: _movesSan.isNotEmpty
                                  ? () => setState(() {
                                        _movesSan = _movesSan.sublist(0, _movesSan.length - 1);
                                        _highlightUci = null;
                                        final info = _db.identifyBySanMoves(_movesSan);
                                        _selectedLabel = info != null
                                            ? '${info.eco} · ${info.name}'
                                            : (_movesSan.isEmpty ? 'Startpos' : _movesSan.join(' '));
                                      })
                                  : null,
                            ),
                            Expanded(
                              child: Text(
                                _selectedLabel,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.gold),
                              ),
                            ),
                          ],
                        ),
                        OpeningBookPanel(
                          position: pos,
                          playedSanMoves: _movesSan,
                          hr: hr,
                          allowPlayMove: true,
                          onHighlightUci: (u) => setState(() => _highlightUci = u),
                          onSelectMove: (mv) {
                            final played = pos.makeMove(mv);
                            SoundService.instance.playMove(capture: played.captured != null);
                            setState(() {
                              _movesSan = [..._movesSan, played.san];
                              _highlightUci = null;
                              final info = _db.identifyBySanMoves(_movesSan);
                              _selectedLabel = info != null ? '${info.eco} · ${info.name}' : _movesSan.join(' ');
                            });
                          },
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: hr ? 'Traži među 3.865 ECO otvaranja...' : 'Search 3,865 ECO openings...',
                            prefixIcon: const Icon(Icons.search_rounded, size: 18),
                            filled: true,
                            fillColor: AppColors.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: AppColors.border),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...filtered.map((o) => Card(
                              margin: const EdgeInsets.only(bottom: 5),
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
                                title: Text(o.name,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                                subtitle: Text(o.movesSan.join(' '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                onTap: () => setState(() {
                                  _movesSan = List<String>.from(o.movesSan);
                                  _selectedLabel = '${o.eco} · ${o.name}';
                                  _highlightUci = null;
                                }),
                              ),
                            )),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }
}
