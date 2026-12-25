import 'dart:math';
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
  bool _sortByEco = false;
  String? _highlightUci;

  // Drill-from-move-1 state
  EcoOpeningInfo? _drillTarget;
  int _drillStep = 0;
  Side _drillSide = Side.white;
  String? _drillAlert;
  bool _drillAlertError = false;
  bool _drillComplete = false;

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

  Future<void> _startDrill(EcoOpeningInfo target, {Side side = Side.white}) async {
    final hr = _storage.settings.value.isCroatian;
    setState(() {
      _drillTarget = target;
      _drillSide = side;
      _drillStep = 0;
      _drillComplete = false;
      _drillAlertError = false;
      _movesSan = [];
      _selectedLabel = '${target.eco} · ${target.name}';
      _highlightUci = null;
      _drillAlert = hr
          ? '🎯 Trening od 1. poteza: ${target.name} (${side == Side.white ? "Bijeli" : "Crni"})'
          : '🎯 Drilling from move 1: ${target.name} (${side == Side.white ? "White" : "Black"})';
    });

    if (side == Side.black && target.movesSan.isNotEmpty) {
      await _playDrillOpponentMove();
    }
  }

  Future<void> _playDrillOpponentMove() async {
    final target = _drillTarget;
    if (target == null || _drillStep >= target.movesSan.length) return;
    await Future<void>.delayed(const Duration(milliseconds: 380));
    if (!mounted || _drillTarget == null) return;
    final expectedSan = target.movesSan[_drillStep];
    final p = _pos;
    final mv = p.parseSan(expectedSan);
    if (mv == null) return;
    final played = p.makeMove(mv);
    SoundService.instance.playMove(capture: played.captured != null, check: played.isCheck);
    SoundService.instance.speak(SoundService.instance.describeMove(played));
    setState(() {
      _movesSan = [..._movesSan, played.san];
      _drillStep++;
      if (_drillStep >= target.movesSan.length) {
        _drillComplete = true;
        _drillAlertError = false;
        _drillAlert = _storage.settings.value.isCroatian
            ? '✅ Bravo! Savladao si cijelu liniju otvaranja!'
            : '✅ Well done! You completed the full opening line!';
        SoundService.instance.playPuzzleOk();
      }
    });
  }

  void _handleBoardMove(ChessMove mv) async {
    final p = _pos;
    final played = p.makeMove(mv);
    final hr = _storage.settings.value.isCroatian;

    // Drill-from-move-1 strict deviation warning!
    final target = _drillTarget;
    if (target != null && !_drillComplete && _drillStep < target.movesSan.length) {
      final expectedSan = target.movesSan[_drillStep];
      final cleanPlayed = played.san.replaceAll('+', '').replaceAll('#', '');
      final cleanExpected = expectedSan.replaceAll('+', '').replaceAll('#', '');
      if (cleanPlayed != cleanExpected) {
        SoundService.instance.playBlunder();
        final expMove = _pos.parseSan(expectedSan);
        final msg = hr
            ? '⚠ Skrenuo si s otvaranja! Odigrao si ${played.san}, a za "${target.name}" treba igrati $expectedSan!'
            : '⚠ Off-book! You played ${played.san}, expected $expectedSan for "${target.name}"!';
        SoundService.instance.speak(msg);
        setState(() {
          _drillAlertError = true;
          _drillAlert = msg;
          _highlightUci = expMove?.toBoardUci;
        });
        return;
      }

      SoundService.instance.playMove(capture: played.captured != null, check: played.isCheck);
      SoundService.instance.speak(SoundService.instance.describeMove(played));
      setState(() {
        _movesSan = [..._movesSan, played.san];
        _drillStep++;
        _drillAlertError = false;
        _highlightUci = null;
        if (_drillStep >= target.movesSan.length) {
          _drillComplete = true;
          _drillAlert = hr
              ? '✅ Bravo! Savladao si cijelu liniju otvaranja!'
              : '✅ Well done! You completed the full opening line!';
          SoundService.instance.playPuzzleOk();
        } else {
          _drillAlert = hr
              ? '✓ Točno! ($_drillStep/${target.movesSan.length})'
              : '✓ Correct! ($_drillStep/${target.movesSan.length})';
        }
      });
      if (!_drillComplete) {
        await _playDrillOpponentMove();
      }
      return;
    }

    // Normal exploration mode
    SoundService.instance.playMove(capture: played.captured != null, check: played.isCheck);
    SoundService.instance.speak(SoundService.instance.describeMove(played));
    setState(() {
      _movesSan = [..._movesSan, played.san];
      _highlightUci = null;
      final info = _db.identifyBySanMoves(_movesSan);
      _selectedLabel = info != null ? '${info.eco} · ${info.name}' : _movesSan.join(' ');
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        final hr = settings.isCroatian;
        final pos = _pos;
        final last = _lastPlayed;

        final filtered = _db.allEcoOpenings.where((o) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return o.name.toLowerCase().contains(q) ||
              o.eco.toLowerCase().contains(q) ||
              o.movesSan.join(' ').toLowerCase().contains(q);
        }).toList();

        if (_sortByEco) {
          filtered.sort((a, b) {
            final ecoCmp = a.eco.compareTo(b.eco);
            return ecoCmp != 0 ? ecoCmp : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        }

        final arrows = <BoardArrow>[];
        if (_highlightUci != null) {
          final m = pos.parseUci(_highlightUci!);
          if (m != null) {
            arrows.add(BoardArrow(
              from: m.from,
              to: m.to,
              colorArgb: _drillAlertError ? 0xEE4CAF50 : 0xDDE9C46A,
              thickness: 1.1,
            ));
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              '${s.openingExplorer} (${_db.allEcoOpenings.length})',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  widget.onPlayFromOpening(pos.fen);
                  Navigator.pop(context);
                },
                child: Text(s.playFromHere, style: const TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          body: SafeArea(
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Fixed chessboard always visible at top!
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LayoutBuilder(
                              builder: (_, c) {
                                final maxBoard =
                                    min(c.maxWidth, MediaQuery.of(context).size.height * 0.36);
                                return Center(
                                  child: SizedBox(
                                    width: maxBoard,
                                    height: maxBoard,
                                    child: ChessBoardWidget(
                                      position: pos,
                                      orientation: _drillTarget != null ? _drillSide : Side.white,
                                      theme: BoardThemeConfig.byId(settings.boardThemeId),
                                      pieceStyle: PieceStyle.byId(settings.pieceStyleId),
                                      showCoords: settings.showCoords,
                                      interactive: true,
                                      lastMoveFrom: last?.move.from,
                                      lastMoveTo: last?.move.to,
                                      arrows: arrows,
                                      onMove: _handleBoardMove,
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (_drillAlert != null) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _drillAlertError
                                      ? AppColors.danger.withValues(alpha: 0.22)
                                      : (_drillComplete
                                          ? AppColors.accent.withValues(alpha: 0.22)
                                          : AppColors.surfaceHigh),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _drillAlertError
                                        ? AppColors.danger
                                        : (_drillComplete ? AppColors.accent : AppColors.gold),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _drillAlert!,
                                        style: const TextStyle(
                                            fontSize: 11.5, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    if (_drillTarget != null)
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.close_rounded, size: 17),
                                        onPressed: () => setState(() {
                                          _drillTarget = null;
                                          _drillAlert = null;
                                          _highlightUci = null;
                                        }),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                            Row(
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.first_page_rounded),
                                  onPressed: _movesSan.isNotEmpty
                                      ? () => setState(() {
                                            _movesSan = [];
                                            _drillStep = 0;
                                            _drillComplete = false;
                                            _drillTarget = null;
                                            _drillAlert = null;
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
                                                : (_movesSan.isEmpty
                                                    ? 'Startpos'
                                                    : _movesSan.join(' '));
                                          })
                                      : null,
                                ),
                                Expanded(
                                  child: Text(
                                    _selectedLabel,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: AppColors.gold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    onChanged: (v) => setState(() => _query = v),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 8),
                                      hintText: '${filtered.length} ECO (A–Z)...',
                                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                                      filled: true,
                                      fillColor: AppColors.surface,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: const BorderSide(color: AppColors.border),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                ChoiceChip(
                                  label: Text(_sortByEco ? 'ECO' : 'A–Z',
                                      style: const TextStyle(
                                          fontSize: 11.5, fontWeight: FontWeight.w700)),
                                  selected: !_sortByEco,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => setState(() => _sortByEco = !_sortByEco),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          itemCount: filtered.length + 1,
                          itemBuilder: (_, idx) {
                            if (idx == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: OpeningBookPanel(
                                  position: pos,
                                  playedSanMoves: _movesSan,
                                  hr: hr,
                                  allowPlayMove: true,
                                  onHighlightUci: (u) => setState(() => _highlightUci = u),
                                  onSelectMove: _handleBoardMove,
                                ),
                              );
                            }
                            final o = filtered[idx - 1];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 5),
                              child: ListTile(
                                dense: true,
                                leading: Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
                                  o.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                                subtitle: Text(
                                  o.movesSan.join(' '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11, color: AppColors.textSecondary),
                                ),
                                trailing: IconButton(
                                  tooltip: s.drillFromStart,
                                  icon: const Icon(Icons.flag_circle_rounded,
                                      color: AppColors.accentBright, size: 22),
                                  onPressed: () {
                                    showDialog<void>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        backgroundColor: AppColors.surface,
                                        title: Text(s.drillFromStart),
                                        content: Text(
                                            '${o.eco} · ${o.name}\n${o.movesSan.join(' ')}'),
                                        actions: [
                                          TextButton(
                                            onPressed: () {
                                              Navigator.pop(ctx);
                                              _startDrill(o, side: Side.white);
                                            },
                                            child: Text(s.white),
                                          ),
                                          ElevatedButton(
                                            onPressed: () {
                                              Navigator.pop(ctx);
                                              _startDrill(o, side: Side.black);
                                            },
                                            child: Text(s.black),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                                onTap: () => setState(() {
                                  _drillTarget = null;
                                  _drillAlert = null;
                                  _movesSan = List<String>.from(o.movesSan);
                                  _selectedLabel = '${o.eco} · ${o.name}';
                                  _highlightUci = null;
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
