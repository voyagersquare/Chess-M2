import 'dart:math';
import 'chess_position.dart';
import 'chess_types.dart';

/// Pure-Dart fallback minimax engine (alpha-beta pruning + quiescence search
/// + piece-square tables + hanging piece awareness).
/// Used seamlessly ONLY if native Stockfish 19 ARM64 binary is unavailable
/// (e.g., on x86_64 emulators or desktop tests).
class LocalFallbackEngine {
  static const int _mateScore = 30000;

  // Classic simplified piece-square tables (from White's perspective, rank 0 = a1..h1)
  static const _pawnPst = [
     0,  0,  0,  0,  0,  0,  0,  0,
     5, 10, 10,-20,-20, 10, 10,  5,
     5, -5,-10,  0,  0,-10, -5,  5,
     0,  0,  0, 22, 22,  0,  0,  0,
     5,  5, 10, 25, 25, 10,  5,  5,
    10, 10, 20, 30, 30, 20, 10, 10,
    50, 50, 50, 50, 50, 50, 50, 50,
     0,  0,  0,  0,  0,  0,  0,  0,
  ];

  static const _knightPst = [
    -50,-40,-30,-30,-30,-30,-40,-50,
    -40,-20,  0,  5,  5,  0,-20,-40,
    -30,  5, 12, 16, 16, 12,  5,-30,
    -30,  0, 16, 22, 22, 16,  0,-30,
    -30,  5, 16, 22, 22, 16,  5,-30,
    -30,  0, 12, 16, 16, 12,  0,-30,
    -40,-20,  0,  0,  0,  0,-20,-40,
    -50,-40,-30,-30,-30,-30,-40,-50,
  ];

  static const _bishopPst = [
    -20,-10,-10,-10,-10,-10,-10,-20,
    -10,  5,  0,  0,  0,  0,  5,-10,
    -10, 10, 10, 10, 10, 10, 10,-10,
    -10,  0, 10, 10, 10, 10,  0,-10,
    -10,  5,  5, 10, 10,  5,  5,-10,
    -10,  0,  5, 10, 10,  5,  0,-10,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -20,-10,-10,-10,-10,-10,-10,-20,
  ];

  static int evaluateWhite(ChessPosition pos) {
    var score = 0;
    for (var sq = 0; sq < 64; sq++) {
      final p = pos.board[sq];
      if (p == null) continue;
      final pstSq = p.side == Side.white ? sq : squareOf(fileOf(sq), 7 - rankOf(sq));
      var val = p.type.centipawnValue;
      switch (p.type) {
        case PieceType.pawn:
          val += _pawnPst[pstSq];
        case PieceType.knight:
          val += _knightPst[pstSq];
        case PieceType.bishop:
          val += _bishopPst[pstSq];
        case PieceType.rook:
          val += (rankOf(pstSq) == 6 ? 18 : 0);
        case PieceType.queen:
          val += 0;
        case PieceType.king:
          final f = fileOf(pstSq);
          val += (rankOf(pstSq) == 0 && (f <= 2 || f >= 6)) ? 25 : 0;
      }
      score += p.side == Side.white ? val : -val;
    }
    return score;
  }

  static List<({ChessMove move, int scoreCp, List<String> pv})> analyzeTopMoves(
    ChessPosition root, {
    int depth = 3,
    int multiPv = 3,
  }) {
    final legal = root.generateLegalMoves();
    if (legal.isEmpty) return [];

    final scored = <({ChessMove move, int scoreCp, List<String> pv})>[];
    for (final m in legal) {
      final child = root.clone();
      final played = child.makeMove(m);
      final scoreFromChild = -_negamax(
        child,
        depth - 1,
        -_mateScore,
        _mateScore,
        root.turn.opposite,
        1,
      );
      // Normalize score to White's perspective
      final whiteScore =
          root.turn == Side.white ? scoreFromChild : -scoreFromChild;
      scored.add((move: m, scoreCp: whiteScore, pv: [played.uci]));
    }

    scored.sort((a, b) => root.turn == Side.white
        ? b.scoreCp.compareTo(a.scoreCp)
        : a.scoreCp.compareTo(b.scoreCp));
    return scored.take(min(multiPv, scored.length)).toList();
  }

  static int _negamax(
    ChessPosition pos,
    int depth,
    int alpha,
    int beta,
    Side side,
    int ply,
  ) {
    final legal = pos.generateLegalMoves();
    if (legal.isEmpty) {
      if (pos.isKingInCheck(side)) {
        return -_mateScore + ply;
      }
      return 0;
    }
    if (depth <= 0) {
      return _quiescence(pos, alpha, beta, side, 3);
    }

    // Simple MVV-LVA ordering
    legal.sort((a, b) {
      final ca = pos.board[a.to]?.type.centipawnValue ?? 0;
      final cb = pos.board[b.to]?.type.centipawnValue ?? 0;
      return cb.compareTo(ca);
    });

    var best = -_mateScore;
    for (final m in legal) {
      final child = pos.clone();
      child.makeMove(m);
      final score = -_negamax(child, depth - 1, -beta, -alpha, side.opposite, ply + 1);
      if (score > best) best = score;
      if (score > alpha) alpha = score;
      if (alpha >= beta) break;
    }
    return best;
  }

  static int _quiescence(
    ChessPosition pos,
    int alpha,
    int beta,
    Side side,
    int qDepth,
  ) {
    final raw = evaluateWhite(pos);
    final standPat = side == Side.white ? raw : -raw;
    if (standPat >= beta) return beta;
    if (standPat > alpha) alpha = standPat;
    if (qDepth <= 0) return alpha;

    final captures = pos
        .generateLegalMoves()
        .where((m) => pos.board[m.to] != null || m.promotion != null)
        .toList();
    captures.sort((a, b) {
      final va = (pos.board[a.to]?.type.centipawnValue ?? 0) -
          (pos.board[a.from]?.type.centipawnValue ?? 0) ~/ 10;
      final vb = (pos.board[b.to]?.type.centipawnValue ?? 0) -
          (pos.board[b.from]?.type.centipawnValue ?? 0) ~/ 10;
      return vb.compareTo(va);
    });

    for (final m in captures) {
      final child = pos.clone();
      child.makeMove(m);
      final score = -_quiescence(child, -beta, -alpha, side.opposite, qDepth - 1);
      if (score >= beta) return beta;
      if (score > alpha) alpha = score;
    }
    return alpha;
  }
}
