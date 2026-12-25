import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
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

  String _explainMotive(String tag) {
    final lower = tag.toLowerCase();
    if (lower.contains('šah') || lower.contains('check')) {
      return hr
          ? 'ŠAH! Protivnički kralj je izravno napadnut. Mora se pomaknuti, blokirati napad ili uzeti napadačku figuru.'
          : 'CHECK! The enemy king is directly attacked and must move, block, or capture the attacker.';
    }
    if (lower.contains('materijal') || lower.contains('material')) {
      return hr
          ? 'Prednost u materijalu znači veću ukupnu vrijednost figura (P=1, S/L=3, T=5, D=9). Kad vodiš, pojednostavljuj poziciju izmjenama.'
          : 'Material advantage means higher total piece value (P=1, N/B=3, R=5, Q=9). When ahead, simplify into a won endgame.';
    }
    if (lower.contains('centr') || lower.contains('center')) {
      return hr
          ? 'Kontrola centra (e4, d4, e5, d5) daje figurama veću pokretljivost i lakši napad na oba krila.'
          : 'Controlling the center (e4, d4, e5, d5) maximizes piece mobility and enables attacks on both flanks.';
    }
    if (lower.contains('nezaštićen') || lower.contains('hanging')) {
      return hr
          ? 'Nezaštićena (viseća) figura je napadnuta, a nije dovoljno branjena. Provjeri možeš li je obraniti, skloniti ili napasti jaču figuru!'
          : 'A hanging piece is attacked without enough defenders. Defend it, retreat it, or create a stronger counter-threat.';
    }
    if (lower.contains('sigurnost') || lower.contains('safety')) {
      return hr
          ? 'Sigurnost kralja je najvažniji faktor u šahu. Rokada sklanja kralja iz centra i uključuje topa u igru.'
          : 'King safety is paramount. Castling tucks the king away from central files and brings the rook into play.';
    }
    if (lower.contains('kralj u centru') || lower.contains('king in center')) {
      return hr
          ? 'Kralj ostavljen u centru postaje meta kad se otvore e- ili d-linija. Odmah pripremi rokadu ili otvori linije protiv protivnika!'
          : 'A king left in the center becomes a tactical target once central files open. Castle or strike immediately!';
    }
    if (lower.contains('prohodni') || lower.contains('passed')) {
      return hr
          ? 'Prohodni pješak nema protivničkih pješaka ispred sebe ni na susjednim linijama. Velika prednost u završnici jer prijeti promocijom.'
          : 'A passed pawn has no enemy pawns blocking or guarding its path to promotion — a decisive endgame asset.';
    }
    if (lower.contains('aktivnost') || lower.contains('activity')) {
      return hr
          ? 'Aktivnost figura znači brži razvoj lakih figura (skakača i lovaca) prema centru i otvorenim linijama.'
          : 'Piece activity favors the side with better-developed knights and bishops controlling open diagonals and files.';
    }
    return hr
        ? 'Taktički/strateški motiv u ovoj poziciji. Analiziraj najjaču liniju Stockfisha 19 za točan plan.'
        : 'Key tactical/strategic theme here. Check Stockfish 19\'s top line for the concrete continuation.';
  }

  void _showMotiveDialog(BuildContext context, String tag) {
    final text = _explainMotive(tag);
    SoundService.instance.speak('$tag. $text');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.psychology_rounded, color: AppColors.gold, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(tag, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        content: Text(text, style: const TextStyle(color: AppColors.textPrimary, height: 1.45)),
        actions: [
          TextButton(
            onPressed: () => SoundService.instance.speak(text, force: true),
            child: const Icon(Icons.volume_up_rounded, size: 20),
          ),
          ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ins = insight;
    if (ins == null) return const SizedBox.shrink();

    final cls = ins.classification;
    final accentColor = cls != null ? Color(cls.colorArgb) : AppColors.accent;
    final isAlert = cls?.isAlert ?? false;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isAlert ? accentColor.withValues(alpha: 0.14) : AppColors.surface,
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
                  : Icon(Icons.lightbulb_outline_rounded, size: 16, color: accentColor),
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
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: ins.motives
                        .map((m) => InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => _showMotiveDialog(context, m),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceHigh,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.gold.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      m,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    const Icon(Icons.info_outline_rounded,
                                        size: 10.5, color: AppColors.gold),
                                  ],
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
              icon: const Icon(Icons.alt_route_rounded, size: 18, color: AppColors.accentBright),
            ),
        ],
      ),
    );
  }
}
