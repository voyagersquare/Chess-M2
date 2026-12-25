import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../engine/engine_models.dart';
import '../../engine/stockfish_service.dart';
import '../../theme/app_theme.dart';

/// 5-second animated launch splash screen showing Stockfish 19 initialization,
/// golden Staunton knight emblem glow, and optional tap-to-skip.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _progressCtrl;
  late final AnimationController _pulseCtrl;
  Timer? _doneTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..forward();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _doneTimer = Timer(const Duration(seconds: 5), _finish);
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    _doneTimer?.cancel();
    widget.onFinished();
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _progressCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle emerald gradient radial backdrop
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.15),
                  radius: 0.95,
                  colors: [
                    Color(0xFF1F3326),
                    Color(0xFF121619),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 2),
                    AnimatedBuilder(
                      animation: _pulseCtrl,
                      builder: (_, child) {
                        final scale = 0.96 + 0.08 * _pulseCtrl.value;
                        final glow = 16.0 + 26.0 * _pulseCtrl.value;
                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 118,
                            height: 118,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B2B21),
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.7),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.accent.withValues(alpha: 0.35),
                                  blurRadius: glow,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text(
                                '♞',
                                style: TextStyle(
                                  fontSize: 74,
                                  color: AppColors.gold,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 26),
                    const Text(
                      'CHESS M2',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Stockfish 19 · Master Databases · Free Coach',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentBright,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 22),
                    ValueListenableBuilder<EngineStatus>(
                      valueListenable: StockfishService.instance.status,
                      builder: (_, st, _) {
                        final txt = st.running
                            ? '✓ ${st.engineName} ready'
                            : (st.usingFallback
                                ? 'Engine ready (fallback)'
                                : 'Initializing Stockfish 19 SFNNv16...');
                        return Text(
                          txt,
                          style: TextStyle(
                            fontSize: 12,
                            color: st.running
                                ? AppColors.accentBright
                                : AppColors.textSecondary,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    AnimatedBuilder(
                      animation: _progressCtrl,
                      builder: (_, _) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: _progressCtrl.value,
                            minHeight: 6,
                            backgroundColor: AppColors.surfaceHigh,
                            color: AppColors.accentBright,
                          ),
                        );
                      },
                    ),
                    const Spacer(flex: 2),
                    const Text(
                      '"Play the opening like a book, the middlegame like a magician, and the endgame like a machine."',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Tap anywhere to skip · 5s',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
