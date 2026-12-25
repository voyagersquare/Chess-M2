import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess960.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../core/pgn_codec.dart';
import '../../data/storage_service.dart';
import '../../engine/coach_analyzer.dart';
import '../../engine/engine_models.dart';
import '../../engine/stockfish_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';
import '../widgets/chess_board_widget.dart';
import '../widgets/coach_banner.dart';
import '../widgets/eval_bar.dart';
import '../widgets/move_list_bar.dart';
import '../widgets/multi_pv_panel.dart';
import '../widgets/player_bar.dart';

class GameLaunchRequest {
  final String initialFen;
  final bool chess960;
  final Side? humanSide;
  final int? targetElo;
  final String? title;
  final int? chess960Id;

  const GameLaunchRequest({
    required this.initialFen,
    this.chess960 = false,
    this.humanSide = Side.white,
    this.targetElo,
    this.title,
    this.chess960Id,
  });
}

class HomePlayScreen extends StatefulWidget {
  final ValueNotifier<GameLaunchRequest?> launchNotifier;
  final void Function({
    required String initialFen,
    required bool chess960,
    required List<PlayedMove> moves,
    required String whiteName,
    required String blackName,
    required String result,
    int? whiteElo,
    int? blackElo,
    bool autoAnalyze,
  }) onOpenReview;

  const HomePlayScreen({
    super.key,
    required this.launchNotifier,
    required this.onOpenReview,
  });

  @override
  State<HomePlayScreen> createState() => _HomePlayScreenState();
}

class _TimeControl {
  final String label;
  final int? baseMs;
  final int incMs;
  const _TimeControl(this.label, this.baseMs, this.incMs);
}

const _kTimeControls = <_TimeControl>[
  _TimeControl('1+0', 60000, 0),
  _TimeControl('2+1', 120000, 1000),
  _TimeControl('3+0', 180000, 0),
  _TimeControl('3+2', 180000, 2000),
  _TimeControl('5+0', 300000, 0),
  _TimeControl('10+0', 600000, 0),
  _TimeControl('15+10', 900000, 10000),
  _TimeControl('30+0', 1800000, 0),
  _TimeControl('∞', null, 0),
];

class _HomePlayScreenState extends State<HomePlayScreen> {
  final _storage = StorageService.instance;
  final _sf = StockfishService.instance;

  String _initialFen = ChessPosition.startFen;
  ChessPosition _position = ChessPosition.initial();
  final List<PlayedMove> _moves = [];
  int _viewIndex = -1; // -1 = start, moves.length - 1 = live tip

  // Game setup state
  bool _passAndPlay = false;
  bool _flipTopPieces = false;
  bool _chess960 = false;
  int? _chess960Id;
  Side _humanSide = Side.white;
  Side _orientation = Side.white;
  int? _targetElo = 1500; // null = MAX Stockfish 19 (3650+)
  _TimeControl _timeControl = _kTimeControls[5]; // 10+0 default

  // Clock state
  int? _whiteClockMs;
  int? _blackClockMs;
  Timer? _clockTimer;
  bool _lowTimeWarnedW = false;
  bool _lowTimeWarnedB = false;

  // Game lifecycle
  GameOutcome _outcome = const GameOutcome(GameTermination.ongoing);
  bool _engineThinking = false;
  bool _savedCurrentGame = false;
  int _sessionId = 0;

  // Live analysis & coaching
  EngineEvaluation? _liveEval;
  final Map<int, MoveReviewItem> _reviewsByPly = {};
  bool _showHintArrow = false;
  CoachInsight? _coachInsight;

  @override
  void initState() {
    super.initState();
    widget.launchNotifier.addListener(_onExternalLaunch);
    _startNewGame(
      initialFen: ChessPosition.startFen,
      chess960: false,
      humanSide: Side.white,
      passAndPlay: false,
      targetElo: 1500,
      timeControl: _kTimeControls[5],
      playSound: false,
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    widget.launchNotifier.removeListener(_onExternalLaunch);
    super.dispose();
  }

  void _onExternalLaunch() {
    final req = widget.launchNotifier.value;
    if (req == null) return;
    widget.launchNotifier.value = null;
    _startNewGame(
      initialFen: req.initialFen,
      chess960: req.chess960,
      chess960Id: req.chess960Id,
      humanSide: req.humanSide ?? Side.white,
      passAndPlay: false,
      targetElo: req.targetElo ?? _targetElo,
      timeControl: _timeControl,
    );
  }

  AppStrings get _s => AppStrings(_storage.settings.value.isCroatian);
  bool get _isAtTip => _viewIndex == _moves.length - 1;

  ChessPosition get _displayedPosition {
    if (_viewIndex < 0) {
      return ChessPosition.fromFen(_initialFen, chess960: _chess960);
    }
    if (_viewIndex >= _moves.length - 1) return _position;
    return ChessPosition.fromFen(_moves[_viewIndex].fenAfter, chess960: _chess960);
  }

  PlayedMove? get _displayedLastMove {
    if (_viewIndex < 0 || _viewIndex >= _moves.length) return null;
    return _moves[_viewIndex];
  }

  Future<void> _startNewGame({
    required String initialFen,
    required bool chess960,
    int? chess960Id,
    required Side humanSide,
    required bool passAndPlay,
    required int? targetElo,
    required _TimeControl timeControl,
    bool playSound = true,
  }) async {
    _sessionId++;
    final sid = _sessionId;
    _clockTimer?.cancel();
    await _sf.stopSearch();

    final pos = ChessPosition.fromFen(initialFen, chess960: chess960);
    setState(() {
      _initialFen = pos.fen;
      _position = pos;
      _moves.clear();
      _viewIndex = -1;
      _chess960 = pos.chess960;
      _chess960Id = chess960Id;
      _humanSide = humanSide;
      _orientation = passAndPlay ? Side.white : humanSide;
      _passAndPlay = passAndPlay;
      _targetElo = targetElo;
      _timeControl = timeControl;
      _whiteClockMs = timeControl.baseMs;
      _blackClockMs = timeControl.baseMs;
      _lowTimeWarnedW = false;
      _lowTimeWarnedB = false;
      _outcome = const GameOutcome(GameTermination.ongoing);
      _engineThinking = false;
      _savedCurrentGame = false;
      _liveEval = null;
      _reviewsByPly.clear();
      _showHintArrow = false;
      _coachInsight = CoachAnalyzer.explainCurrentPosition(
        pos: pos,
        eval: null,
        hr: _storage.settings.value.isCroatian,
      );
    });

    await _sf.newGame(chess960: _chess960);
    if (playSound) SoundService.instance.playGameStart();

    if (!_passAndPlay && _position.turn != _humanSide) {
      unawaited(_triggerEngineMove(sid));
    } else if (_storage.settings.value.liveCoach || _storage.settings.value.showMultiPv) {
      unawaited(_analyzeCurrentPosition(sid));
    }
  }

  void _ensureClockRunning() {
    if (_timeControl.baseMs == null || _outcome.isOver) return;
    if (_clockTimer != null) return;
    _clockTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_outcome.isOver || !mounted) {
        _clockTimer?.cancel();
        _clockTimer = null;
        return;
      }
      setState(() {
        if (_position.turn == Side.white) {
          _whiteClockMs = max(0, (_whiteClockMs ?? 0) - 200);
          if (_whiteClockMs! <= 15000 && !_lowTimeWarnedW && _whiteClockMs! > 0) {
            _lowTimeWarnedW = true;
            SoundService.instance.playLowTime();
          }
          if (_whiteClockMs == 0) {
            _finishGame(const GameOutcome(GameTermination.timeout, Side.black));
          }
        } else {
          _blackClockMs = max(0, (_blackClockMs ?? 0) - 200);
          if (_blackClockMs! <= 15000 && !_lowTimeWarnedB && _blackClockMs! > 0) {
            _lowTimeWarnedB = true;
            SoundService.instance.playLowTime();
          }
          if (_blackClockMs == 0) {
            _finishGame(const GameOutcome(GameTermination.timeout, Side.white));
          }
        }
      });
    });
  }

  Future<void> _onHumanMove(ChessMove move) async {
    if (_outcome.isOver || _engineThinking || !_isAtTip) return;
    if (!_passAndPlay && _position.turn != _humanSide) return;

    final sid = _sessionId;
    final prevEval = _liveEval;
    final movedSide = _position.turn;

    PlayedMove played;
    try {
      played = _position.makeMove(move);
    } catch (_) {
      return;
    }

    // Add increment
    if (_timeControl.incMs > 0) {
      if (movedSide == Side.white && _whiteClockMs != null) {
        _whiteClockMs = _whiteClockMs! + _timeControl.incMs;
      } else if (movedSide == Side.black && _blackClockMs != null) {
        _blackClockMs = _blackClockMs! + _timeControl.incMs;
      }
    }

    setState(() {
      _moves.add(played);
      _viewIndex = _moves.length - 1;
      _showHintArrow = false;
    });

    await SoundService.instance.playMove(
      capture: played.captured != null,
      check: played.isCheck,
      castle: played.move.isCastle,
      promote: played.move.promotion != null,
    );

    _ensureClockRunning();

    final outcome = _position.evaluateOutcome();
    if (outcome.isOver) {
      _finishGame(outcome);
      return;
    }

    if (_passAndPlay) {
      if (_storage.settings.value.liveCoach || _storage.settings.value.showMultiPv) {
        unawaited(_analyzeAndCompareMove(sid, played, prevEval));
      }
    } else {
      // Optionally assess blunder after player move while engine searches reply
      unawaited(_triggerEngineMove(sid, humanMoveJustPlayed: played, prevEval: prevEval));
    }
  }

  Future<void> _analyzeCurrentPosition(int sid) async {
    try {
      final ev = await _sf.evaluatePosition(
        fen: _position.fen,
        chess960: _chess960,
        multiPv: 3,
        movetimeMs: 650,
        onUpdate: (partial) {
          if (!mounted || sid != _sessionId) return;
          setState(() => _liveEval = partial);
        },
      );
      if (!mounted || sid != _sessionId) return;
      setState(() {
        _liveEval = ev;
        _coachInsight = CoachAnalyzer.explainCurrentPosition(
          pos: _position,
          eval: ev,
          lastMoveReview: _moves.isNotEmpty ? _reviewsByPly[_moves.last.ply] : null,
          hr: _storage.settings.value.isCroatian,
        );
      });
    } catch (_) {}
  }

  Future<void> _analyzeAndCompareMove(
    int sid,
    PlayedMove played,
    EngineEvaluation? prevEval,
  ) async {
    try {
      final afterEval = await _sf.evaluatePosition(
        fen: played.fenAfter,
        chess960: _chess960,
        multiPv: 3,
        movetimeMs: 550,
      );
      if (!mounted || sid != _sessionId) return;

      MoveReviewItem? review;
      if (prevEval != null && prevEval.fen == played.fenBefore) {
        review = CoachAnalyzer.buildMoveReview(
          move: played,
          evalBefore: prevEval,
          evalAfter: afterEval,
          chess960: _chess960,
        );
        _reviewsByPly[played.ply] = review;
        if (review.classification.isAlert && _storage.settings.value.liveCoach) {
          SoundService.instance.playBlunder();
        }
      }

      setState(() {
        _liveEval = afterEval;
        _coachInsight = CoachAnalyzer.explainCurrentPosition(
          pos: _position,
          eval: afterEval,
          lastMoveReview: review,
          hr: _storage.settings.value.isCroatian,
        );
      });
    } catch (_) {}
  }

  Future<void> _triggerEngineMove(
    int sid, {
    PlayedMove? humanMoveJustPlayed,
    EngineEvaluation? prevEval,
  }) async {
    if (_outcome.isOver) return;
    setState(() => _engineThinking = true);

    try {
      // Quick Stockfish eval check for Instant Blunder Alert if we have a pre-eval
      MoveReviewItem? humanReview;
      if (humanMoveJustPlayed != null &&
          _storage.settings.value.liveCoach &&
          prevEval != null &&
          prevEval.fen == humanMoveJustPlayed.fenBefore) {
        final quickEval = await _sf.evaluatePosition(
          fen: humanMoveJustPlayed.fenAfter,
          chess960: _chess960,
          multiPv: 1,
          movetimeMs: 320,
        );
        if (!mounted || sid != _sessionId) return;
        humanReview = CoachAnalyzer.buildMoveReview(
          move: humanMoveJustPlayed,
          evalBefore: prevEval,
          evalAfter: quickEval,
          chess960: _chess960,
        );
        _reviewsByPly[humanMoveJustPlayed.ply] = humanReview;
        if (humanReview.classification.isAlert) {
          SoundService.instance.playBlunder();
        }
        setState(() {
          _liveEval = quickEval;
          _coachInsight = CoachAnalyzer.explainCurrentPosition(
            pos: _position,
            eval: quickEval,
            lastMoveReview: humanReview,
            hr: _storage.settings.value.isCroatian,
          );
        });
      }

      // Think time tuned for snappy Honor X8 response
      final thinkMs = _targetElo == null
          ? 850
          : (_targetElo! >= 2400 ? 680 : (_targetElo! >= 1600 ? 500 : 350));

      final res = await _sf.findBestMove(
        fen: _position.fen,
        chess960: _chess960,
        targetElo: _targetElo,
        movetimeMs: thinkMs,
      );
      if (!mounted || sid != _sessionId || _outcome.isOver) return;

      final engineMove = _position.parseUci(res.bestMoveUci);
      if (engineMove == null) {
        final fallback = _position.generateLegalMoves();
        if (fallback.isEmpty) return;
        final played = _position.makeMove(fallback.first);
        setState(() {
          _moves.add(played);
          _viewIndex = _moves.length - 1;
          _engineThinking = false;
        });
        return;
      }

      final aiSide = _position.turn;
      final played = _position.makeMove(engineMove);
      if (_timeControl.incMs > 0) {
        if (aiSide == Side.white && _whiteClockMs != null) {
          _whiteClockMs = _whiteClockMs! + _timeControl.incMs;
        } else if (aiSide == Side.black && _blackClockMs != null) {
          _blackClockMs = _blackClockMs! + _timeControl.incMs;
        }
      }

      setState(() {
        _moves.add(played);
        _viewIndex = _moves.length - 1;
        _engineThinking = false;
        _liveEval = res.evaluation;
        _showHintArrow = false;
      });

      await SoundService.instance.playMove(
        capture: played.captured != null,
        check: played.isCheck,
        castle: played.move.isCastle,
        promote: played.move.promotion != null,
      );

      _ensureClockRunning();

      final outcome = _position.evaluateOutcome();
      if (outcome.isOver) {
        _finishGame(outcome);
        return;
      }

      // Compute fresh Multi-PV eval for the player's next turn (hint arrows + live coach!)
      if (_storage.settings.value.liveCoach || _storage.settings.value.showMultiPv) {
        final keepAlert = humanReview != null && humanReview.classification.isAlert
            ? humanReview
            : null;
        final nextEval = await _sf.evaluatePosition(
          fen: _position.fen,
          chess960: _chess960,
          multiPv: 3,
          movetimeMs: 480,
          onUpdate: (partial) {
            if (!mounted || sid != _sessionId) return;
            setState(() => _liveEval = partial);
          },
        );
        if (!mounted || sid != _sessionId) return;
        setState(() {
          _liveEval = nextEval;
          _coachInsight = CoachAnalyzer.explainCurrentPosition(
            pos: _position,
            eval: nextEval,
            lastMoveReview: keepAlert,
            hr: _storage.settings.value.isCroatian,
          );
        });
      }
    } catch (_) {
      if (mounted && sid == _sessionId) {
        setState(() => _engineThinking = false);
      }
    }
  }

  void _finishGame(GameOutcome outcome) {
    _clockTimer?.cancel();
    _clockTimer = null;
    _sf.stopSearch();
    setState(() {
      _outcome = outcome;
      _engineThinking = false;
    });
    SoundService.instance.playGameEnd();
    _saveGameAndStats(outcome);
    _showGameOverDialog(outcome);
  }

  Future<void> _saveGameAndStats(GameOutcome outcome) async {
    if (_savedCurrentGame || _moves.isEmpty) return;
    _savedCurrentGame = true;

    final whiteName = _passAndPlay
        ? _s.white
        : (_humanSide == Side.white ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    final blackName = _passAndPlay
        ? _s.black
        : (_humanSide == Side.black ? (_s.hr ? 'Ti' : 'You') : _engineLabel);

    final pgn = PgnCodec.export(
      whiteName: whiteName,
      blackName: blackName,
      moves: _moves,
      result: outcome.pgnResult,
      initialFen: _initialFen,
      chess960: _chess960,
      whiteElo: !_passAndPlay && _humanSide == Side.black ? (_targetElo ?? 3650) : null,
      blackElo: !_passAndPlay && _humanSide == Side.white ? (_targetElo ?? 3650) : null,
    );

    final record = SavedGameRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      whiteName: whiteName,
      blackName: blackName,
      result: outcome.pgnResult,
      termination: _terminationText(outcome.termination),
      pgn: pgn,
      initialFen: _initialFen,
      chess960: _chess960,
      moveCount: (_moves.length / 2).ceil(),
      date: DateTime.now(),
      opponentElo: _passAndPlay ? null : (_targetElo ?? 3650),
    );
    await _storage.saveGame(record);

    if (!_passAndPlay) {
      final st = _storage.stats.value;
      if (outcome.winner == null) {
        await _storage.updateStats(st.copyWith(gamesDrawn: st.gamesDrawn + 1));
      } else if (outcome.winner == _humanSide) {
        await _storage.updateStats(st.copyWith(gamesWon: st.gamesWon + 1));
      } else {
        await _storage.updateStats(st.copyWith(gamesLost: st.gamesLost + 1));
      }
    }
  }

  String get _engineLabel => _targetElo == null
      ? 'Stockfish 19 MAX'
      : 'Stockfish 19 ($_targetElo)';

  String _terminationText(GameTermination t) => switch (t) {
        GameTermination.checkmate => _s.checkmate,
        GameTermination.stalemate => _s.stalemate,
        GameTermination.drawByRepetition => _s.repetition,
        GameTermination.drawByFiftyMove => _s.fiftyMove,
        GameTermination.drawByInsufficientMaterial => _s.insufficient,
        GameTermination.resignation => _s.resigned,
        GameTermination.timeout => _s.timeout,
        GameTermination.drawAgreed => _s.drawAgreed,
        GameTermination.ongoing => '',
      };

  void _showGameOverDialog(GameOutcome outcome) {
    final title = outcome.winner == null
        ? _s.drawResult
        : (_passAndPlay
            ? '${outcome.winner == Side.white ? _s.white : _s.black} ${_s.hr ? 'pobjeđuje!' : 'wins!'}'
            : (outcome.winner == _humanSide ? _s.youWin : _s.youLose));

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
          '${_terminationText(outcome.termination)}\n${_moves.length} ${_s.hr ? 'polupoteza' : 'plies'} · ${outcome.pgnResult}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openCurrentInReview(autoAnalyze: true);
            },
            child: Text(_s.runReview,
                style: const TextStyle(color: AppColors.accentBright, fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showNewGameSheet();
            },
            child: Text(_s.newGame),
          ),
        ],
      ),
    );
  }

  void _openCurrentInReview({bool autoAnalyze = false}) {
    final whiteName = _passAndPlay
        ? _s.white
        : (_humanSide == Side.white ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    final blackName = _passAndPlay
        ? _s.black
        : (_humanSide == Side.black ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    widget.onOpenReview(
      initialFen: _initialFen,
      chess960: _chess960,
      moves: List<PlayedMove>.from(_moves),
      whiteName: whiteName,
      blackName: blackName,
      result: _outcome.pgnResult,
      whiteElo: !_passAndPlay && _humanSide == Side.black ? (_targetElo ?? 3650) : null,
      blackElo: !_passAndPlay && _humanSide == Side.white ? (_targetElo ?? 3650) : null,
      autoAnalyze: autoAnalyze,
    );
  }

  void _undoMove() {
    if (_moves.isEmpty || _engineThinking) return;
    _sessionId++;
    final removeCount = (!_passAndPlay && _moves.length >= 2 && _position.turn == _humanSide)
        ? 2
        : 1;
    final newLen = max(0, _moves.length - removeCount);
    final kept = _moves.sublist(0, newLen);
    final rebuilt = ChessPosition.fromFen(_initialFen, chess960: _chess960);
    for (final pm in kept) {
      rebuilt.makeMove(pm.move);
    }
    setState(() {
      _moves
        ..clear()
        ..addAll(kept);
      _position = rebuilt;
      _viewIndex = _moves.length - 1;
      _outcome = const GameOutcome(GameTermination.ongoing);
      _savedCurrentGame = false;
      _showHintArrow = false;
    });
    _analyzeCurrentPosition(_sessionId);
  }

  void _confirmResign() {
    if (_outcome.isOver) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(_s.resign),
        content: Text(_s.confirmResign),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_s.cancel)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              Navigator.pop(ctx);
              final loser = _passAndPlay ? _position.turn : _humanSide;
              _finishGame(GameOutcome(GameTermination.resignation, loser.opposite));
            },
            child: Text(_s.resign, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  List<BoardArrow> _buildArrows(AppSettings settings) {
    final arrows = <BoardArrow>[];
    if (!settings.showArrows && !_showHintArrow) return arrows;

    final pos = _displayedPosition;
    final last = _displayedLastMove;
    final lastReview = last != null ? _reviewsByPly[last.ply] : null;

    // Blunder correction arrow (orange/green)
    if (last != null &&
        lastReview != null &&
        lastReview.classification.isAlert &&
        settings.liveCoach &&
        lastReview.bestMoveUci.isNotEmpty) {
      final beforePos = ChessPosition.fromFen(last.fenBefore, chess960: _chess960);
      final bm = beforePos.parseUci(lastReview.bestMoveUci);
      if (bm != null) {
        arrows.add(BoardArrow(
          from: bm.from,
          to: bm.to,
          colorArgb: 0xCC26C6DA,
          thickness: 1.0,
        ));
      }
    }

    // Hint / Multi-PV candidate arrows
    if ((_showHintArrow || (settings.showMultiPv && settings.showArrows)) &&
        _isAtTip &&
        _liveEval != null &&
        _liveEval!.fen == pos.fen) {
      const colors = [0xCC4CAF50, 0x9926C6DA, 0x88E9C46A];
      final count = _showHintArrow ? min(3, _liveEval!.lines.length) : 1;
      for (var i = 0; i < count; i++) {
        final uci = _liveEval!.lines[i].bestMoveUci;
        final m = pos.parseUci(uci);
        if (m != null) {
          arrows.add(BoardArrow(
            from: m.from,
            to: m.to,
            colorArgb: colors[i],
            thickness: i == 0 ? 1.05 : 0.78,
          ));
        }
      }
    }
    return arrows;
  }

  void _showNewGameSheet() {
    bool passAndPlay = _passAndPlay;
    bool flipTop = _flipTopPieces;
    bool chess960 = _chess960;
    int colorChoice = _humanSide == Side.white ? 0 : 1; // 0=W, 1=B, 2=Random
    bool maxMode = _targetElo == null;
    double eloVal = (_targetElo ?? 2000).toDouble().clamp(400, 3190);
    _TimeControl tc = _timeControl;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final s = _s;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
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
                  const SizedBox(height: 12),
                  Text(
                    s.newGame,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  // Mode: Engine vs Pass & Play
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Icons.memory_rounded, size: 17),
                        label: Text(s.vsEngine),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: const Icon(Icons.people_rounded, size: 17),
                        label: Text(s.passAndPlay),
                      ),
                    ],
                    selected: {passAndPlay},
                    onSelectionChanged: (v) => setSheet(() => passAndPlay = v.first),
                  ),
                  const SizedBox(height: 12),
                  // Variant: Standard vs Chess960
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(s.standard)),
                      ButtonSegment(value: true, label: Text(s.chess960)),
                    ],
                    selected: {chess960},
                    onSelectionChanged: (v) => setSheet(() => chess960 = v.first),
                  ),
                  const SizedBox(height: 12),
                  if (!passAndPlay) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(s.strength, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Row(
                          children: [
                            Text(
                              maxMode ? s.maxStrength : '${eloVal.round()} Elo',
                              style: const TextStyle(
                                color: AppColors.accentBright,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilterChip(
                              label: const Text('MAX'),
                              selected: maxMode,
                              onSelected: (v) => setSheet(() => maxMode = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (!maxMode) ...[
                      Slider(
                        value: eloVal,
                        min: 400,
                        max: 3190,
                        divisions: 55,
                        label: '${eloVal.round()}',
                        onChanged: (v) => setSheet(() => eloVal = v),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [400, 800, 1200, 1320, 1600, 2000, 2400, 2800, 3190]
                            .map((e) => ActionChip(
                                  label: Text('$e', style: const TextStyle(fontSize: 11.5)),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setSheet(() {
                                    maxMode = false;
                                    eloVal = e.toDouble();
                                  }),
                                ))
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(s.playAs, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    SegmentedButton<int>(
                      segments: [
                        ButtonSegment(value: 0, label: Text(s.white)),
                        ButtonSegment(value: 2, label: Text(s.random)),
                        ButtonSegment(value: 1, label: Text(s.black)),
                      ],
                      selected: {colorChoice},
                      onSelectionChanged: (v) => setSheet(() => colorChoice = v.first),
                    ),
                  ] else ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.hr
                          ? 'Okreni gornje figure (licem u lice)'
                          : 'Rotate top pieces (face-to-face)'),
                      value: flipTop,
                      onChanged: (v) => setSheet(() => flipTop = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(s.timeControl, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _kTimeControls.map((t) {
                      final sel = t.label == tc.label;
                      return ChoiceChip(
                        label: Text(t.label == '∞' ? s.unlimited : t.label),
                        selected: sel,
                        onSelected: (_) => setSheet(() => tc = t),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      final side = colorChoice == 0
                          ? Side.white
                          : (colorChoice == 1
                              ? Side.black
                              : (Random().nextBool() ? Side.white : Side.black));
                      int? spId;
                      String fen = ChessPosition.startFen;
                      if (chess960) {
                        final g = Chess960.generateRandom();
                        spId = g.id;
                        fen = g.fen;
                      }
                      _flipTopPieces = flipTop;
                      _startNewGame(
                        initialFen: fen,
                        chess960: chess960,
                        chess960Id: spId,
                        humanSide: side,
                        passAndPlay: passAndPlay,
                        targetElo: maxMode ? null : eloVal.round(),
                        timeControl: tc,
                      );
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(s.start),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBoardActions(AppSettings settings) {
    final s = _s;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _ActionIcon(
          icon: Icons.add_box_outlined,
          label: s.newGame.split(' ').first,
          onTap: _showNewGameSheet,
        ),
        _ActionIcon(
          icon: Icons.lightbulb_outline_rounded,
          label: s.hint,
          active: _showHintArrow,
          onTap: () {
            setState(() => _showHintArrow = !_showHintArrow);
            if (_showHintArrow && _liveEval?.fen != _position.fen) {
              _analyzeCurrentPosition(_sessionId);
            }
          },
        ),
        _ActionIcon(
          icon: Icons.undo_rounded,
          label: s.undo,
          onTap: _moves.isNotEmpty && !_engineThinking ? _undoMove : null,
        ),
        _ActionIcon(
          icon: Icons.screen_rotation_alt_rounded,
          label: s.flip,
          onTap: () => setState(() => _orientation = _orientation.opposite),
        ),
        _ActionIcon(
          icon: Icons.analytics_outlined,
          label: s.review,
          onTap: _moves.isNotEmpty ? () => _openCurrentInReview(autoAnalyze: true) : null,
        ),
        _ActionIcon(
          icon: Icons.flag_outlined,
          label: s.resign,
          onTap: !_outcome.isOver ? _confirmResign : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.isCroatian);
        final theme = BoardThemeConfig.byId(settings.boardThemeId);
        final pieceStyle = PieceStyle.byId(settings.pieceStyleId);
        final pos = _displayedPosition;
        final cap = pos.capturedPieces;
        final mat = pos.materialBalance;
        final last = _displayedLastMove;
        final lastBadge = last != null ? _reviewsByPly[last.ply]?.classification : null;

        final topSide = _orientation.opposite;
        final bottomSide = _orientation;

        PlayerBar barFor(Side side) {
          final isEngine = !_passAndPlay && side != _humanSide;
          final name = _passAndPlay
              ? (side == Side.white ? s.white : s.black)
              : (isEngine ? 'Stockfish 19' : (s.hr ? 'Ti' : 'You'));
          final sub = _passAndPlay
              ? (_chess960 ? '960 #${_chess960Id ?? ''}' : 'Local')
              : (isEngine
                  ? (_targetElo == null ? 'MAX' : '$_targetElo Elo')
                  : (_chess960 ? '960 #${_chess960Id ?? ''}' : s.white == name ? 'W' : 'Player'));
          return PlayerBar(
            name: name,
            subtitle: sub,
            side: side,
            isTurn: !_outcome.isOver && _position.turn == side && _isAtTip,
            isEngine: isEngine,
            isThinking: isEngine && _engineThinking,
            capturedPieces: side == Side.white ? cap.whiteCaptured : cap.blackCaptured,
            materialAdv: side == Side.white ? (mat > 0 ? mat : 0) : (mat < 0 ? -mat : 0),
            clockMs: side == Side.white ? _whiteClockMs : _blackClockMs,
            pieceStyle: pieceStyle,
          );
        }

        final boardWidget = ChessBoardWidget(
          position: pos,
          orientation: _orientation,
          theme: theme,
          pieceStyle: pieceStyle,
          showCoords: settings.showCoords,
          showLegalMoves: settings.showLegalMoves,
          interactive: !_outcome.isOver && !_engineThinking && _isAtTip,
          allowedSide: _passAndPlay ? null : _humanSide,
          lastMoveFrom: last?.move.from,
          lastMoveTo: last?.move.to,
          lastMoveBadge: settings.liveCoach ? lastBadge : null,
          arrows: _buildArrows(settings),
          flipTopPieces: _passAndPlay && _flipTopPieces,
          onMove: _onHumanMove,
        );

        return SafeArea(
          child: OrientationBuilder(
            builder: (_, orientation) {
              // Responsive Split Layout in landscape/tablet!
              if (orientation == Orientation.landscape) {
                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      EvalBar(
                        eval: _liveEval,
                        orientation: _orientation,
                        horizontal: false,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 6,
                        child: Center(child: boardWidget),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            barFor(topSide),
                            const SizedBox(height: 6),
                            if (settings.liveCoach)
                              CoachBanner(
                                insight: _coachInsight,
                                hr: settings.isCroatian,
                                onShowHint: () => setState(() => _showHintArrow = !_showHintArrow),
                              ),
                            const SizedBox(height: 6),
                            MoveListBar(
                              moves: _moves,
                              currentIndex: _viewIndex,
                              classificationsByPly: {
                                for (final e in _reviewsByPly.entries)
                                  e.key: e.value.classification,
                              },
                              onSelectIndex: (idx) => setState(() => _viewIndex = idx),
                            ),
                            if (settings.showMultiPv) ...[
                              const SizedBox(height: 6),
                              Expanded(
                                child: SingleChildScrollView(
                                  child: MultiPvPanel(
                                    position: pos,
                                    evaluation: _liveEval,
                                    hr: settings.isCroatian,
                                  ),
                                ),
                              ),
                            ] else
                              const Spacer(),
                            const SizedBox(height: 6),
                            barFor(bottomSide),
                            const SizedBox(height: 6),
                            _buildBoardActions(settings),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Honor X8 6.7" Portrait Layout: Full-width crisp board + compact cards!
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top compact header with active engine badge
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                    child: Row(
                      children: [
                        const Icon(Icons.shield_moon_rounded,
                            size: 18, color: AppColors.accentBright),
                        const SizedBox(width: 6),
                        const Text(
                          'Chess M2',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ValueListenableBuilder<EngineStatus>(
                          valueListenable: _sf.status,
                          builder: (_, st, _) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: st.usingFallback
                                  ? AppColors.warning.withValues(alpha: 0.2)
                                  : AppColors.accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              st.usingFallback
                                  ? 'Dart Engine'
                                  : (st.engineName.length > 18
                                      ? 'Stockfish 19'
                                      : st.engineName),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: st.usingFallback
                                    ? AppColors.warning
                                    : AppColors.accentBright,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (!_isAtTip)
                          TextButton.icon(
                            onPressed: () =>
                                setState(() => _viewIndex = _moves.length - 1),
                            icon: const Icon(Icons.skip_next_rounded, size: 16),
                            label: Text(s.hr ? 'Uživo' : 'Live',
                                style: const TextStyle(fontSize: 12)),
                          )
                        else
                          TextButton.icon(
                            onPressed: _showNewGameSheet,
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: Text(s.newGame,
                                style: const TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          barFor(topSide),
                          const SizedBox(height: 5),
                          EvalBar(
                            eval: _liveEval,
                            orientation: _orientation,
                            horizontal: true,
                          ),
                          const SizedBox(height: 4),
                          boardWidget,
                          const SizedBox(height: 5),
                          barFor(bottomSide),
                          const SizedBox(height: 6),
                          if (_moves.isNotEmpty) ...[
                            MoveListBar(
                              moves: _moves,
                              currentIndex: _viewIndex,
                              classificationsByPly: {
                                for (final e in _reviewsByPly.entries)
                                  e.key: e.value.classification,
                              },
                              onSelectIndex: (idx) => setState(() => _viewIndex = idx),
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (settings.liveCoach) ...[
                            CoachBanner(
                              insight: _coachInsight,
                              hr: settings.isCroatian,
                              onShowHint: () => setState(() => _showHintArrow = !_showHintArrow),
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (settings.showMultiPv)
                            MultiPvPanel(
                              position: pos,
                              evaluation: _liveEval,
                              hr: settings.isCroatian,
                            ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: _buildBoardActions(settings),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  const _ActionIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = active
        ? AppColors.accentBright
        : (enabled ? AppColors.textPrimary : AppColors.textSecondary.withValues(alpha: 0.4));
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
