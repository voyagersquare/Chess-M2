import 'package:flutter_test/flutter_test.dart';
import 'package:chess_m2/core/chess960.dart';
import 'package:chess_m2/core/chess_position.dart';
import 'package:chess_m2/core/chess_types.dart';
import 'package:chess_m2/core/pgn_codec.dart';

int _perft(ChessPosition pos, int depth) {
  if (depth == 0) return 1;
  final moves = pos.generateLegalMoves();
  if (depth == 1) return moves.length;
  var nodes = 0;
  for (final m in moves) {
    final next = pos.clone();
    next.makeMove(m);
    nodes += _perft(next, depth - 1);
  }
  return nodes;
}

void main() {
  group('ChessPosition Perft & Core Rules', () {
    test('startpos perft depth 1, 2, 3', () {
      final pos = ChessPosition.initial();
      expect(_perft(pos, 1), 20);
      expect(_perft(pos, 2), 400);
      expect(_perft(pos, 3), 8902);
    });

    test('kiwipete perft depth 1 & 2', () {
      final pos = ChessPosition.fromFen(
          'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1');
      expect(_perft(pos, 1), 48);
      expect(_perft(pos, 2), 2039);
    });

    test('en passant capture works legally', () {
      final pos = ChessPosition.fromFen(
          'rnbqkbnr/ppp1pppp/8/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 2');
      final ep = pos.parseSan('exd6');
      expect(ep, isNotNull);
      expect(ep!.isEnPassant, isTrue);
      final played = pos.makeMove(ep);
      expect(played.captured?.type, PieceType.pawn);
      expect(pos.at(parseSquareName('d5')), isNull);
    });

    test('strict FEN validation rejects illegal opponent-in-check position', () {
      expect(
        ChessPosition.validateFen('4k3/4R3/8/8/8/8/8/4K3 w - - 0 1'),
        isNotNull,
      );
      expect(
        ChessPosition.validateFen(ChessPosition.startFen),
        isNull,
      );
    });

    test('checkmate and stalemate detection', () {
      final matePos = ChessPosition.fromFen(
          'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3');
      final mateOut = matePos.evaluateOutcome();
      expect(mateOut.termination, GameTermination.checkmate);
      expect(mateOut.winner, Side.black);

      final stalePos = ChessPosition.fromFen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');
      expect(stalePos.evaluateOutcome().termination, GameTermination.stalemate);
    });
  });

  group('Chess960', () {
    test('SP #518 matches standard back rank', () {
      final p = Chess960.fromId(518);
      expect(p.backRank, 'RNBQKBNR');
    });

    test('all 960 generated positions obey Fischer Random constraints', () {
      for (var id = 0; id < 960; id++) {
        final p = Chess960.fromId(id);
        final r = p.backRank;
        final b1 = r.indexOf('B');
        final b2 = r.lastIndexOf('B');
        expect((b1 % 2) != (b2 % 2), isTrue, reason: 'ID $id bishops same color');
        final r1 = r.indexOf('R');
        final k = r.indexOf('K');
        final r2 = r.lastIndexOf('R');
        expect(r1 < k && k < r2, isTrue, reason: 'ID $id king not between rooks');
        expect(ChessPosition.validateFen(p.fen, chess960: true), isNull);
      }
    });
  });

  group('PGN Codec', () {
    test('round-trips Scholar Mate PGN cleanly', () {
      const pgn = '''
[Event "Test"]
[White "Ana"]
[Black "Ivan"]
[Result "1-0"]

1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 {blunder} 4. Qxf7# 1-0
''';
      final parsed = PgnCodec.parse(pgn);
      expect(parsed.moves.length, 7);
      expect(parsed.moves.last.san, 'Qxf7#');
      expect(parsed.result, '1-0');

      final exported = PgnCodec.export(
        whiteName: 'Ana',
        blackName: 'Ivan',
        moves: parsed.moves,
        result: parsed.result,
      );
      expect(exported.contains('4. Qxf7#'), isTrue);
    });
  });
}
