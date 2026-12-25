import 'package:material_ui/material_ui.dart';
import '../../engine/engine_models.dart';
import '../../theme/app_theme.dart';

class CoachBanner extends StatelessWidget {
  final CoachInsight? insight;
  final bool hr;
  final VoidCallback? onShowHint;

  const CoachBanner({
    super.key,
    required this.insight,
    required this.hr,
    this.onShowHint,
  });

  @override
  Widget build(BuildContext context) {
    final ins = insight;
    if (ins == null) return const SizedBox.shrink();

    final cls = ins.classification;
    final accentColor = cls != null
        ? Color(cls.colorArgb)
        : AppColors.accent;
    final isAlert = cls?.isAlert ?? false;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isAlert
            ? accentColor.withValues(alpha: 0.14)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isAlert ? accentColor.withValues(alpha: 0.65) : AppColors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: cls != null
                  ? Text(
                      cls.symbol,
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    )
                  : Icon(Icons.lightbulb_outline_rounded,
                      size: 16, color: accentColor),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ins.headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isAlert ? accentColor : AppColors.textPrimary,
                  ),
                ),
                if (ins.detail.isNotEmpty) ...[
                  const SizedBox(height: 1.5),
                  Text(
                    ins.detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      height: 1.25,
                    ),
                  ),
                ],
                if (ins.motives.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 3,
                    children: ins.motives
                        .map((m) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                m,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          if (onShowHint != null && ins.betterMoveUci != null)
            IconButton(
              onPressed: onShowHint,
              tooltip: hr ? 'Prikaži strelicu' : 'Show arrow',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.alt_route_rounded,
                  size: 18, color: AppColors.accentBright),
            ),
        ],
      ),
    );
  }
}
