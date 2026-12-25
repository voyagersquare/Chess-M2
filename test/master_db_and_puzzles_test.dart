import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_m2/core/chess_position.dart';
import 'package:chess_m2/data/polyglot_book.dart';

void main() {
  test('Polyglot Zobrist hash matches official startpos and 1.e4 keys', () {
    final start = ChessPosition.initial();
    expect(PolyglotBook.hashPosition(start), 0x463b96181691fc9c);

    start.makeMove(start.parseSan('e4')!);
    // Signed 64-bit representation of 0x823c9b50fd114196
    expect(PolyglotBook.hashPosition(start), 0x823c9b50fd114196.toSigned(64));
  });

  test('all 1,000 real Lichess CC0 puzzles have legal FEN and solution moves', () {
    final raw = File('assets/puzzles/lichess_puzzles.json').readAsStringSync();
    final list = jsonDecode(raw) as List<dynamic>;
    expect(list.length, 1000);

    for (final item in list) {
      final map = item as Map<String, dynamic>;
      final id = map['id'] as String;
      final fen = map['fen'] as String;
      final moves = (map['m'] as List<dynamic>).map((e) => e.toString()).toList();
      expect(ChessPosition.validateFen(fen), isNull, reason: 'Bad FEN in $id: $fen');
      final pos = ChessPosition.fromFen(fen);
      for (var i = 0; i < moves.length; i++) {
        final mv = pos.parseUci(moves[i]);
        expect(mv, isNotNull, reason: 'Illegal move ${moves[i]} at [$i] in $id');
        pos.makeMove(mv!);
      }
    }
  });

  test('ECO database asset contains 3,800+ openings', () {
    final lines = File('assets/openings/eco_openings.tsv').readAsLinesSync();
    expect(lines.length, greaterThan(3800));
  });
}
