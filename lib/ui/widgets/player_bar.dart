import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/chess_types.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';

class PlayerBar extends StatelessWidget {
  final String name;
  final String subtitle;
  final Side side;
  final bool isTurn;
  final bool isEngine;
  final bool isThinking;
  final List<PieceType> capturedPieces;
  final int materialAdv; // positive if this player is ahead
  final int? clockMs; // null = unlimited
  final PieceStyle pieceStyle;

  const PlayerBar({
    super.key,
    required this.name,
    required this.subtitle,
    required this.side,
    required this.isTurn,
    this.isEngine = false,
    this.isThinking = false,
    this.capturedPieces = const [],
    this.materialAdv = 0,
    this.clockMs,
    this.pieceStyle = PieceStyle.cburnett,
  });

  String _formatClock(int ms) {
    final totalSec = (ms / 1000).ceil().clamp(0, 99999);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    if (ms < 10000 && ms > 0) {
      final tenths = (ms % 1000) ~/ 100;
      return '$m:${s.toString().padLeft(2, '0')}.$tenths';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final oppColorChar = side == Side.white ? 'b' : 'w';
    final lowTime = clockMs != null && clockMs! < 20000;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isTurn ? AppColors.accent.withValues(alpha: 0.7) : AppColors.border,
          width: isTurn ? 1.3 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: side == Side.white
                  ? const Color(0xFFECEFE9)
                  : const Color(0xFF2B3135),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Icon(
                isEngine ? Icons.memory_rounded : Icons.person_rounded,
                size: 18,
                color: side == Side.white
                    ? const Color(0xFF1F2428)
                    : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHigh,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    if (isThinking) ...[
                      const SizedBox(width: 6),
                      const SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: AppColors.accentBright,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                SizedBox(
                  height: 15,
                  child: Row(
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final pt in capturedPieces.take(12))
                                SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: SvgPicture.asset(
                                    'assets/pieces/${pieceStyle.folder}/$oppColorChar${pt.lowerChar.toUpperCase()}.svg',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (materialAdv > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '+$materialAdv',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (clockMs != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isTurn
                    ? (lowTime
                        ? AppColors.danger
                        : const Color(0xFFF0F2EE))
                    : AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _formatClock(clockMs!),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isTurn
                      ? (lowTime ? Colors.white : const Color(0xFF14181A))
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
