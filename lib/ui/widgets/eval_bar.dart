import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../core/chess_types.dart';
import '../../engine/engine_models.dart';

/// Smooth real-time evaluation bar (vertical for split layout or horizontal for compact portrait).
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
    // Smooth sigmoid matching Lichess eval bar feel
    final win = 1.0 / (1.0 + exp(-0.00368208 * cp));
    return win.clamp(0.03, 0.97);
  }

  @override
  Widget build(BuildContext context) {
    final whitePct = _whiteRatio();
    final scoreText = eval?.formatScore() ?? '0.0';
    final whiteLeading = (eval?.normalizedCp ?? 0) >= 0;

    if (horizontal) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: SizedBox(
          height: 18,
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: max(1, (whitePct * 1000).round()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      color: const Color(0xFFF0F2EE),
                    ),
                  ),
                  Expanded(
                    flex: max(1, ((1 - whitePct) * 1000).round()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      color: const Color(0xFF282D30),
                    ),
                  ),
                ],
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Align(
                    alignment:
                        whiteLeading ? Alignment.centerLeft : Alignment.centerRight,
                    child: Text(
                      scoreText,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: whiteLeading
                            ? const Color(0xFF1A1F22)
                            : const Color(0xFFF1F5F4),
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

    // Vertical eval bar (for landscape split layout)
    final topFlex = orientation == Side.white
        ? max(1, ((1 - whitePct) * 1000).round())
        : max(1, (whitePct * 1000).round());
    final bottomFlex = 1002 - topFlex;
    final topColor = orientation == Side.white
        ? const Color(0xFF282D30)
        : const Color(0xFFF0F2EE);
    final bottomColor = orientation == Side.white
        ? const Color(0xFFF0F2EE)
        : const Color(0xFF282D30);

    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        width: 24,
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  flex: topFlex,
                  child: Container(color: topColor),
                ),
                Expanded(
                  flex: bottomFlex,
                  child: Container(color: bottomColor),
                ),
              ],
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
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1A1F22),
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
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFF1F5F4),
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
