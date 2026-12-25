import 'dart:convert';
import 'package:flutter/services.dart';
import 'puzzles_data.dart';

class LichessPuzzleEntry {
  final String id;
  final String fen;
  /// Index 0 is the opponent's blunder move (played automatically on load!).
  /// Indices 1, 3, 5... are the player's winning moves; 2, 4... opponent replies.
  final List<String> movesUci;
  final int rating;
  final List<String> themes;

  const LichessPuzzleEntry({
    required this.id,
    required this.fen,
    required this.movesUci,
    required this.rating,
    required this.themes,
  });

  String primaryThemeLabel(bool hr) {
    final t = themes.firstWhere(
      (x) => !const {'short', 'long', 'veryLong', 'oneMove', 'advantage', 'crushing', 'middlegame', 'endgame', 'opening'}.contains(x),
      orElse: () => themes.isNotEmpty ? themes.first : 'tactics',
    );
    return _translateTheme(t, hr);
  }

  static String _translateTheme(String t, bool hr) => switch (t) {
        'mate' || 'mateIn1' => hr ? 'Mat u 1' : 'Mate in 1',
        'mateIn2' => hr ? 'Mat u 2' : 'Mate in 2',
        'mateIn3' => hr ? 'Mat u 3' : 'Mate in 3',
        'backRankMate' => hr ? 'Mat po zadnjem redu' : 'Back-Rank Mate',
        'smotheredMate' => hr ? 'Ugušeni mat' : 'Smothered Mate',
        'arabianMate' => hr ? 'Arapski mat' : 'Arabian Mate',
        'fork' => hr ? 'Vilica' : 'Fork',
        'pin' => hr ? 'Vezivanje' : 'Pin',
        'skewer' => hr ? 'Ražanj' : 'Skewer',
        'discoveredAttack' => hr ? 'Otkriveni napad' : 'Discovered Attack',
        'deflection' => hr ? 'Odvlačenje' : 'Deflection',
        'hangingPiece' => hr ? 'Nezaštićena figura' : 'Hanging Piece',
        'sacrifice' => hr ? 'Žrtva' : 'Sacrifice',
        'promotion' => hr ? 'Promocija' : 'Promotion',
        'rookEndgame' => hr ? 'Topovska završnica' : 'Rook Endgame',
        'pawnEndgame' => hr ? 'Pješačka završnica' : 'Pawn Endgame',
        'queenEndgame' => hr ? 'Damina završnica' : 'Queen Endgame',
        'discoveredCheck' => hr ? 'Otkriveni šah' : 'Discovered Check',
        'doubleCheck' => hr ? 'Dvostruki šah' : 'Double Check',
        'trappedPiece' => hr ? 'Zarobljena figura' : 'Trapped Piece',
        'attraction' => hr ? 'Mamljenje' : 'Attraction',
        'crushing' => hr ? 'Odlučujući udar' : 'Crushing',
        'advantage' => hr ? 'Taktika' : 'Tactic',
        'endgame' => hr ? 'Završnica' : 'Endgame',
        'middlegame' => hr ? 'Središnjica' : 'Middlegame',
        'opening' => hr ? 'Otvaranje' : 'Opening',
        _ => hr ? 'Taktika' : 'Tactic',
      };
}

class LichessPuzzlesLoader {
  LichessPuzzlesLoader._();
  static final LichessPuzzlesLoader instance = LichessPuzzlesLoader._();

  List<LichessPuzzleEntry>? _cache;

  Future<List<LichessPuzzleEntry>> loadAll() async {
    if (_cache != null) return _cache!;
    final result = <LichessPuzzleEntry>[];
    try {
      final raw = await rootBundle.loadString('assets/puzzles/lichess_puzzles.json');
      final list = jsonDecode(raw) as List<dynamic>;
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        final moves = (item['m'] as List<dynamic>).map((e) => e.toString()).toList();
        if (moves.length < 2) continue;
        result.add(LichessPuzzleEntry(
          id: (item['id'] ?? '').toString(),
          fen: (item['fen'] ?? '').toString(),
          movesUci: moves,
          rating: item['r'] as int? ?? 1200,
          themes: (item['t'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        ));
      }
    } catch (_) {}

    // Fallback to built-in curated puzzles if asset unavailable
    if (result.isEmpty) {
      for (final p in kPuzzlesCatalog) {
        result.add(LichessPuzzleEntry(
          id: p.id,
          fen: p.fen,
          movesUci: p.solutionUci,
          rating: p.rating,
          themes: [p.themeEn],
        ));
      }
    }
    _cache = result;
    return result;
  }
}
