import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';
import '../widgets/chess_board_widget.dart';

class BoardVisionScreen extends StatefulWidget {
  const BoardVisionScreen({super.key});

  @override
  State<BoardVisionScreen> createState() => _BoardVisionScreenState();
}

class _BoardVisionScreenState extends State<BoardVisionScreen> {
  final _storage = StorageService.instance;
  final _rng = Random();

  int _durationSec = 30;
  int _timeLeft = 30;
  bool _running = false;
  bool _finished = false;
  bool _showCoords = false;
  Side _orientation = Side.white;

  int _targetSq = 28; // e4
  int _hits = 0;
  int _attempts = 0;
  bool? _lastCorrect;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    setState(() {
      _running = true;
      _finished = false;
      _timeLeft = _durationSec;
      _hits = 0;
      _attempts = 0;
      _lastCorrect = null;
      _targetSq = _rng.nextInt(64);
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _timeLeft--;
        if (_timeLeft <= 0) {
          _running = false;
          _finished = true;
          _timer?.cancel();
          SoundService.instance.playGameEnd();
          final st = _storage.stats.value;
          if (_durationSec == 30 && _hits > st.visionBest30s) {
            _storage.updateStats(st.copyWith(visionBest30s: _hits));
          } else if (_durationSec == 60 && _hits > st.visionBest60s) {
            _storage.updateStats(st.copyWith(visionBest60s: _hits));
          }
        }
      });
    });
  }

  void _onTapSquare(int sq) {
    if (!_running) return;
    final ok = sq == _targetSq;
    setState(() {
      _attempts++;
      _lastCorrect = ok;
      if (ok) {
        _hits++;
        SoundService.instance.playMove();
        _targetSq = _rng.nextInt(64);
      } else {
        SoundService.instance.playPuzzleFail();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: _storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.isCroatian);
        final hr = settings.isCroatian;
        final acc = _attempts == 0 ? 100 : (_hits * 100 / _attempts).round();
        final best = _durationSec == 30
            ? _storage.stats.value.visionBest30s
            : _storage.stats.value.visionBest60s;

        return Scaffold(
          appBar: AppBar(title: Text(s.boardVision)),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${s.score}: $_hits ($acc%)',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text('${s.best}: $best',
                          style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
                      Text(
                        '${_timeLeft}s',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: _timeLeft <= 8 && _running ? AppColors.danger : AppColors.accentBright,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      ChessBoardWidget(
                        position: ChessPosition.initial(),
                        orientation: _orientation,
                        theme: BoardThemeConfig.byId(settings.boardThemeId),
                        pieceStyle: PieceStyle.byId(settings.pieceStyleId),
                        showCoords: _showCoords,
                        showLegalMoves: false,
                        interactive: false,
                        enableBoardTapOnly: _running,
                        onSquareTap: _onTapSquare,
                      ),
                      if (_running)
                        IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                            decoration: BoxDecoration(
                              color: (_lastCorrect == true
                                      ? AppColors.accent
                                      : (_lastCorrect == false ? AppColors.danger : Colors.black))
                                  .withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              squareName(_targetSq),
                              style: const TextStyle(
                                fontSize: 42,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_finished)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.accent),
                      ),
                      child: Text(
                        hr
                            ? 'Gotovo! Pogodaka: $_hits · Točnost: $acc% · Rekord: $best'
                            : 'Done! Score: $_hits · Accuracy: $acc% · Best: $best',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('30s'),
                        selected: _durationSec == 30,
                        onSelected: _running
                            ? null
                            : (_) => setState(() {
                                  _durationSec = 30;
                                  _timeLeft = 30;
                                }),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('60s'),
                        selected: _durationSec == 60,
                        onSelected: _running
                            ? null
                            : (_) => setState(() {
                                  _durationSec = 60;
                                  _timeLeft = 60;
                                }),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: s.flip,
                        onPressed: () =>
                            setState(() => _orientation = _orientation.opposite),
                        icon: const Icon(Icons.screen_rotation_alt_rounded),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.showCoords),
                    value: _showCoords,
                    onChanged: (v) => setState(() => _showCoords = v),
                  ),
                  ElevatedButton.icon(
                    onPressed: _running ? null : _start,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(s.start),
                  ),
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
