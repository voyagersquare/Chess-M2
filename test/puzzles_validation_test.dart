import 'package:flutter_test/flutter_test.dart';
import 'package:chess_m2/core/chess_position.dart';
import 'package:chess_m2/data/openings_data.dart';
import 'package:chess_m2/data/puzzles_data.dart';

void main() {
  test('every tactical puzzle FEN and solution move is 100% legal', () {
    for (final p in kPuzzlesCatalog) {
      expect(
        ChessPosition.validateFen(p.fen),
        isNull,
        reason: 'Puzzle ${p.id} has invalid FEN: ${p.fen}',
      );
      final pos = ChessPosition.fromFen(p.fen);
      expect(p.solutionUci.isNotEmpty, isTrue, reason: 'Puzzle ${p.id} empty solution');

      for (var i = 0; i < p.solutionUci.length; i++) {
        final uci = p.solutionUci[i];
        final mv = pos.parseUci(uci);
        expect(
          mv,
          isNotNull,
          reason: 'Puzzle ${p.id} move[$i]=$uci is illegal in ${pos.fen}',
        );
        pos.makeMove(mv!);
      }
    }
  });

  test('every Mate-labeled 1-move puzzle delivers real checkmate', () {
    const mateInOneIds = [
      'p01', 'p02', 'p03', 'p04', 'p05', 'p06', 'p07', 'p08',
      'p09', 'p10', 'p17', 'p19', 'p20', 'p21', 'p22', 'p24',
    ];
    for (final id in mateInOneIds) {
      final p = kPuzzlesCatalog.firstWhere((e) => e.id == id);
      final pos = ChessPosition.fromFen(p.fen);
      final mv = pos.parseUci(p.solutionUci.first)!;
      final played = pos.makeMove(mv);
      expect(
        played.isCheckmate,
        isTrue,
        reason: 'Puzzle $id (${p.themeEn}) expected checkmate after ${p.solutionUci.first}',
      );
    }
  });

  test('every Opening Explorer line is 100% legal SAN', () {
    for (final o in kOpeningsCatalog) {
      final pos = ChessPosition.initial();
      for (final san in o.movesSan) {
        final mv = pos.parseSan(san);
        expect(
          mv,
          isNotNull,
          reason: 'Opening ${o.eco} ${o.nameEn} has illegal SAN "$san" in ${pos.fen}',
        );
        pos.makeMove(mv!);
      }
    }
  });
}
