import 'package:material_ui/material_ui.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../data/opening_database_service.dart';
import '../../theme/app_theme.dart';

class OpeningBookPanel extends StatefulWidget {
  final ChessPosition position;
  final List<String> playedSanMoves;
  final bool hr;
  final bool allowPlayMove;
  final void Function(ChessMove move)? onSelectMove;
  final void Function(String uci)? onHighlightUci;

  const OpeningBookPanel({
    super.key,
    required this.position,
    required this.playedSanMoves,
    required this.hr,
    this.allowPlayMove = true,
    this.onSelectMove,
    this.onHighlightUci,
  });

  @override
  State<OpeningBookPanel> createState() => _OpeningBookPanelState();
}

class _OpeningBookPanelState extends State<OpeningBookPanel> {
  final _db = OpeningDatabaseService.instance;
  String _source = 'gm2001'; // gm2001 | komodo | rodent | masters | lichess
  ExplorerResult? _result;
  bool _loading = false;
  int _reqToken = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant OpeningBookPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position.fen != widget.position.fen) {
      _load();
    }
  }

  Future<void> _load() async {
    final token = ++_reqToken;
    await _db.ensureLoaded();
    if (!mounted || token != _reqToken) return;

    if (_source == 'masters' || _source == 'lichess') {
      // Show offline instantly while querying live Lichess Masters/Global DB
      final offline = _db.lookupOfflineBook(
        widget.position,
        playedSanMoves: widget.playedSanMoves,
        bookId: 'gm2001',
      );
      setState(() {
        _result = offline;
        _loading = true;
      });
      final online = await _db.queryMastersOnline(
        widget.position,
        playedSanMoves: widget.playedSanMoves,
        lichessGlobal: _source == 'lichess',
      );
      if (!mounted || token != _reqToken) return;
      setState(() {
        _result = online;
        _loading = false;
      });
    } else {
      final res = _db.lookupOfflineBook(
        widget.position,
        playedSanMoves: widget.playedSanMoves,
        bookId: _source,
      );
      setState(() {
        _result = res;
        _loading = false;
      });
    }
  }

  String _fmtCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '$n';
  }

  @override
  Widget build(BuildContext context) {
    final res = _result;
    final hr = widget.hr;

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
          // Header + active opening name
          Row(
            children: [
              const Icon(Icons.menu_book_rounded, size: 14, color: AppColors.gold),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  res?.openingName != null
                      ? '${res!.eco ?? ''} · ${res.openingName}'
                      : (hr ? 'Knjiga otvaranja & Master baze' : 'Opening Book & Master DBs'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.gold,
                  ),
                ),
              ),
              if (_loading)
                const SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.gold),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Source pills (Offline GM/Komodo/Rodent + Online Lichess Masters/Global)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _srcPill('gm2001', 'GM 2530+'),
                _srcPill('komodo', 'Komodo'),
                _srcPill('rodent', 'Rodent'),
                _srcPill('masters', 'Masters 🌐'),
                _srcPill('lichess', 'Lichess 🌐'),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (res == null || res.moves.isEmpty)
            Text(
              hr
                  ? 'Izvan teorije za ovu bazu (Chess960 ili duboka pozicija).'
                  : 'Out of book for this database.',
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            )
          else ...[
            ...res.moves.take(6).map((m) {
              final total = m.total.clamp(1, 1 << 30);
              return InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  widget.onHighlightUci?.call(m.uci);
                  if (widget.allowPlayMove && widget.onSelectMove != null) {
                    final mv = widget.position.parseUci(m.uci) ??
                        widget.position.parseSan(m.san);
                    if (mv != null) widget.onSelectMove!(mv);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3.5, horizontal: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(
                          m.san,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          _fmtCount(m.total),
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Expanded(
                        child: m.isOnlineMaster
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: SizedBox(
                                  height: 8,
                                  child: Row(
                                    children: [
                                      if (m.white > 0)
                                        Expanded(
                                          flex: m.white,
                                          child: Container(color: const Color(0xFFF0F2EE)),
                                        ),
                                      if (m.draws > 0)
                                        Expanded(
                                          flex: m.draws,
                                          child: Container(color: const Color(0xFF7B8794)),
                                        ),
                                      if (m.black > 0)
                                        Expanded(
                                          flex: m.black,
                                          child: Container(color: const Color(0xFF282D30)),
                                        ),
                                    ],
                                  ),
                                ),
                              )
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: (m.white / (res.white.clamp(1, 1 << 30)))
                                      .clamp(0.05, 1.0),
                                  minHeight: 7,
                                  backgroundColor: AppColors.surfaceHigh,
                                  color: AppColors.gold,
                                ),
                              ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 34,
                        child: Text(
                          m.averageRating != null
                              ? '${m.averageRating}'
                              : '${((m.total * 100) / total).clamp(0, 100).round()}%',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (res.topGames.isNotEmpty) ...[
              const Divider(height: 10),
              Text(
                hr ? 'Poznate Master partije:' : 'Top Master Games:',
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 3),
              ...res.topGames.take(3).map((g) => Text(
                    '• ${g.white} (${g.whiteRating}) vs ${g.black} (${g.blackRating}) · ${g.year} (${g.winner})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  )),
            ],
          ],
        ],
      ),
    );
  }

  Widget _srcPill(String id, String label) {
    final sel = _source == id;
    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () {
          setState(() => _source = id);
          _load();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: sel ? AppColors.gold.withValues(alpha: 0.22) : AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: sel ? AppColors.gold : AppColors.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: sel ? AppColors.gold : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
