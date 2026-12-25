import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../engine/engine_models.dart';
import '../../engine/stockfish_service.dart';
import '../../theme/app_theme.dart';

/// 5-second animated launch splash screen showcasing the 3D Blender-rendered
/// Chess trAIner emblem, studio chessboard backdrop, Exo 2 brand typography,
/// and live Stockfish 19 initialization progress (tap anywhere to skip).
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _progressCtrl;
  late final AnimationController _floatCtrl;
  Timer? _doneTimer;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..forward();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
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
    _floatCtrl.dispose();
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
            // 3D Blender-rendered atmospheric studio chessboard backdrop
            Image.asset(
              'assets/images/chess_trainer_3d_bg.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
            // Subtle dark vignette for crisp text readability
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.bg.withValues(alpha: 0.72),
                    AppColors.bg.withValues(alpha: 0.36),
                    AppColors.bg.withValues(alpha: 0.82),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 2),
                    AnimatedBuilder(
                      animation: _floatCtrl,
                      builder: (_, child) {
                        final t = Curves.easeInOut.transform(_floatCtrl.value);
                        final tiltY = (t - 0.5) * 0.24;
                        final tiltX = sin(t * pi) * 0.08;
                        final liftY = (t - 0.5) * -10.0;
                        final glow = 18.0 + 22.0 * t;
                        return Transform.translate(
                          offset: Offset(0, liftY),
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.0014)
                              ..rotateY(tiltY)
                              ..rotateX(tiltX),
                            child: Container(
                              width: 148,
                              height: 148,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(34),
                                border: Border.all(
                                  color: AppColors.gold.withValues(alpha: 0.75),
                                  width: 2.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.75),
                                    blurRadius: 28,
                                    offset: const Offset(0, 18),
                                  ),
                                  BoxShadow(
                                    color: AppColors.accent.withValues(alpha: 0.42),
                                    blurRadius: glow,
                                    spreadRadius: 2,
                                  ),
                                  BoxShadow(
                                    color: AppColors.gold.withValues(alpha: 0.2),
                                    blurRadius: glow * 0.7,
                                    spreadRadius: -2,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(32),
                                child: Image.asset(
                                  'assets/images/chess_trainer_emblem.jpg',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    // Exact requested brand name with 3D drop shadow
                    Container(
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withValues(alpha: 0.16),
                            blurRadius: 26,
                          ),
                        ],
                      ),
                      child: brandTitleText(fontSize: 38, letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Stockfish 19 · 3D UI · Master Databases',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.gold.withValues(alpha: 0.92),
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ValueListenableBuilder<EngineStatus>(
                      valueListenable: StockfishService.instance.status,
                      builder: (_, st, _) {
                        final txt = st.running
                            ? '✓ ${st.engineName} ready'
                            : (st.usingFallback
                                ? 'Engine ready (fallback)'
                                : 'Initializing Stockfish 19 SFNNv16...');
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: depthDecoration(
                            radius: 20,
                            borderColor: st.running
                                ? AppColors.accentBright.withValues(alpha: 0.45)
                                : AppColors.border,
                            elevation: 0.6,
                          ),
                          child: Text(
                            txt,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: st.running
                                  ? AppColors.accentBright
                                  : AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    // 3D beveled progress bar
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppColors.borderDark,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: AnimatedBuilder(
                        animation: _progressCtrl,
                        builder: (_, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            height: 8,
                            child: Stack(
                              children: [
                                FractionallySizedBox(
                                  widthFactor: _progressCtrl.value.clamp(0.0, 1.0),
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          AppColors.accent,
                                          AppColors.accentBright,
                                          AppColors.gold,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 3,
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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
                        color: AppColors.textSecondary.withValues(alpha: 0.65),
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
