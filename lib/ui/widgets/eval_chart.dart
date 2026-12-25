import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../theme/app_theme.dart';

/// Interactive evaluation swing chart — tap anywhere to jump to that ply in replay.
class EvalChart extends StatelessWidget {
  final List<int> evalsCp; // normalized centipawns per ply (index 0 = start)
  final int currentPly;
  final void Function(int ply)? onSelectPly;

  const EvalChart({
    super.key,
    required this.evalsCp,
    required this.currentPly,
    this.onSelectPly,
  });

  @override
  Widget build(BuildContext context) {
    if (evalsCp.length < 2) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (_, constraints) {
        final w = constraints.maxWidth;
        return GestureDetector(
          onTapDown: onSelectPly == null
              ? null
              : (d) {
                  final frac = (d.localPosition.dx / w).clamp(0.0, 1.0);
                  final idx = (frac * (evalsCp.length - 1)).round();
                  onSelectPly!(idx);
                },
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              color: const Color(0xFF23282C),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: CustomPaint(
                size: Size(w, 68),
                painter: _EvalChartPainter(
                  evalsCp: evalsCp,
                  currentPly: currentPly,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EvalChartPainter extends CustomPainter {
  final List<int> evalsCp;
  final int currentPly;

  _EvalChartPainter({required this.evalsCp, required this.currentPly});

  double _toY(int cp, double h) {
    final clamped = cp.clamp(-800, 800);
    // Win-chance curve looks cleaner than raw linear CP
    final win = 1.0 / (1.0 + exp(-0.004 * clamped));
    return h * (1.0 - win);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final midY = h / 2;
    final count = evalsCp.length;

    // Area fill for White advantage
    final area = Path()..moveTo(0, h);
    final line = Path();
    for (var i = 0; i < count; i++) {
      final x = count == 1 ? 0.0 : (i / (count - 1)) * w;
      final y = _toY(evalsCp[i], h);
      area.lineTo(x, y);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    area.lineTo(w, h);
    area.close();

    canvas.drawPath(
      area,
      Paint()..color = const Color(0xFFE9EDE6).withValues(alpha: 0.78),
    );
    canvas.drawLine(
      Offset(0, midY),
      Offset(w, midY),
      Paint()
        ..color = AppColors.accent.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Current ply vertical cursor
    final idx = currentPly.clamp(0, count - 1);
    final cx = count == 1 ? 0.0 : (idx / (count - 1)) * w;
    final cy = _toY(evalsCp[idx], h);
    canvas.drawLine(
      Offset(cx, 0),
      Offset(cx, h),
      Paint()
        ..color = AppColors.gold
        ..strokeWidth = 1.8,
    );
    canvas.drawCircle(
      Offset(cx, cy),
      4,
      Paint()..color = AppColors.gold,
    );
  }

  @override
  bool shouldRepaint(covariant _EvalChartPainter oldDelegate) =>
      oldDelegate.evalsCp != evalsCp || oldDelegate.currentPly != currentPly;
}
