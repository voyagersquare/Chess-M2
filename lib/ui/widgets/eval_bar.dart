import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../core/chess_types.dart';
import '../../engine/engine_models.dart';
import '../../theme/app_theme.dart';

/// Smooth real-time 3D glossy evaluation bar (vertical for landscape or horizontal for portrait).
class EvalBar extends StatelessWidget {
  final EngineEvaluation? eval;
  final Side orientation;
  final bool horizontal;

  const EvalBar({
    super.key,
    required this.eval,
    this.orientation = Side.white,
    this.horizontal = true,
  });

  double _whiteRatio() {
    if (eval == null || eval!.bestLine == null) return 0.5;
    final mate = eval!.mateIn;
    if (mate != null) {
      return mate > 0 ? 1.0 : 0.0;
    }
    final cp = (eval!.scoreCp ?? 0).clamp(-1200, 1200);
    final win = 1.0 / (1.0 + exp(-0.00368208 * cp));
    return win.clamp(0.03, 0.97);
  }

  @override
  Widget build(BuildContext context) {
    final whitePct = _whiteRatio();
    final scoreText = eval?.formatScore() ?? '0.0';
    final whiteLeading = (eval?.normalizedCp ?? 0) >= 0;

    if (horizontal) {
      return Container(
        height: 20,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.48),
              offset: const Offset(0, 2),
              blurRadius: 5,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: max(1, (whitePct * 1000).round()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFFFFF), Color(0xFFDDE3DE)],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: max(1, ((1 - whitePct) * 1000).round()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF39424A), Color(0xFF191E22)],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // Subtle 3D glass sheen across top half
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.25),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Align(
                    alignment:
                        whiteLeading ? Alignment.centerLeft : Alignment.centerRight,
                    child: Text(
                      scoreText,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: whiteLeading
                            ? const Color(0xFF14181C)
                            : const Color(0xFFF4F7F6),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Vertical 3D eval bar (landscape)
    final topFlex = orientation == Side.white
        ? max(1, ((1 - whitePct) * 1000).round())
        : max(1, (whitePct * 1000).round());
    final bottomFlex = 1002 - topFlex;
    final topGrad = orientation == Side.white
        ? const [Color(0xFF39424A), Color(0xFF191E22)]
        : const [Color(0xFFFFFFFF), Color(0xFFDDE3DE)];
    final bottomGrad = orientation == Side.white
        ? const [Color(0xFFFFFFFF), Color(0xFFDDE3DE)]
        : const [Color(0xFF39424A), Color(0xFF191E22)];

    return Container(
      width: 26,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            offset: const Offset(2, 2),
            blurRadius: 6,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  flex: topFlex,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: topGrad,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: bottomFlex,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: bottomGrad,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: whiteLeading && orientation == Side.black ? 4 : null,
              bottom: whiteLeading && orientation == Side.white ? 4 : null,
              child: whiteLeading
                  ? Center(
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            scoreText,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF14181C),
                            ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (!whiteLeading)
              Positioned(
                left: 0,
                right: 0,
                top: orientation == Side.white ? 4 : null,
                bottom: orientation == Side.black ? 4 : null,
                child: Center(
                  child: FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        scoreText,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF4F7F6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
