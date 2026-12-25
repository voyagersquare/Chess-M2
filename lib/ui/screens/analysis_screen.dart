import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../core/pgn_codec.dart';
import '../../data/famous_games_loader.dart';
import '../../data/modern_players_service.dart';
import '../../data/opening_database_service.dart';
import '../../data/storage_service.dart';
import '../../engine/coach_analyzer.dart';
import '../../engine/engine_models.dart';
import '../../engine/stockfish_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';
import '../widgets/buffer_sheet.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/coach_banner.dart';
import '../widgets/eval_bar.dart';
import '../widgets/eval_chart.dart';
import '../widgets/move_list_bar.dart';
import '../widgets/multi_pv_panel.dart';
import '../widgets/opening_book_panel.dart';

class AnalysisLoadRequest {
  final String initialFen;
  final bool chess960;
  final List<PlayedMove> moves;
  final String whiteName;
  final String blackName;
  final String result;
  final bool autoAnalyze;

  const AnalysisLoadRequest({
    required this.initialFen,
    this.chess960 = false,
    this.moves = const [],
    this.whiteName = 'White',
    this.blackName = 'Black',
    this.result = '*',
    this.autoAnalyze = false,
  });
}

class AnalysisScreen extends StatefulWidget {
  final ValueNotifier<AnalysisLoadRequest?> loadNotifier;
  final void Function(String fen, bool chess960) onPlayFromHere;

  const AnalysisScreen({
    super.key,
    required this.loadNotifier,
    required this.onPlayFromHere,
  });

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  final _sf = StockfishService.instance;
  final _storage = StorageService.instance;

  String _initialFen = ChessPosition.startFen;
  bool _chess960 = false;
  List<PlayedMove> _moves = [];
  int _plyIndex = -1;
  Side _orientation = Side.white;
  String _whiteName = 'White';
  String _blackName = 'Black';
  String _result = '*';

  EngineEvaluation? _liveEval;
  GameReviewReport? _report;
  bool _analyzingGame = false;
  double _progress = 0.0;
  bool _autoPlaying = false;
  Timer? _autoPlayTimer;
  int _evalToken = 0;
  PvLine? _highlightedLine;

  @override
  void initState() {
    super.initState();
    widget.loadNotifier.addListener(_onLoadRequest);
    if (widget.loadNotifier.value != null) {
      _onLoadRequest();
    } else {
      _evaluateCurrent();
    }
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    widget.loadNotifier.removeListener(_onLoadRequest);
    super.dispose();
  }

  void _onLoadRequest() {
    final req = widget.loadNotifier.value;
    if (req == null) return;
    widget.loadNotifier.value = null;
    _stopAutoPlay();
    setState(() {
      _initialFen = req.initialFen;
      _chess960 = req.chess960;
      _moves = List<PlayedMove>.from(req.moves);
      _plyIndex = req.moves.isNotEmpty ? 0 : -1;
      _whiteName = req.whiteName;
      _blackName = req.blackName;
      _result = req.result;
      _report = null;
      _highlightedLine = null;
      _liveEval = null;
    });
    if (req.autoAnalyze && _moves.isNotEmpty) {
      _runFullGameReview();
    } else {
      _evaluateCurrent();
    }
  }

  ChessPosition get _currentPos {
    if (_plyIndex < 0 || _moves.isEmpty) {
      return ChessPosition.fromFen(_initialFen, chess960: _chess960);
    }
    return ChessPosition.fromFen(_moves[_plyIndex].fenAfter, chess960: _chess960);
  }

  MoveReviewItem? get _currentReviewItem {
    final rep = _report;
    if (rep == null || _plyIndex < 0 || _plyIndex >= rep.items.length) return null;
    return rep.items[_plyIndex];
  }

  Future<void> _evaluateCurrent() async {
    final token = ++_evalToken;
    final pos = _currentPos;
    try {
      final ev = await _sf.evaluatePosition(
        fen: pos.fen,
        chess960: _chess960,
        multiPv: 3,
        movetimeMs: 900,
        onUpdate: (partial) {
          if (!mounted || token != _evalToken) return;
          setState(() => _liveEval = partial);
        },
      );
      if (!mounted || token != _evalToken) return;
      setState(() => _liveEval = ev);
    } catch (_) {}
  }

  Future<void> _runFullGameReview() async {
    if (_moves.isEmpty || _analyzingGame) return;
    _stopAutoPlay();
    _evalToken++;
    setState(() {
      _analyzingGame = true;
      _progress = 0.0;
      _report = null;
    });

    try {
      final evals = <EngineEvaluation>[];
      final startEv = await _sf.evaluatePosition(
        fen: _initialFen,
        chess960: _chess960,
        multiPv: 3,
        movetimeMs: 280,
      );
      evals.add(startEv);

      final items = <MoveReviewItem>[];
      for (var i = 0; i < _moves.length; i++) {
        if (!mounted || !_analyzingGame) return;
        final m = _moves[i];
        final evAfter = await _sf.evaluatePosition(
          fen: m.fenAfter,
          chess960: _chess960,
          multiPv: 3,
          movetimeMs: 280,
        );
        evals.add(evAfter);
        final posBefore = ChessPosition.fromFen(m.fenBefore, chess960: _chess960);
        final isBook = !_chess960 &&
            OpeningDatabaseService.instance.isBookMove(posBefore, m.move.toBoardUci);
        items.add(CoachAnalyzer.buildMoveReview(
          move: m,
          evalBefore: evals[i],
          evalAfter: evAfter,
          chess960: _chess960,
          isBookMove: isBook,
        ));
        setState(() => _progress = (i + 1) / _moves.length);
      }

      if (!mounted) return;
      setState(() {
        _report = CoachAnalyzer.buildReport(
          items: items,
          engineName: _sf.status.value.engineName,
        );
        _analyzingGame = false;
        _plyIndex = items.isNotEmpty ? 0 : -1;
      });
      _evaluateCurrent();
    } catch (_) {
      if (mounted) setState(() => _analyzingGame = false);
    }
  }

  void _stepTo(int idx) {
    final clamped = idx.clamp(-1, _moves.length - 1);
    if (clamped == _plyIndex) return;
    setState(() {
      _plyIndex = clamped;
      _highlightedLine = null;
    });
    if (clamped >= 0) {
      final m = _moves[clamped];
      SoundService.instance.playMove(
        capture: m.captured != null,
        check: m.isCheck,
        castle: m.move.isCastle,
      );
    }
    _evaluateCurrent();
  }

  void _toggleAutoPlay() {
    if (_autoPlaying) {
      _stopAutoPlay();
      return;
    }
    if (_moves.isEmpty) return;
    setState(() => _autoPlaying = true);
    _autoPlayTimer = Timer.periodic(const Duration(milliseconds: 1100), (_) {
      if (_plyIndex >= _moves.length - 1) {
        _stopAutoPlay();
        return;
      }
      _stepTo(_plyIndex + 1);
    });
  }

  void _stopAutoPlay() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (mounted && _autoPlaying) setState(() => _autoPlaying = false);
  }

  void _onExploreMove(ChessMove move) {
    final pos = _currentPos;
    try {
      final played = pos.makeMove(move);
      final trimmed = _plyIndex >= 0 ? _moves.sublist(0, _plyIndex + 1) : <PlayedMove>[];
      trimmed.add(played);
      setState(() {
        _moves = trimmed;
        _plyIndex = trimmed.length - 1;
        _report = null;
        _highlightedLine = null;
      });
      SoundService.instance.playMove(
        capture: played.captured != null,
        check: played.isCheck,
        castle: played.move.isCastle,
      );
      _evaluateCurrent();
    } catch (_) {}
  }

  Future<void> _showFamousGamesSheet(AppStrings s) async {
    final all = await FamousGamesLoader.instance.loadAll();
    if (!mounted) return;
    final hr = _storage.settings.value.isCroatian;
    String query = '';
    String colFilter = 'all';
    List<FamousGameEntry> liveGames = [];
    bool searchingOnline = false;
    String onlineStatus = '';

    Future<void> searchOnline(
      String username,
      StateSetter setSheet, {
      bool lichess = false,
    }) async {
      final clean = username.trim();
      if (clean.isEmpty) return;
      setSheet(() {
        searchingOnline = true;
        onlineStatus = hr
            ? 'Tražim "$clean" (${lichess ? "Lichess" : "Chess.com"})...'
            : 'Searching "$clean" (${lichess ? "Lichess" : "Chess.com"})...';
      });
      final found = lichess
          ? await ModernPlayersService.instance.fetchLichessPlayer(clean, limit: 25)
          : await ModernPlayersService.instance.fetchChessComPlayer(clean, limit: 25);
      setSheet(() {
        searchingOnline = false;
        liveGames = found;
        onlineStatus = found.isEmpty
            ? (hr ? 'Nema rezultata na ${lichess ? "Lichess" : "Chess.com"}.' : 'No online games found.')
            : '${found.length} online (${lichess ? "Lichess" : "Chess.com"})';
      });
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final filteredOffline = all.where((g) {
            if (colFilter != 'all' && g.collection != colFilter) return false;
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return g.title.toLowerCase().contains(q) ||
                g.white.toLowerCase().contains(q) ||
                g.black.toLowerCase().contains(q) ||
                g.colMatch(q) ||
                g.eco.toLowerCase().contains(q) ||
                g.year.contains(q);
          }).toList();
          final shown = liveGames.isNotEmpty ? liveGames : filteredOffline;

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.84,
            maxChildSize: 0.95,
            minChildSize: 0.5,
            builder: (_, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '🏆 ${s.famousGames} (${shown.length})',
                        style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final c in const [
                              ('all', 'All'),
                              ('Hikaru Nakamura', 'Nakamura'),
                              ('Magnus Carlsen', 'Carlsen'),
                              ('Fabiano Caruana', 'Caruana'),
                              ('Alireza Firouzja', 'Firouzja'),
                              ('Gukesh D', 'Gukesh'),
                              ('Ian Nepomniachtchi', 'Nepo'),
                              ('Immortal Classics', 'Classics'),
                              ('Mikhail Tal', 'Tal'),
                              ('Bobby Fischer', 'Fischer'),
                              ('Max Euwe', 'Euwe'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 5),
                                child: ChoiceChip(
                                  label: Text(
                                    c.$1 == 'all' ? 'All (${all.length})' : c.$2,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  selected: liveGames.isEmpty && colFilter == c.$1,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => setSheet(() {
                                    liveGames = [];
                                    onlineStatus = '';
                                    colFilter = c.$1;
                                  }),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              onChanged: (v) => setSheet(() {
                                query = v;
                                if (v.isEmpty) liveGames = [];
                              }),
                              onSubmitted: (v) => searchOnline(v, setSheet),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Nakamura, Carlsen, Gukesh, username...',
                                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                                filled: true,
                                fillColor: AppColors.surfaceHigh,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(color: AppColors.border),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            tooltip: 'Search Chess.com Online',
                            icon: const Icon(Icons.public_rounded, size: 18),
                            onPressed: query.trim().isEmpty
                                ? null
                                : () => searchOnline(query, setSheet, lichess: false),
                          ),
                          const SizedBox(width: 4),
                          IconButton.filledTonal(
                            tooltip: 'Search Lichess Online',
                            icon: const Icon(Icons.cloud_download_rounded, size: 18),
                            onPressed: query.trim().isEmpty
                                ? null
                                : () => searchOnline(query, setSheet, lichess: true),
                          ),
                        ],
                      ),
                      if (searchingOnline)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: LinearProgressIndicator(minHeight: 3),
                        ),
                      if (onlineStatus.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(onlineStatus,
                              style: const TextStyle(fontSize: 11, color: AppColors.accentBright)),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: shown.length,
                    itemBuilder: (_, idx) {
                      final g = shown[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          leading: Container(
                            width: 44,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Center(
                              child: Text(
                                g.result,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                  color: AppColors.gold,
                                ),
                              ),
                            ),
                          ),
                          title: Text(
                            g.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                          subtitle: Text(
                            '${g.event}${g.year.isNotEmpty ? " · ${g.year}" : ""}${g.eco.isNotEmpty ? " · ${g.eco}" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                          onTap: () {
                            try {
                              final parsed = PgnCodec.parse(g.pgn);
                              _stopAutoPlay();
                              setState(() {
                                _initialFen = parsed.initialFen;
                                _chess960 = parsed.chess960;
                                _moves = parsed.moves;
                                _plyIndex = -1;
                                _whiteName = g.white;
                                _blackName = g.black;
                                _result = g.result;
                                _report = null;
                                _highlightedLine = null;
                              });
                              Navigator.pop(ctx);
                              _evaluateCurrent();
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text('PGN error: $e'),
                                    backgroundColor: AppColors.danger),
                              );
                            }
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
      ),
    );
  }

  String _buildCurrentPgn() {
    final comments = <int, String>{};
    if (_report != null) {
      for (final item in _report!.items) {
        comments[item.ply] =
            '${(item.evalAfterCp / 100.0).toStringAsFixed(2)} ${item.classification.symbol}';
      }
    }
    return PgnCodec.export(
      whiteName: _whiteName,
      blackName: _blackName,
      moves: _moves,
      result: _result,
      initialFen: _initialFen,
      chess960: _chess960,
      evalCommentsByPly: comments.isNotEmpty ? comments : null,
    );
  }

  Future<void> _saveCurrentFenToBuffer(AppStrings s) async {
    final label = _moves.isNotEmpty
        ? '$_whiteName vs $_blackName (${(_plyIndex + 2) ~/ 2}.)'
        : 'FEN pozicija';
    await _storage.saveToBuffer(
      type: 'fen',
      content: _currentPos.fen,
      label: label,
    );
  }

  Future<void> _saveCurrentPgnToBuffer(AppStrings s) async {
    final pgn = _buildCurrentPgn();
    final label = '$_whiteName vs $_blackName ($_result)';
    await _storage.saveToBuffer(
      type: 'pgn',
      content: pgn,
      label: label,
    );
  }

  void _applyFenOrPgn(String rawText, {bool saveToBuffer = false}) {
    final text = rawText.trim();
    if (text.isEmpty) return;
    final isFen = !text.contains('[') &&
        text.split('/').length == 8 &&
        text.split(RegExp(r'\s+')).length >= 4;
    if (isFen) {
      final pos = ChessPosition.fromFen(text);
      _stopAutoPlay();
      setState(() {
        _initialFen = pos.fen;
        _chess960 = pos.chess960;
        _moves = [];
        _plyIndex = -1;
        _report = null;
        _highlightedLine = null;
      });
      if (saveToBuffer) {
        _storage.saveToBuffer(type: 'fen', content: pos.fen, label: 'FEN');
      }
    } else {
      final parsed = PgnCodec.parse(text);
      _stopAutoPlay();
      setState(() {
        _initialFen = parsed.initialFen;
        _chess960 = parsed.chess960;
        _moves = parsed.moves;
        _plyIndex = parsed.moves.isNotEmpty ? 0 : -1;
        _whiteName = parsed.headers['White'] ?? 'White';
        _blackName = parsed.headers['Black'] ?? 'Black';
        _result = parsed.result;
        _report = null;
        _highlightedLine = null;
      });
      if (saveToBuffer) {
        _storage.saveToBuffer(
          type: 'pgn',
          content: text,
          label: '$_whiteName vs $_blackName ($_result)',
        );
      }
    }
    _evaluateCurrent();
  }

  void _openBufferSheet(AppStrings s) {
    showBufferSheet(
      context: context,
      s: s,
      onLoadEntry: (entry) {
        try {
          _applyFenOrPgn(entry.content, saveToBuffer: false);
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.danger),
          );
        }
      },
      onPlayFen: (fen) => widget.onPlayFromHere(fen, _chess960),
      onSaveCurrentFen: () => _saveCurrentFenToBuffer(s),
      onSaveCurrentPgn: _moves.isNotEmpty ? () => _saveCurrentPgnToBuffer(s) : null,
    );
  }

  void _showImportDialog(AppStrings s) {
    final ctrl = TextEditingController();
    bool alsoSave = true;
    final latestFen = _storage.latestFenEntry;
    final latestPgn = _storage.latestPgnEntry;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(s.importFenPgn),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (latestFen != null || latestPgn != null) ...[
                  Text(
                    s.hr ? 'Brzi uvoz iz internog Buffera:' : 'Quick load from in-app Buffer:',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentBright,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (latestFen != null)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.inventory_2_outlined,
                              size: 15, color: AppColors.teal),
                          label: Text(
                            s.hr ? 'Zadnji FEN' : 'Latest FEN',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            try {
                              _applyFenOrPgn(latestFen.content);
                              Navigator.pop(ctx);
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text('Error: $e'),
                                    backgroundColor: AppColors.danger),
                              );
                            }
                          },
                        ),
                      if (latestPgn != null)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.inventory_2_outlined,
                              size: 15, color: AppColors.gold),
                          label: Text(
                            s.hr ? 'Zadnji PGN' : 'Latest PGN',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            try {
                              _applyFenOrPgn(latestPgn.content);
                              Navigator.pop(ctx);
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text('Error: $e'),
                                    backgroundColor: AppColors.danger),
                              );
                            }
                          },
                        ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.list_alt_rounded, size: 15),
                        label: Text(
                          '${s.bufferTitle} (${_storage.buffer.value.length})',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openBufferSheet(s);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: ctrl,
                  maxLines: 6,
                  decoration: InputDecoration(
                    hintText: s.pasteHint,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    filled: true,
                    fillColor: AppColors.surfaceHigh,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () {
                        final last = _storage.latestBufferEntry;
                        if (last != null) {
                          ctrl.text = last.content;
                        }
                      },
                      icon: const Icon(Icons.inventory_2_outlined, size: 15),
                      label: Text(s.hr ? 'Iz Buffera' : 'From Buffer',
                          style: const TextStyle(fontSize: 11.5)),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null && data!.text!.trim().isNotEmpty) {
                          ctrl.text = data.text!.trim();
                        }
                      },
                      icon: const Icon(Icons.content_paste_rounded, size: 15),
                      label: Text(s.hr ? 'OS međuspr.' : 'OS Paste',
                          style: const TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: alsoSave,
                  onChanged: (v) => setDlg(() => alsoSave = v ?? true),
                  title: Text(
                    s.hr ? 'Spremi i u interni Buffer' : 'Also save to in-app Buffer',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
            ElevatedButton(
              onPressed: () {
                final text = ctrl.text.trim();
                if (text.isEmpty) return;
                try {
                  _applyFenOrPgn(text, saveToBuffer: alsoSave);
                  Navigator.pop(ctx);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.danger),
                  );
                }
              },
              child: Text(s.loadPosition),
            ),
          ],
        ),
      ),
    );
  }

  List<BoardArrow> _buildArrows(AppSettings settings) {
    final arrows = <BoardArrow>[];
    final pos = _currentPos;
    if (_highlightedLine != null) {
      final m = pos.parseUci(_highlightedLine!.bestMoveUci);
      if (m != null) {
        arrows.add(BoardArrow(from: m.from, to: m.to, colorArgb: 0xEE26C6DA, thickness: 1.15));
      }
      return arrows;
    }
    if (!settings.showArrows) return arrows;
    final ev = _liveEval;
    if (ev != null && ev.fen == pos.fen) {
      const colors = [0xCC4CAF50, 0x9926C6DA, 0x88E9C46A];
      for (var i = 0; i < ev.lines.length && i < 3; i++) {
        final m = pos.parseUci(ev.lines[i].bestMoveUci);
        if (m != null) {
          arrows.add(BoardArrow(
            from: m.from,
            to: m.to,
            colorArgb: colors[i],
            thickness: i == 0 ? 1.05 : 0.72,
          ));
        }
      }
    }
    return arrows;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        final pos = _currentPos;
        final lastMove = (_plyIndex >= 0 && _plyIndex < _moves.length)
            ? _moves[_plyIndex]
            : null;
        final reviewItem = _currentReviewItem;
        final insight = CoachAnalyzer.explainCurrentPosition(
          pos: pos,
          eval: _liveEval,
          lastMoveReview: reviewItem,
          hr: settings.isCroatian,
        );

        final evalHistory = <int>[];
        if (_report != null && _report!.items.isNotEmpty) {
          evalHistory.add(_report!.items.first.evalBeforeCp);
          for (final item in _report!.items) {
            evalHistory.add(item.evalAfterCp);
          }
        }

        return SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Fixed Header with Famous Games button
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.navAnalyze,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                          if (_moves.isNotEmpty)
                            Text(
                              '$_whiteName vs $_blackName ($_result)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: s.famousGames,
                      icon: const Icon(Icons.emoji_events_outlined, color: AppColors.gold, size: 20),
                      onPressed: () => _showFamousGamesSheet(s),
                    ),
                    ValueListenableBuilder<List<BufferEntry>>(
                      valueListenable: _storage.buffer,
                      builder: (_, buf, _) => IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: s.bufferTitle,
                        icon: Badge(
                          isLabelVisible: buf.isNotEmpty,
                          label: Text('${buf.length}', style: const TextStyle(fontSize: 9)),
                          child: const Icon(Icons.inventory_2_outlined,
                              color: AppColors.teal, size: 20),
                        ),
                        onPressed: () => _openBufferSheet(s),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: s.importFenPgn,
                      icon: const Icon(Icons.file_upload_outlined, size: 20),
                      onPressed: () => _showImportDialog(s),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.file_download_outlined, size: 20),
                      onSelected: (v) async {
                        final messenger = ScaffoldMessenger.of(context);
                        if (v == 'buf_fen') {
                          await _saveCurrentFenToBuffer(s);
                          if (mounted) {
                            messenger.showSnackBar(SnackBar(content: Text(s.savedToBuffer)));
                          }
                        } else if (v == 'buf_pgn') {
                          await _saveCurrentPgnToBuffer(s);
                          if (mounted) {
                            messenger.showSnackBar(SnackBar(content: Text(s.savedToBuffer)));
                          }
                        } else if (v == 'open_buf') {
                          _openBufferSheet(s);
                        } else if (v == 'fen') {
                          await Clipboard.setData(ClipboardData(text: pos.fen));
                          if (mounted) {
                            messenger.showSnackBar(SnackBar(content: Text(s.copied)));
                          }
                        } else if (v == 'pgn') {
                          final pgn = _buildCurrentPgn();
                          await SoundService.instance.shareText(pgn, title: 'Chess trAIner PGN');
                        } else if (v == 'play') {
                          widget.onPlayFromHere(pos.fen, _chess960);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'buf_fen',
                          child: Row(
                            children: [
                              const Icon(Icons.bookmark_add_outlined,
                                  size: 18, color: AppColors.teal),
                              const SizedBox(width: 8),
                              Text(s.saveFenToBuffer),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'buf_pgn',
                          child: Row(
                            children: [
                              const Icon(Icons.bookmark_add_outlined,
                                  size: 18, color: AppColors.gold),
                              const SizedBox(width: 8),
                              Text(s.savePgnToBuffer),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'open_buf',
                          child: Row(
                            children: [
                              const Icon(Icons.inventory_2_outlined, size: 18),
                              const SizedBox(width: 8),
                              Text('${s.bufferTitle} (${_storage.buffer.value.length})'),
                            ],
                          ),
                        ),
                        PopupMenuItem(value: 'play', child: Text(s.playFromHere)),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'fen',
                          child: Text('${s.exportFen} (${s.hr ? "vanjski" : "OS"})'),
                        ),
                        PopupMenuItem(
                          value: 'pgn',
                          child: Text('${s.exportPgn} / ${s.share}'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Fixed Board + EvalBar + Replay Controls (NEVER scrolls away!)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EvalBar(eval: _liveEval, orientation: _orientation, horizontal: true),
                    const SizedBox(height: 3),
                    LayoutBuilder(
                      builder: (_, c) {
                        final maxBoard = min(c.maxWidth, MediaQuery.of(context).size.height * 0.44);
                        return Center(
                          child: SizedBox(
                            width: maxBoard,
                            height: maxBoard,
                            child: ChessBoardWidget(
                              position: pos,
                              orientation: _orientation,
                              theme: BoardThemeConfig.byId(settings.boardThemeId),
                              pieceStyle: PieceStyle.byId(settings.pieceStyleId),
                              showCoords: settings.showCoords,
                              showLegalMoves: settings.showLegalMoves,
                              interactive: true,
                              lastMoveFrom: lastMove?.move.from,
                              lastMoveTo: lastMove?.move.to,
                              lastMoveBadge: reviewItem?.classification,
                              arrows: _buildArrows(settings),
                              onMove: _onExploreMove,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.first_page_rounded),
                            onPressed: _plyIndex >= 0 ? () => _stepTo(-1) : null,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_left_rounded),
                            onPressed: _plyIndex >= 0 ? () => _stepTo(_plyIndex - 1) : null,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(_autoPlaying
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_fill_rounded),
                            color: AppColors.accentBright,
                            onPressed: _moves.isNotEmpty ? _toggleAutoPlay : null,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_right_rounded),
                            onPressed: _plyIndex < _moves.length - 1
                                ? () => _stepTo(_plyIndex + 1)
                                : null,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.last_page_rounded),
                            onPressed: _plyIndex < _moves.length - 1
                                ? () => _stepTo(_moves.length - 1)
                                : null,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.screen_rotation_alt_rounded, size: 19),
                            onPressed: () =>
                                setState(() => _orientation = _orientation.opposite),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
              // Scrollable analysis options panel
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_analyzingGame) ...[
                        LinearProgressIndicator(value: _progress),
                        const SizedBox(height: 4),
                        Text(
                          '${s.analyzingGame} ${(100 * _progress).round()}%',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (_moves.isNotEmpty) ...[
                        MoveListBar(
                          moves: _moves,
                          currentIndex: _plyIndex,
                          classificationsByPly: _report == null
                              ? const {}
                              : {
                                  for (final item in _report!.items)
                                    item.ply: item.classification,
                                },
                          onSelectIndex: _stepTo,
                        ),
                        const SizedBox(height: 6),
                      ] else ...[
                        OutlinedButton.icon(
                          onPressed: () => _showFamousGamesSheet(s),
                          icon: const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 18),
                          label: Text(s.famousGames),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (_moves.isNotEmpty && _report == null && !_analyzingGame) ...[
                        ElevatedButton.icon(
                          onPressed: _runFullGameReview,
                          icon: const Icon(Icons.auto_graph_rounded),
                          label: Text(s.runReview),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (_report != null) ...[
                        _AccuracyCard(report: _report!, s: s),
                        const SizedBox(height: 6),
                        EvalChart(
                          evalsCp: evalHistory,
                          currentPly: _plyIndex + 1,
                          onSelectPly: (ply) => _stepTo(ply - 1),
                        ),
                        if (_report!.turningPoints.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: _report!.turningPoints
                                .map((tp) => ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: Text(
                                        tp.classification.symbol,
                                        style: TextStyle(
                                          color: Color(tp.classification.colorArgb),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11,
                                        ),
                                      ),
                                      label: Text(
                                        '${(tp.ply + 1) ~/ 2}. ${tp.san}',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                      onPressed: () => _stepTo(tp.ply - 1),
                                    ))
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 6),
                      ],
                      CoachBanner(insight: insight, hr: settings.isCroatian),
                      const SizedBox(height: 6),
                      MultiPvPanel(
                        position: pos,
                        evaluation: _liveEval,
                        hr: settings.isCroatian,
                        onTapLine: (line) => setState(() => _highlightedLine =
                            _highlightedLine?.multiPv == line.multiPv ? null : line),
                      ),
                      const SizedBox(height: 6),
                      OpeningBookPanel(
                        position: pos,
                        playedSanMoves: _plyIndex < 0
                            ? const []
                            : _moves.take(_plyIndex + 1).map((m) => m.san).toList(),
                        hr: settings.isCroatian,
                        allowPlayMove: true,
                        onSelectMove: _onExploreMove,
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AccuracyCard extends StatelessWidget {
  final GameReviewReport report;
  final AppStrings s;
  const _AccuracyCard({required this.report, required this.s});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(s.white, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    Text(
                      '${report.whiteAccuracy.toStringAsFixed(1)}%',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
              Text(s.accuracy, style: const TextStyle(fontWeight: FontWeight.w700)),
              Expanded(
                child: Column(
                  children: [
                    Text(s.black, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    Text(
                      '${report.blackAccuracy.toStringAsFixed(1)}%',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: MoveClassification.values.map((c) {
              final wc = report.whiteCounts[c] ?? 0;
              final bc = report.blackCounts[c] ?? 0;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.symbol,
                    style: TextStyle(
                      color: Color(c.colorArgb),
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '$wc / $bc',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
