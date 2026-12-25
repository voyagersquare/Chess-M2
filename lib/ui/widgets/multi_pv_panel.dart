import 'package:material_ui/material_ui.dart';
import '../../core/chess_position.dart';
import '../../engine/engine_models.dart';
import '../../theme/app_theme.dart';

class MultiPvPanel extends StatelessWidget {
  final ChessPosition position;
  final EngineEvaluation? evaluation;
  final bool hr;
  final void Function(PvLine line)? onTapLine;

  const MultiPvPanel({
    super.key,
    required this.position,
    required this.evaluation,
    required this.hr,
    this.onTapLine,
  });

  String _formatNps(int nps) {
    if (nps >= 1000000) return '${(nps / 1000000).toStringAsFixed(1)} MN/s';
    if (nps >= 1000) return '${(nps / 1000).toStringAsFixed(0)} kN/s';
    if (nps > 0) return '$nps N/s';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final ev = evaluation;
    final lines = ev?.lines ?? [];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.memory_rounded,
                  size: 14, color: AppColors.accentBright),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  ev?.engineName ?? 'Stockfish 19',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (ev != null && ev.depth > 0)
                Text(
                  'd${ev.depth}${ev.nps > 0 ? ' · ${_formatNps(ev.nps)}' : ''}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          // WDL bar if provided by Stockfish 19
          if (ev?.bestLine?.wdlWin != null) ...[
            const SizedBox(height: 6),
            _WdlBar(
              win: ev!.bestLine!.wdlWin!,
              draw: ev.bestLine!.wdlDraw ?? 0,
              loss: ev.bestLine!.wdlLoss ?? 0,
            ),
          ],
          const SizedBox(height: 6),
          if (lines.isEmpty)
            Text(
              hr ? 'Čekam analizu...' : 'Waiting for engine lines...',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            )
          else
            ...lines.take(3).map((line) {
              final sanMoves = position.uciLineToSan(line.pvUci, maxMoves: 6);
              final isWhiteGood = line.normalizedCp >= 0;
              return InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: onTapLine != null ? () => onTapLine!(line) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3.5, horizontal: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: isWhiteGood
                              ? const Color(0xFFECEFE9)
                              : const Color(0xFF282D30),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Center(
                          child: Text(
                            line.formatScore(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: isWhiteGood
                                  ? const Color(0xFF14181A)
                                  : const Color(0xFFF1F5F4),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          sanMoves.join(' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _WdlBar extends StatelessWidget {
  final int win;
  final int draw;
  final int loss;

  const _WdlBar({required this.win, required this.draw, required this.loss});

  @override
  Widget build(BuildContext context) {
    final total = (win + draw + loss).clamp(1, 3000);
    final wPct = (win * 100 / total).round();
    final dPct = (draw * 100 / total).round();
    final lPct = (100 - wPct - dPct).clamp(0, 100);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 6,
            child: Row(
              children: [
                if (win > 0)
                  Expanded(
                    flex: win,
                    child: Container(color: const Color(0xFFF0F2EE)),
                  ),
                if (draw > 0)
                  Expanded(
                    flex: draw,
                    child: Container(color: const Color(0xFF7B8794)),
                  ),
                if (loss > 0)
                  Expanded(
                    flex: loss,
                    child: Container(color: const Color(0xFF282D30)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('W $wPct%',
                style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
            Text('D $dPct%',
                style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
            Text('B $lPct%',
                style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary)),
          ],
        ),
      ],
    );
  }
}
