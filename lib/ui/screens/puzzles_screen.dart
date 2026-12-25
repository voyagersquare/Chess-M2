import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../data/puzzles_data.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';
import '../widgets/chess_board_widget.dart';

class PuzzlesScreen extends StatefulWidget {
  final bool rushMode;
  final int rushDurationSec;

  const PuzzlesScreen({
    super.key,
    this.rushMode = false,
    this.rushDurationSec = 180,
  });

  @override
  State<PuzzlesScreen> createState() => _PuzzlesScreenState();
}

class _PuzzlesScreenState extends State<PuzzlesScreen> {
  final _storage = StorageService.instance;
  final _rng = Random();

  late List<ChessPuzzle> _order;
  int _idx = 0;
  int _step = 0;
  late ChessPosition _pos;
  bool _solved = false;
  bool _wrongFlash = false;
  bool _showHint = false;
  int? _lastFrom;
  int? _lastTo;
  int _streak = 0;
  int _score = 0;
  int _strikes = 0;
  int _timeLeftSec = 180;
  Timer? _timer;
  bool _rushEnded = false;

  @override
  void initState() {
    super.initState();
    _order = List<ChessPuzzle>.from(kPuzzlesCatalog)..shuffle(_rng);
    _timeLeftSec = widget.rushDurationSec;
    _loadPuzzle(0);
    if (widget.rushMode) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _rushEnded) return;
        setState(() {
          _timeLeftSec--;
          if (_timeLeftSec <= 0) {
            _endRush();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  ChessPuzzle get _puzzle => _order[_idx % _order.length];

  void _loadPuzzle(int idx) {
    _idx = idx;
    _step = 0;
    _solved = false;
    _wrongFlash = false;
    _showHint = false;
    _lastFrom = null;
    _lastTo = null;
    _pos = ChessPosition.fromFen(_puzzle.fen);
  }

  void _endRush() {
    _rushEnded = true;
    _timer?.cancel();
    SoundService.instance.playGameEnd();
    final st = _storage.stats.value;
    if (_score > st.puzzleRushBest) {
      _storage.updateStats(st.copyWith(puzzleRushBest: _score));
    }
  }

  Future<void> _onMove(ChessMove move) async {
    if (_solved || _rushEnded) return;
    final expected = _puzzle.solutionUci[_step];
    final playedUci = move.toBoardUci;
    final matches = playedUci == expected ||
        move.toUci() == expected ||
        (expected.length == 4 && playedUci.startsWith(expected));

    if (!matches) {
      SoundService.instance.playPuzzleFail();
      setState(() {
        _wrongFlash = true;
        _streak = 0;
        if (widget.rushMode) {
          _strikes++;
          if (_strikes >= 3) {
            _endRush();
          }
        }
      });
      if (!widget.rushMode) {
        final st = _storage.stats.value;
        _storage.updateStats(st.copyWith(
          puzzleRating: max(600, st.puzzleRating - 12),
        ));
      }
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _wrongFlash = false);
      });
      return;
    }

    final played = _pos.makeMove(move);
    await SoundService.instance.playMove(
      capture: played.captured != null,
      check: played.isCheck,
      promote: played.move.promotion != null,
    );
    setState(() {
      _lastFrom = played.move.from;
      _lastTo = played.move.to;
      _step++;
      _wrongFlash = false;
    });

    // If opponent reply exists in solution, play it automatically after a crisp delay
    if (_step < _puzzle.solutionUci.length) {
      await Future.delayed(const Duration(milliseconds: 380));
      if (!mounted) return;
      final reply = _pos.parseUci(_puzzle.solutionUci[_step]);
      if (reply != null) {
        final rp = _pos.makeMove(reply);
        SoundService.instance.playMove(capture: rp.captured != null, check: rp.isCheck);
        setState(() {
          _lastFrom = rp.move.from;
          _lastTo = rp.move.to;
          _step++;
        });
      }
    }

    if (_step >= _puzzle.solutionUci.length) {
      SoundService.instance.playPuzzleOk();
      final st = _storage.stats.value;
      _streak++;
      _score++;
      _storage.updateStats(st.copyWith(
        puzzlesSolved: st.puzzlesSolved + 1,
        puzzleRating: widget.rushMode ? st.puzzleRating : st.puzzleRating + 15,
        puzzleBestStreak: max(st.puzzleBestStreak, _streak),
      ));
      setState(() => _solved = true);

      if (widget.rushMode && !_rushEnded) {
        await Future.delayed(const Duration(milliseconds: 520));
        if (mounted && !_rushEnded) {
          setState(() => _loadPuzzle(_idx + 1));
        }
      }
    }
  }

  List<BoardArrow> _hintArrows() {
    if (!_showHint || _solved || _step >= _puzzle.solutionUci.length) return const [];
    final m = _pos.parseUci(_puzzle.solutionUci[_step]);
    if (m == null) return const [];
    return [BoardArrow(from: m.from, to: m.to, colorArgb: 0xCC4CAF50, thickness: 1.1)];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.isCroatian);
        final hr = settings.isCroatian;
        final mins = _timeLeftSec ~/ 60;
        final secs = _timeLeftSec % 60;
        final sideToMove = ChessPosition.fromFen(_puzzle.fen).turn;

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.rushMode ? s.puzzleRush : s.tacticalPuzzles),
            actions: [
              if (widget.rushMode)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Center(
                    child: Text(
                      '$mins:${secs.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _timeLeftSec <= 20 ? AppColors.danger : AppColors.gold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: _rushEnded
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded, size: 60, color: AppColors.gold),
                          const SizedBox(height: 12),
                          Text(
                            '${s.score}: $_score',
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${s.best}: ${_storage.stats.value.puzzleRushBest}',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 16),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _order.shuffle(_rng);
                                _score = 0;
                                _strikes = 0;
                                _rushEnded = false;
                                _timeLeftSec = widget.rushDurationSec;
                                _loadPuzzle(0);
                              });
                              _timer = Timer.periodic(const Duration(seconds: 1), (_) {
                                if (!mounted || _rushEnded) return;
                                setState(() {
                                  _timeLeftSec--;
                                  if (_timeLeftSec <= 0) _endRush();
                                });
                              });
                            },
                            icon: const Icon(Icons.replay_rounded),
                            label: Text(hr ? 'Ponovi Puzzle Rush' : 'Play Again'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Status pills
                        Row(
                          children: [
                            if (widget.rushMode) ...[
                              _StatChip(label: s.score, value: '$_score', color: AppColors.accentBright),
                              const SizedBox(width: 6),
                              _StatChip(
                                label: s.strikes,
                                value: '${'✗' * _strikes}${'·' * (3 - _strikes)}',
                                color: AppColors.danger,
                              ),
                            ] else ...[
                              _StatChip(
                                label: s.rating,
                                value: '${_storage.stats.value.puzzleRating}',
                                color: AppColors.gold,
                              ),
                              const SizedBox(width: 6),
                              _StatChip(
                                label: hr ? 'Niz' : 'Streak',
                                value: '$_streak',
                                color: AppColors.accentBright,
                              ),
                            ],
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${_puzzle.theme(hr)} · ${_puzzle.rating}',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Feedback banner
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _solved
                                ? AppColors.accent.withValues(alpha: 0.2)
                                : (_wrongFlash
                                    ? AppColors.danger.withValues(alpha: 0.22)
                                    : AppColors.surface),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _solved
                                  ? AppColors.accent
                                  : (_wrongFlash ? AppColors.danger : AppColors.border),
                            ),
                          ),
                          child: Text(
                            _solved
                                ? s.puzzleSolved
                                : (_wrongFlash
                                    ? s.puzzleWrong
                                    : (hr
                                        ? '${sideToMove == Side.white ? "Bijeli" : "Crni"} na potezu — pronađi najbolji potez!'
                                        : '${sideToMove == Side.white ? "White" : "Black"} to move — find the winning tactic!')),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ChessBoardWidget(
                          position: _pos,
                          orientation: sideToMove,
                          theme: BoardThemeConfig.byId(settings.boardThemeId),
                          pieceStyle: PieceStyle.byId(settings.pieceStyleId),
                          showCoords: settings.showCoords,
                          showLegalMoves: settings.showLegalMoves,
                          interactive: !_solved && !_rushEnded,
                          lastMoveFrom: _lastFrom,
                          lastMoveTo: _lastTo,
                          arrows: _hintArrows(),
                          onMove: _onMove,
                        ),
                        if (_showHint && !_solved) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(_puzzle.hint(hr),
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (!widget.rushMode)
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _solved
                                      ? null
                                      : () => setState(() => _showHint = true),
                                  icon: const Icon(Icons.lightbulb_outline_rounded),
                                  label: Text(s.hint),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => setState(() => _loadPuzzle(_idx + 1)),
                                  icon: const Icon(Icons.navigate_next_rounded),
                                  label: Text(s.nextPuzzle),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          Text(value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}
