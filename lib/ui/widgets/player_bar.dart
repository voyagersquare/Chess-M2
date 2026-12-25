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
      decoration: depthDecoration(
        topColor: isTurn ? const Color(0xFF23302A) : AppColors.surfaceTop,
        bottomColor: AppColors.surface,
        borderColor: isTurn ? AppColors.accentBright.withValues(alpha: 0.72) : AppColors.border,
        borderWidth: isTurn ? 1.35 : 1.0,
        radius: 12,
        glowColor: isTurn ? AppColors.accent : null,
        elevation: isTurn ? 0.9 : 0.6,
      ),
      child: Row(
        children: [
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: side == Side.white
                    ? const [Color(0xFFFFFFFF), Color(0xFFD0D8D2)]
                    : const [Color(0xFF3E4952), Color(0xFF1F262B)],
              ),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: side == Side.white ? Colors.white70 : AppColors.border,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  offset: const Offset(0, 2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: Center(
              child: Icon(
                isEngine ? Icons.memory_rounded : Icons.person_rounded,
                size: 18,
                color: side == Side.white
                    ? const Color(0xFF1A2024)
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
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.bg.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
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
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isTurn
                      ? (lowTime
                          ? const [Color(0xFFFF6D66), AppColors.danger]
                          : const [Color(0xFFFFFFFF), Color(0xFFDDE3DE)])
                      : const [Color(0xFF141A1F), Color(0xFF1E262E)],
                ),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: isTurn
                      ? (lowTime ? const Color(0xFFFF9B96) : Colors.white)
                      : AppColors.border,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isTurn && lowTime ? AppColors.danger : Colors.black)
                        .withValues(alpha: 0.45),
                    offset: const Offset(0, 2),
                    blurRadius: 5,
                  ),
                ],
              ),
              child: Text(
                _formatClock(clockMs!),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isTurn
                      ? (lowTime ? Colors.white : const Color(0xFF11161A))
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
