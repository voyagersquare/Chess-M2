import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess960.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../core/pgn_codec.dart';
import '../../data/famous_games_loader.dart';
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
import '../widgets/move_list_bar.dart';
import '../widgets/multi_pv_panel.dart';
import '../widgets/opening_book_panel.dart';
import '../widgets/player_bar.dart';
import 'online_play_screen.dart';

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
  final void Function(FamousGameEntry game)? onAnalyzeOnlineGame;

  const HomePlayScreen({
    super.key,
    required this.launchNotifier,
    required this.onOpenReview,
    this.onAnalyzeOnlineGame,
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
  final _bookDb = OpeningDatabaseService.instance;

  String _initialFen = ChessPosition.startFen;
  ChessPosition _position = ChessPosition.initial();
  final List<PlayedMove> _moves = [];
  int _viewIndex = -1;

  // Game setup state
  bool _passAndPlay = false;
  bool _flipTopPieces = false;
  bool _chess960 = false;
  int? _chess960Id;
  Side _humanSide = Side.white;
  Side _orientation = Side.white;
  int? _targetElo = 1500;
  _TimeControl _timeControl = _kTimeControls[5];

  // Unlimited Premoves queue
  final List<ChessMove> _premoves = [];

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

  // Live analysis, book, blunder alerts & coaching
  EngineEvaluation? _liveEval;
  final Map<int, MoveReviewItem> _reviewsByPly = {};
  bool _showHintArrow = false;
  String? _bookArrowUci;
  CoachInsight? _coachInsight;
  EcoOpeningInfo? _currentOpening;
  bool _showBookPanel = false; // Toggle between Engine Multi-PV & Opening Book panel

  @override
  void initState() {
    super.initState();
    widget.launchNotifier.addListener(_onExternalLaunch);
    _bookDb.ensureLoaded();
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

  AppStrings get _s => AppStrings(_storage.settings.value.langCode);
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

  List<String> get _displayedSanMoves =>
      _viewIndex < 0 ? const [] : _moves.take(_viewIndex + 1).map((m) => m.san).toList();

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
      _premoves.clear();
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
      _bookArrowUci = null;
      _currentOpening = null;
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

  void _showBlunderToast(MoveReviewItem rev) {
    if (!mounted) return;
    final hr = _storage.settings.value.isCroatian;
    final alertMsg =
        '${rev.classification.label(hr)}: ${rev.san}. ${hr ? "Bolje je" : "Better is"} ${rev.bestMoveSan}';
    SoundService.instance.speak(alertMsg, flush: false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(rev.classification.colorArgb),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          '${rev.classification.symbol} ${rev.classification.label(hr)}: ${rev.san} — ${hr ? "Bolje:" : "Best:"} ${rev.bestMoveSan}',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
        ),
        action: SnackBarAction(
          label: hr ? 'VRATI' : 'UNDO',
          textColor: Colors.white,
          onPressed: _undoMove,
        ),
      ),
    );
  }

  void _updateOpeningDetection() {
    if (_chess960) {
      _currentOpening = null;
      return;
    }
    _currentOpening = _bookDb.identifyBySanMoves(_moves.map((m) => m.san).toList());
  }

  Future<void> _onHumanMove(ChessMove move) async {
    if (_outcome.isOver || _engineThinking || !_isAtTip) return;
    if (!_passAndPlay && _position.turn != _humanSide) return;

    final sid = _sessionId;
    final prevEval = _liveEval;
    final movedSide = _position.turn;
    final posBefore = _position.clone();
    final isBook = !_chess960 && _bookDb.isBookMove(posBefore, move.toBoardUci);

    PlayedMove played;
    try {
      played = _position.makeMove(move);
    } catch (_) {
      return;
    }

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
      _bookArrowUci = null;
      _updateOpeningDetection();
    });

    await SoundService.instance.playMove(
      capture: played.captured != null,
      check: played.isCheck,
      castle: played.move.isCastle,
      promote: played.move.promotion != null,
    );
    SoundService.instance.speak(SoundService.instance.describeMove(played));

    _ensureClockRunning();

    final outcome = _position.evaluateOutcome();
    if (outcome.isOver) {
      _finishGame(outcome);
      return;
    }

    if (_passAndPlay) {
      if (_storage.settings.value.liveCoach || _storage.settings.value.showMultiPv) {
        unawaited(_analyzeAndCompareMove(sid, played, prevEval, isBook: isBook));
      }
    } else {
      unawaited(_triggerEngineMove(
        sid,
        humanMoveJustPlayed: played,
        prevEval: prevEval,
        humanMoveIsBook: isBook,
      ));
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
    EngineEvaluation? prevEval, {
    bool isBook = false,
  }) async {
    try {
      // Ensure pre-move evaluation exists so blunder/mistake alerts ALWAYS fire!
      EngineEvaluation? beforeEval = (prevEval != null && prevEval.fen == played.fenBefore)
          ? prevEval
          : null;
      if (beforeEval == null && _storage.settings.value.liveCoach) {
        beforeEval = await _sf.evaluatePosition(
          fen: played.fenBefore,
          chess960: _chess960,
          multiPv: 1,
          movetimeMs: 260,
        );
      }

      final afterEval = await _sf.evaluatePosition(
        fen: played.fenAfter,
        chess960: _chess960,
        multiPv: 3,
        movetimeMs: 520,
      );
      if (!mounted || sid != _sessionId) return;

      MoveReviewItem? review;
      if (beforeEval != null) {
        review = CoachAnalyzer.buildMoveReview(
          move: played,
          evalBefore: beforeEval,
          evalAfter: afterEval,
          chess960: _chess960,
          isBookMove: isBook,
        );
        _reviewsByPly[played.ply] = review;
        if (review.classification.isAlert && _storage.settings.value.liveCoach) {
          SoundService.instance.playBlunder();
          _showBlunderToast(review);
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
    bool humanMoveIsBook = false,
  }) async {
    if (_outcome.isOver) return;
    setState(() => _engineThinking = true);

    try {
      MoveReviewItem? humanReview;
      if (humanMoveJustPlayed != null && _storage.settings.value.liveCoach) {
        // Always ensure we have a pre-move eval so Blunder & Mistake alerts NEVER miss!
        EngineEvaluation? beforeEval =
            (prevEval != null && prevEval.fen == humanMoveJustPlayed.fenBefore)
                ? prevEval
                : null;
        beforeEval ??= await _sf.evaluatePosition(
          fen: humanMoveJustPlayed.fenBefore,
          chess960: _chess960,
          multiPv: 1,
          movetimeMs: 220,
        );
        final quickEval = await _sf.evaluatePosition(
          fen: humanMoveJustPlayed.fenAfter,
          chess960: _chess960,
          multiPv: 1,
          movetimeMs: 280,
        );
        if (!mounted || sid != _sessionId) return;

        humanReview = CoachAnalyzer.buildMoveReview(
          move: humanMoveJustPlayed,
          evalBefore: beforeEval,
          evalAfter: quickEval,
          chess960: _chess960,
          isBookMove: humanMoveIsBook,
        );
        _reviewsByPly[humanMoveJustPlayed.ply] = humanReview;
        if (humanReview.classification.isAlert) {
          SoundService.instance.playBlunder();
          _showBlunderToast(humanReview);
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

      // Check GM 2530+ Opening Book for instant authentic Book Move replies (only at Elo >= 1500 or MAX)
      String chosenUci = '';
      bool engineUsedBook = false;
      EngineEvaluation? engineEval;

      if (!_chess960 && (_targetElo == null || _targetElo! >= 1500) && _moves.length < 24) {
        await _bookDb.ensureLoaded();
        final bookRes = _bookDb.lookupOfflineBook(
          _position,
          playedSanMoves: _moves.map((m) => m.san).toList(),
          bookId: 'gm2001',
        );
        if (bookRes.moves.isNotEmpty) {
          final topCandidates = bookRes.moves.take(3).toList();
          final totalW = topCandidates.fold<int>(0, (acc, e) => acc + e.total);
          var pick = Random().nextInt(max(1, totalW));
          for (final c in topCandidates) {
            pick -= c.total;
            if (pick < 0) {
              chosenUci = c.uci;
              engineUsedBook = true;
              break;
            }
          }
          if (chosenUci.isEmpty) {
            chosenUci = topCandidates.first.uci;
            engineUsedBook = true;
          }
          // Brief natural feel pause so player sees their own move & premove queue
          await Future<void>.delayed(const Duration(milliseconds: 220));
        }
      }

      if (chosenUci.isEmpty) {
        final thinkMs = _targetElo == null
            ? 850
            : (_targetElo! >= 2400 ? 680 : (_targetElo! >= 1600 ? 500 : 360));
        final res = await _sf.findBestMove(
          fen: _position.fen,
          chess960: _chess960,
          targetElo: _targetElo,
          movetimeMs: thinkMs,
        );
        chosenUci = res.bestMoveUci;
        engineEval = res.evaluation;
      }

      if (!mounted || sid != _sessionId || _outcome.isOver) return;

      final engineMove = _position.parseUci(chosenUci);
      if (engineMove == null) {
        final fallback = _position.generateLegalMoves();
        if (fallback.isEmpty) {
          setState(() => _engineThinking = false);
          return;
        }
        final played = _position.makeMove(fallback.first);
        setState(() {
          _moves.add(played);
          _viewIndex = _moves.length - 1;
          _engineThinking = false;
          _updateOpeningDetection();
        });
        SoundService.instance.speak(SoundService.instance.describeMove(played));
      } else {
        final aiSide = _position.turn;
        final played = _position.makeMove(engineMove);
        if (_timeControl.incMs > 0) {
          if (aiSide == Side.white && _whiteClockMs != null) {
            _whiteClockMs = _whiteClockMs! + _timeControl.incMs;
          } else if (aiSide == Side.black && _blackClockMs != null) {
            _blackClockMs = _blackClockMs! + _timeControl.incMs;
          }
        }
        if (engineUsedBook) {
          _reviewsByPly[played.ply] = MoveReviewItem(
            ply: played.ply,
            san: played.san,
            uci: played.uci,
            fenBefore: played.fenBefore,
            fenAfter: played.fenAfter,
            isWhite: played.piece.side == Side.white,
            evalBeforeCp: 0,
            evalAfterCp: 0,
            winPctLoss: 0,
            accuracy: 100,
            classification: MoveClassification.book,
            bestMoveUci: played.uci,
            bestMoveSan: played.san,
            explanationHr: 'Teorijski potez (GM 2530+ Book).',
            explanationEn: 'Book move (GM 2530+ database).',
          );
        }

        setState(() {
          _moves.add(played);
          _viewIndex = _moves.length - 1;
          _engineThinking = false;
          if (engineEval != null) _liveEval = engineEval;
          _showHintArrow = false;
          _bookArrowUci = null;
          _updateOpeningDetection();
        });

        await SoundService.instance.playMove(
          capture: played.captured != null,
          check: played.isCheck,
          castle: played.move.isCastle,
          promote: played.move.promotion != null,
        );
        SoundService.instance.speak(SoundService.instance.describeMove(played));
      }

      _ensureClockRunning();

      final outcome = _position.evaluateOutcome();
      if (outcome.isOver) {
        _premoves.clear();
        _finishGame(outcome);
        return;
      }

      // **UNLIMITED PREMOVE EXECUTION**: fire queued premove #1 instantaneously!
      if (_premoves.isNotEmpty) {
        final nextPm = _premoves.removeAt(0);
        final legalMatch = _position.parseUci(nextPm.toBoardUci) ??
            _position.parseUci(nextPm.toUci(chess960: _chess960));
        if (legalMatch != null) {
          setState(() {});
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (mounted && sid == _sessionId) {
            await _onHumanMove(legalMatch);
          }
          return;
        } else {
          // Illegal premove after opponent's move — clear entire queue cleanly
          setState(() => _premoves.clear());
        }
      }

      // Compute fresh Multi-PV eval for the player's next turn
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
    _premoves.clear();
    _sf.stopSearch();
    setState(() {
      _outcome = outcome;
      _engineThinking = false;
    });
    SoundService.instance.playGameEnd();
    final winnerLabel = outcome.winner == null
        ? _s.drawResult
        : (_passAndPlay
            ? '${outcome.winner == Side.white ? _s.white : _s.black} ${_s.hr ? 'pobjeđuje' : 'wins'}'
            : (outcome.winner == _humanSide ? _s.youWin : _s.youLose));
    SoundService.instance.speak('$winnerLabel. ${_terminationText(outcome.termination)}');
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

  void _showEngineDiagnosticsDialog() async {
    final diag = await _sf.fetchDiagnostics();
    if (!mounted) return;
    final hr = _storage.settings.value.isCroatian;
    final logs = (diag['recentLog'] as List<dynamic>? ?? []).join('\n');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(diag['engineName'].toString()),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              'Running: ${diag['running']}\n'
              'Fallback: ${diag['usingFallback']}\n'
              'Native available: ${diag['nativeAvailable']}\n'
              'Size: ${((diag['sizeBytes'] as int? ?? 0) / 1048576).toStringAsFixed(1)} MB\n'
              'ABI: ${diag['primaryAbi']} · Android ${diag['androidVersion']}\n'
              'Device: ${diag['deviceModel']} (${diag['cpuCores']} cores)\n'
              'Path: ${diag['binaryPath']}\n'
              'Error: ${diag['lastError']}\n\n'
              '--- LOG ---\n${logs.isEmpty ? "(empty)" : logs}',
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.35),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_s.close)),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await _sf.restart();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok
                      ? (hr ? 'Stockfish 19 uspješno pokrenut!' : 'Stockfish 19 restarted!')
                      : (hr ? 'Greška pokretanja — provjeri log u Postavkama.' : 'Restart failed — check log in Settings.')),
                ),
              );
            },
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: Text(hr ? 'Pokreni SF19' : 'Restart SF19'),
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
    if (_moves.isEmpty) return;
    _sessionId++;
    _sf.stopSearch();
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
      _premoves.clear();
      _position = rebuilt;
      _viewIndex = _moves.length - 1;
      _outcome = const GameOutcome(GameTermination.ongoing);
      _engineThinking = false;
      _savedCurrentGame = false;
      _showHintArrow = false;
      _bookArrowUci = null;
      _updateOpeningDetection();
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
    final pos = _displayedPosition;

    if (_bookArrowUci != null) {
      final bm = pos.parseUci(_bookArrowUci!);
      if (bm != null) {
        arrows.add(BoardArrow(from: bm.from, to: bm.to, colorArgb: 0xDDE9C46A, thickness: 1.08));
      }
    }

    if (!settings.showArrows && !_showHintArrow) return arrows;

    final last = _displayedLastMove;
    final lastReview = last != null ? _reviewsByPly[last.ply] : null;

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
          thickness: 1.05,
        ));
      }
    }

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
    int colorChoice = _humanSide == Side.white ? 0 : 1;
    bool maxMode = _targetElo == null;
    double eloVal = (_targetElo ?? 2000).toDouble().clamp(400, 3190);
    _TimeControl tc = _timeControl;
    final st0 = _storage.settings.value;
    bool useCustomTc = !_kTimeControls.any((t) => t.label == tc.label);
    int customMin = st0.customTimeMin;
    int customSec = st0.customTimeSec;
    int customInc = st0.customIncSec;

    String formatCustomLabel(int m, int sec, int inc) {
      final base = sec > 0 ? '$m:${sec.toString().padLeft(2, '0')}' : '$m';
      return '$base+$inc';
    }

    _TimeControl buildCustomTc(int m, int sec, int inc) {
      final totalMs = (m * 60 + sec) * 1000;
      if (totalMs <= 0) {
        return _TimeControl(formatCustomLabel(0, 10, inc), 10000, inc * 1000);
      }
      return _TimeControl(formatCustomLabel(m, sec, inc), totalMs, inc * 1000);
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
                  Text(s.newGame,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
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
                    children: [
                      ..._kTimeControls.map((t) {
                        final sel = !useCustomTc && t.label == tc.label;
                        return ChoiceChip(
                          label: Text(t.label == '∞' ? s.unlimited : t.label),
                          selected: sel,
                          onSelected: (_) => setSheet(() {
                            useCustomTc = false;
                            tc = t;
                          }),
                        );
                      }),
                      ChoiceChip(
                        avatar: const Icon(Icons.edit_outlined, size: 15),
                        label: Text(s.hr ? 'Ručno' : 'Custom'),
                        selected: useCustomTc,
                        onSelected: (_) => setSheet(() {
                          useCustomTc = true;
                          tc = buildCustomTc(customMin, customSec, customInc);
                        }),
                      ),
                    ],
                  ),
                  if (useCustomTc) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: depthDecoration(
                        radius: 13,
                        borderColor: AppColors.accent.withValues(alpha: 0.45),
                        elevation: 0.7,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                s.hr ? 'Ručna vremenska kontrola' : 'Manual Time Control',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: AppColors.accentBright,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.accent.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                      color: AppColors.accentBright.withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  tc.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12.5,
                                    color: AppColors.accentBright,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Minutes
                          _CustomTimeRow(
                            label: s.hr ? 'Minute' : 'Minutes',
                            value: customMin,
                            min: 0,
                            max: 180,
                            unit: 'min',
                            onChanged: (v) => setSheet(() {
                              customMin = v;
                              tc = buildCustomTc(customMin, customSec, customInc);
                            }),
                          ),
                          const SizedBox(height: 4),
                          // Seconds
                          _CustomTimeRow(
                            label: s.hr ? 'Sekunde' : 'Seconds',
                            value: customSec,
                            min: 0,
                            max: 59,
                            unit: 's',
                            onChanged: (v) => setSheet(() {
                              customSec = v;
                              tc = buildCustomTc(customMin, customSec, customInc);
                            }),
                          ),
                          const SizedBox(height: 4),
                          // Increment
                          _CustomTimeRow(
                            label: s.hr ? 'Dodatak po potezu' : 'Increment / move',
                            value: customInc,
                            min: 0,
                            max: 180,
                            unit: 's',
                            onChanged: (v) => setSheet(() {
                              customInc = v;
                              tc = buildCustomTc(customMin, customSec, customInc);
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      if (useCustomTc) {
                        tc = buildCustomTc(customMin, customSec, customInc);
                        _storage.updateSettings(_storage.settings.value.copyWith(
                          customTimeMin: customMin,
                          customTimeSec: customSec,
                          customIncSec: customInc,
                        ));
                      }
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
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.inventory_2_outlined,
                          size: 16, color: AppColors.teal),
                      const SizedBox(width: 6),
                      Text(
                        s.bufferTitle,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.bookmark_add_outlined,
                            size: 15, color: AppColors.teal),
                        label: Text(s.hr ? 'Spremi FEN' : 'Save FEN',
                            style: const TextStyle(fontSize: 11.5)),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await _saveCurrentFenToBuffer();
                          if (ctx.mounted) Navigator.pop(ctx);
                          messenger.showSnackBar(SnackBar(content: Text(s.savedToBuffer)));
                        },
                      ),
                      if (_moves.isNotEmpty)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.bookmark_add_outlined,
                              size: 15, color: AppColors.gold),
                          label: Text(s.hr ? 'Spremi PGN' : 'Save PGN',
                              style: const TextStyle(fontSize: 11.5)),
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await _saveCurrentPgnToBuffer();
                            if (ctx.mounted) Navigator.pop(ctx);
                            messenger.showSnackBar(SnackBar(content: Text(s.savedToBuffer)));
                          },
                        ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.inventory_2_outlined, size: 15),
                        label: Text(
                          '${s.loadFromBuffer} (${_storage.buffer.value.length})',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openBufferSheet();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _buildCurrentPgn() {
    final whiteName = _passAndPlay
        ? _s.white
        : (_humanSide == Side.white ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    final blackName = _passAndPlay
        ? _s.black
        : (_humanSide == Side.black ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    return PgnCodec.export(
      whiteName: whiteName,
      blackName: blackName,
      moves: _moves,
      result: _outcome.pgnResult,
      initialFen: _initialFen,
      chess960: _chess960,
      whiteElo: !_passAndPlay && _humanSide == Side.black ? (_targetElo ?? 3650) : null,
      blackElo: !_passAndPlay && _humanSide == Side.white ? (_targetElo ?? 3650) : null,
    );
  }

  Future<void> _saveCurrentFenToBuffer() async {
    await _storage.saveToBuffer(
      type: 'fen',
      content: _displayedPosition.fen,
      label: _moves.isNotEmpty
          ? '${_s.navPlay} (${(_viewIndex + 2) ~/ 2}.)'
          : 'FEN pozicija',
    );
  }

  Future<void> _saveCurrentPgnToBuffer() async {
    final pgn = _buildCurrentPgn();
    final whiteName = _passAndPlay
        ? _s.white
        : (_humanSide == Side.white ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    final blackName = _passAndPlay
        ? _s.black
        : (_humanSide == Side.black ? (_s.hr ? 'Ti' : 'You') : _engineLabel);
    await _storage.saveToBuffer(
      type: 'pgn',
      content: pgn,
      label: '$whiteName vs $blackName (${_outcome.pgnResult})',
    );
  }

  void _openBufferSheet() {
    final s = _s;
    showBufferSheet(
      context: context,
      s: s,
      onLoadEntry: (entry) {
        if (entry.isFen) {
          _startNewGame(
            initialFen: entry.content,
            chess960: false,
            humanSide: _humanSide,
            passAndPlay: _passAndPlay,
            targetElo: _targetElo,
            timeControl: _timeControl,
          );
        } else {
          try {
            final parsed = PgnCodec.parse(entry.content);
            widget.onOpenReview(
              initialFen: parsed.initialFen,
              chess960: parsed.chess960,
              moves: parsed.moves,
              whiteName: parsed.headers['White'] ?? 'White',
              blackName: parsed.headers['Black'] ?? 'Black',
              result: parsed.result,
              autoAnalyze: false,
            );
          } catch (_) {}
        }
      },
      onPlayFen: (fen) => _startNewGame(
        initialFen: fen,
        chess960: false,
        humanSide: _humanSide,
        passAndPlay: _passAndPlay,
        targetElo: _targetElo,
        timeControl: _timeControl,
      ),
      onSaveCurrentFen: _saveCurrentFenToBuffer,
      onSaveCurrentPgn: _moves.isNotEmpty ? _saveCurrentPgnToBuffer : null,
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
          icon: Icons.menu_book_rounded,
          label: s.hr ? 'Knjiga' : 'Book',
          active: _showBookPanel,
          onTap: () => setState(() => _showBookPanel = !_showBookPanel),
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
          onTap: _moves.isNotEmpty ? _undoMove : null,
        ),
        _ActionIcon(
          icon: Icons.screen_rotation_alt_rounded,
          label: s.flip,
          onTap: () => setState(() => _orientation = _orientation.opposite),
        ),
        _ActionIcon(
          icon: Icons.flag_outlined,
          label: s.resign,
          onTap: !_outcome.isOver ? _confirmResign : null,
        ),
      ],
    );
  }

  Widget _buildEngineOrBookPanel(ChessPosition pos, AppSettings settings) {
    if (_showBookPanel) {
      return OpeningBookPanel(
        position: pos,
        playedSanMoves: _displayedSanMoves,
        hr: settings.isCroatian,
        allowPlayMove: _isAtTip && !_outcome.isOver && !_engineThinking,
        onHighlightUci: (uci) => setState(() => _bookArrowUci = uci),
        onSelectMove: _onHumanMove,
      );
    }
    if (settings.showMultiPv) {
      return MultiPvPanel(
        position: pos,
        evaluation: _liveEval,
        hr: settings.isCroatian,
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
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
                  : (_chess960 ? '960 #${_chess960Id ?? ''}' : 'Player'));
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
          allowPremoves: !_passAndPlay && !_outcome.isOver && _isAtTip,
          premoves: _premoves,
          onQueuePremove: (pm) {
            SoundService.instance.playMove();
            // If engine finished right on the boundary frame, execute immediately!
            if (!_engineThinking && _position.turn == _humanSide) {
              final legal = _position.parseUci(pm.toBoardUci) ??
                  _position.parseUci(pm.toUci(chess960: _chess960));
              if (legal != null) {
                _onHumanMove(legal);
                return;
              }
            }
            setState(() => _premoves.add(pm));
          },
          onClearPremoves: () => setState(() => _premoves.clear()),
          onMove: _onHumanMove,
        );

        return SafeArea(
          child: OrientationBuilder(
            builder: (_, orientation) {
              if (orientation == Orientation.landscape) {
                return Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      EvalBar(eval: _liveEval, orientation: _orientation, horizontal: false),
                      const SizedBox(width: 6),
                      Expanded(flex: 6, child: Center(child: boardWidget)),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            barFor(topSide),
                            const SizedBox(height: 5),
                            if (_currentOpening != null)
                              Text(
                                '📖 ${_currentOpening!.eco} · ${_currentOpening!.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            if (_premoves.isNotEmpty)
                              _PremoveChip(
                                count: _premoves.length,
                                hr: settings.isCroatian,
                                onClear: () => setState(() => _premoves.clear()),
                              ),
                            const SizedBox(height: 4),
                            if (settings.liveCoach)
                              CoachBanner(
                                insight: _coachInsight,
                                hr: settings.isCroatian,
                                onShowHint: () => setState(() => _showHintArrow = !_showHintArrow),
                              ),
                            const SizedBox(height: 5),
                            MoveListBar(
                              moves: _moves,
                              currentIndex: _viewIndex,
                              classificationsByPly: {
                                for (final e in _reviewsByPly.entries)
                                  e.key: e.value.classification,
                              },
                              onSelectIndex: (idx) => setState(() => _viewIndex = idx),
                            ),
                            const SizedBox(height: 5),
                            Expanded(
                              child: SingleChildScrollView(
                                child: _buildEngineOrBookPanel(pos, settings),
                              ),
                            ),
                            const SizedBox(height: 5),
                            barFor(bottomSide),
                            const SizedBox(height: 5),
                            _buildBoardActions(settings),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Honor X8 Portrait Layout: FIXED, non-scrolling chessboard always visible!
              // Only the lower Coach / MoveList / Multi-PV / Opening Book area scrolls.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Fixed Top Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 6, 2),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/images/chess_trainer_emblem.jpg',
                            width: 22,
                            height: 22,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 6),
                        brandTitleText(fontSize: 14.5, letterSpacing: 0.1),
                        const SizedBox(width: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: _showEngineDiagnosticsDialog,
                          child: ValueListenableBuilder<EngineStatus>(
                            valueListenable: _sf.status,
                            builder: (_, st, _) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: st.usingFallback
                                    ? AppColors.warning.withValues(alpha: 0.22)
                                    : AppColors.accent.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                st.usingFallback
                                    ? 'Dart Engine (tap)'
                                    : (st.running ? 'Stockfish 19' : 'SF19...'),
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
                        ),
                        const Spacer(),
                        if (settings.ttsEnabled || settings.accessibilityMode)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            padding: EdgeInsets.zero,
                            tooltip: s.readPosition,
                            onPressed: () => SoundService.instance.speak(
                              SoundService.instance.describePosition(_displayedPosition),
                              force: true,
                            ),
                            icon: const Icon(Icons.volume_up_rounded,
                                size: 20, color: AppColors.teal),
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          padding: EdgeInsets.zero,
                          tooltip: s.onlinePlay,
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => OnlinePlayScreen(
                                onAnalyzeGame: (game) =>
                                    widget.onAnalyzeOnlineGame?.call(game),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.public_rounded,
                              size: 20, color: AppColors.accentBright),
                        ),
                        if (!_isAtTip)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            onPressed: () => setState(() => _viewIndex = _moves.length - 1),
                            icon: const Icon(Icons.skip_next_rounded, size: 16),
                            label: Text(s.hr ? 'Uživo' : 'Live',
                                style: const TextStyle(fontSize: 11.5)),
                          )
                        else
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                            ),
                            onPressed: _showNewGameSheet,
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: Text(s.newGame.split(' ').first,
                                style: const TextStyle(fontSize: 11.5)),
                          ),
                      ],
                    ),
                  ),
                  // Fixed Player Cards + Eval Bar + Chessboard (NEVER scrolls away!)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        barFor(topSide),
                        if (_currentOpening != null || _premoves.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              if (_currentOpening != null)
                                Expanded(
                                  child: Text(
                                    '📖 ${_currentOpening!.eco} · ${_currentOpening!.name}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.gold,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              if (_premoves.isNotEmpty)
                                _PremoveChip(
                                  count: _premoves.length,
                                  hr: settings.isCroatian,
                                  onClear: () => setState(() => _premoves.clear()),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 3),
                        EvalBar(eval: _liveEval, orientation: _orientation, horizontal: true),
                        const SizedBox(height: 3),
                        // Responsive cap so the scrollable coach/book panel always has room
                        LayoutBuilder(
                          builder: (_, c) {
                            final screenH = MediaQuery.of(context).size.height;
                            final maxBoard = min(c.maxWidth, screenH * 0.46);
                            return Center(
                              child: SizedBox(
                                width: maxBoard,
                                height: maxBoard,
                                child: boardWidget,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        barFor(bottomSide),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
                  // Scrollable lower options area (board remains strictly pinned!)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                            const SizedBox(height: 5),
                          ],
                          if (settings.liveCoach) ...[
                            CoachBanner(
                              insight: _coachInsight,
                              hr: settings.isCroatian,
                              onShowHint: () => setState(() => _showHintArrow = !_showHintArrow),
                            ),
                            const SizedBox(height: 5),
                          ],
                          _buildEngineOrBookPanel(pos, settings),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                  // Fixed 3D Bottom Action Bar
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.surfaceTop, AppColors.surface],
                      ),
                      border: const Border(
                        top: BorderSide(color: AppColors.border, width: 1.2),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          offset: const Offset(0, -3),
                          blurRadius: 10,
                        ),
                      ],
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

class _PremoveChip extends StatelessWidget {
  final int count;
  final bool hr;
  final VoidCallback onClear;

  const _PremoveChip({required this.count, required this.hr, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onClear,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF8E44AD).withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF9B59B6)),
        ),
        child: Text(
          '⚡ ${hr ? "Premoves" : "Premoves"}: $count ✕',
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFFD7B4F3),
          ),
        ),
      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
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

class _CustomTimeRow extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final String unit;
  final ValueChanged<int> onChanged;

  const _CustomTimeRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });

  Future<void> _editExact(BuildContext context) async {
    final ctrl = TextEditingController(text: '$value');
    final res = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(label),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            suffixText: unit,
            filled: true,
            fillColor: AppColors.surfaceHigh,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onSubmitted: (txt) {
            final parsed = int.tryParse(txt.trim());
            Navigator.pop(ctx, parsed?.clamp(min, max));
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final parsed = int.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, parsed?.clamp(min, max));
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (res != null) onChanged(res);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
              onPressed: value > min ? () => onChanged(value - 1) : null,
            ),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => _editExact(context),
              child: Container(
                constraints: const BoxConstraints(minWidth: 52),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.bg.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '$value $unit',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              onPressed: value < max ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: value.toDouble().clamp(min.toDouble(), max.toDouble()),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }
}
