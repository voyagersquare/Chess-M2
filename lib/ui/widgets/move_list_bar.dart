import 'package:material_ui/material_ui.dart';
import '../../core/chess_types.dart';
import '../../engine/engine_models.dart';
import '../../theme/app_theme.dart';

class MoveListBar extends StatefulWidget {
  final List<PlayedMove> moves;
  final int currentIndex; // -1 = start position, 0..moves.length-1
  final Map<int, MoveClassification> classificationsByPly;
  final void Function(int index) onSelectIndex;

  const MoveListBar({
    super.key,
    required this.moves,
    required this.currentIndex,
    this.classificationsByPly = const {},
    required this.onSelectIndex,
  });

  @override
  State<MoveListBar> createState() => _MoveListBarState();
}

class _MoveListBarState extends State<MoveListBar> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant MoveListBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex && _scroll.hasClients) {
      final target = (widget.currentIndex * 66.0).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.moves.isEmpty) {
      return const SizedBox(height: 32);
    }
    return SizedBox(
      height: 32,
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        itemCount: widget.moves.length,
        itemBuilder: (_, idx) {
          final m = widget.moves[idx];
          final active = idx == widget.currentIndex;
          final cls = widget.classificationsByPly[m.ply];
          final showNum = m.piece.side == Side.white;
          final numLabel = '${(m.ply + 1) ~/ 2}. ';

          return Padding(
            padding: const EdgeInsets.only(right: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () => widget.onSelectIndex(idx),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.accent.withValues(alpha: 0.28)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: active ? AppColors.accent : AppColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showNum)
                      Text(
                        numLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    Text(
                      m.san,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (cls != null && cls != MoveClassification.good) ...[
                      const SizedBox(width: 3),
                      Text(
                        cls.symbol,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(cls.colorArgb),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
