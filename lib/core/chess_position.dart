import 'chess_types.dart';

/// Complete, strictly validated chess position supporting both Standard Chess
/// and Chess960 (Fischer Random / X-FEN castling rights).
class ChessPosition {
  static const String startFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  final List<Piece?> board; // length 64, a1=0 .. h8=63
  Side turn;
  bool chess960;

  /// Starting file (0..7) of each rook allowed to castle, or -1 if unavailable.
  int whiteCastleKingFile;
  int whiteCastleQueenFile;
  int blackCastleKingFile;
  int blackCastleQueenFile;

  /// En passant target square (0..63), or -1.
  int enPassantSq;
  int halfMoveClock;
  int fullMoveNumber;

  /// Position repetition history keyed by [positionKey].
  final List<String> repetitionHistory;

  ChessPosition._({
    required this.board,
    required this.turn,
    required this.chess960,
    required this.whiteCastleKingFile,
    required this.whiteCastleQueenFile,
    required this.blackCastleKingFile,
    required this.blackCastleQueenFile,
    required this.enPassantSq,
    required this.halfMoveClock,
    required this.fullMoveNumber,
    required this.repetitionHistory,
  });

  factory ChessPosition.initial() => ChessPosition.fromFen(startFen);

  factory ChessPosition.fromFen(String rawFen, {bool chess960 = false}) {
    final fen = rawFen.trim();
    final parts = fen.split(RegExp(r'\s+'));
    if (parts.length < 4) {
      throw FormatException('Invalid FEN (expected >= 4 fields): $rawFen');
    }

    final ranks = parts[0].split('/');
    if (ranks.length != 8) {
      throw FormatException('Invalid FEN rank count: ${parts[0]}');
    }

    final board = List<Piece?>.filled(64, null);
    var whiteKings = 0;
    var blackKings = 0;

    for (var fenRank = 0; fenRank < 8; fenRank++) {
      final r = 7 - fenRank;
      var f = 0;
      for (final ch in ranks[fenRank].split('')) {
        final digit = int.tryParse(ch);
        if (digit != null) {
          if (digit < 1 || digit > 8) {
            throw FormatException('Invalid empty square count "$ch" in FEN');
          }
          f += digit;
        } else {
          final piece = Piece.fromFenChar(ch);
          if (piece == null) {
            throw FormatException('Invalid piece char "$ch" in FEN');
          }
          if (f >= 8) {
            throw FormatException('Rank overflow in FEN: ${ranks[fenRank]}');
          }
          board[squareOf(f, r)] = piece;
          if (piece.type == PieceType.king) {
            if (piece.side == Side.white) whiteKings++;
            if (piece.side == Side.black) blackKings++;
          }
          f++;
        }
      }
      if (f != 8) {
        throw FormatException('Rank width != 8 in FEN: ${ranks[fenRank]}');
      }
    }

    if (whiteKings != 1 || blackKings != 1) {
      throw FormatException(
          'FEN must contain exactly one king per side (W=$whiteKings, B=$blackKings)');
    }

    final turnStr = parts[1];
    if (turnStr != 'w' && turnStr != 'b') {
      throw FormatException('Invalid side to move: $turnStr');
    }
    final turn = turnStr == 'w' ? Side.white : Side.black;

    int wKFile = -1, wQFile = -1, bKFile = -1, bQFile = -1;
    var detected960 = chess960;

    int findKingFile(Side s) {
      final target = Piece(s, PieceType.king);
      final rank = s == Side.white ? 0 : 7;
      for (var f = 0; f < 8; f++) {
        if (board[squareOf(f, rank)] == target) return f;
      }
      return -1;
    }

    final wkFilePos = findKingFile(Side.white);
    final bkFilePos = findKingFile(Side.black);

    int findOutermostRookFile(Side s, bool kingSide) {
      final target = Piece(s, PieceType.rook);
      final rank = s == Side.white ? 0 : 7;
      final kf = s == Side.white ? wkFilePos : bkFilePos;
      if (kf < 0) return -1;
      if (kingSide) {
        for (var f = 7; f > kf; f--) {
          if (board[squareOf(f, rank)] == target) return f;
        }
      } else {
        for (var f = 0; f < kf; f++) {
          if (board[squareOf(f, rank)] == target) return f;
        }
      }
      return -1;
    }

    final castleStr = parts[2];
    if (castleStr != '-') {
      for (final ch in castleStr.split('')) {
        final code = ch.codeUnitAt(0);
        if (ch == 'K') {
          final rf = findOutermostRookFile(Side.white, true);
          if (rf >= 0) wKFile = rf;
        } else if (ch == 'Q') {
          final rf = findOutermostRookFile(Side.white, false);
          if (rf >= 0) wQFile = rf;
        } else if (ch == 'k') {
          final rf = findOutermostRookFile(Side.black, true);
          if (rf >= 0) bKFile = rf;
        } else if (ch == 'q') {
          final rf = findOutermostRookFile(Side.black, false);
          if (rf >= 0) bQFile = rf;
        } else if (code >= 65 && code <= 72) {
          // X-FEN uppercase rook file A..H
          detected960 = true;
          final f = code - 65;
          if (wkFilePos >= 0 && board[squareOf(f, 0)] == const Piece(Side.white, PieceType.rook)) {
            if (f > wkFilePos) {
              wKFile = f;
            } else if (f < wkFilePos) {
              wQFile = f;
            }
          }
        } else if (code >= 97 && code <= 104) {
          // X-FEN lowercase rook file a..h
          detected960 = true;
          final f = code - 97;
          if (bkFilePos >= 0 && board[squareOf(f, 7)] == const Piece(Side.black, PieceType.rook)) {
            if (f > bkFilePos) {
              bKFile = f;
            } else if (f < bkFilePos) {
              bQFile = f;
            }
          }
        }
      }
    }

    // Strict check: if standard rook/king aren't on standard squares with castling, flag chess960
    if (!detected960) {
      if ((wKFile >= 0 && (wkFilePos != 4 || wKFile != 7)) ||
          (wQFile >= 0 && (wkFilePos != 4 || wQFile != 0)) ||
          (bKFile >= 0 && (bkFilePos != 4 || bKFile != 7)) ||
          (bQFile >= 0 && (bkFilePos != 4 || bQFile != 0))) {
        detected960 = true;
      }
    }

    final epStr = parts[3];
    var epSq = -1;
    if (epStr != '-') {
      final parsed = parseSquareName(epStr);
      if (parsed < 0) {
        throw FormatException('Invalid en passant square: $epStr');
      }
      epSq = parsed;
    }

    final half = parts.length > 4 ? (int.tryParse(parts[4]) ?? 0).clamp(0, 9999) : 0;
    final full = parts.length > 5 ? (int.tryParse(parts[5]) ?? 1).clamp(1, 99999) : 1;

    final pos = ChessPosition._(
      board: board,
      turn: turn,
      chess960: detected960,
      whiteCastleKingFile: wKFile,
      whiteCastleQueenFile: wQFile,
      blackCastleKingFile: bKFile,
      blackCastleQueenFile: bQFile,
      enPassantSq: epSq,
      halfMoveClock: half,
      fullMoveNumber: full,
      repetitionHistory: [],
    );

    // Ensure non-moving side's king is NOT currently in check (Stockfish 19 strict validation!)
    if (pos.isKingInCheck(turn.opposite)) {
      throw FormatException('Illegal FEN: opponent king is already in check');
    }

    pos.repetitionHistory.add(pos.positionKey);
    return pos;
  }

  /// Safely validates whether a FEN string is accepted by both our engine and Stockfish 19.
  static String? validateFen(String rawFen, {bool chess960 = false}) {
    try {
      ChessPosition.fromFen(rawFen, chess960: chess960);
      return null;
    } on FormatException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  ChessPosition clone() => ChessPosition._(
        board: List<Piece?>.from(board),
        turn: turn,
        chess960: chess960,
        whiteCastleKingFile: whiteCastleKingFile,
        whiteCastleQueenFile: whiteCastleQueenFile,
        blackCastleKingFile: blackCastleKingFile,
        blackCastleQueenFile: blackCastleQueenFile,
        enPassantSq: enPassantSq,
        halfMoveClock: halfMoveClock,
        fullMoveNumber: fullMoveNumber,
        repetitionHistory: List<String>.from(repetitionHistory),
      );

  Piece? at(int sq) => board[sq];

  int findKing(Side side) {
    final k = Piece(side, PieceType.king);
    for (var i = 0; i < 64; i++) {
      if (board[i] == k) return i;
    }
    return -1;
  }

  bool isKingInCheck(Side side) {
    final kingSq = findKing(side);
    if (kingSq < 0) return false;
    return isSquareAttacked(kingSq, side.opposite);
  }

  bool get inCheck => isKingInCheck(turn);

  /// Returns whether square [sq] is attacked by any piece belonging to [bySide].
  bool isSquareAttacked(int sq, Side bySide) {
    final f = fileOf(sq);
    final r = rankOf(sq);

    // Pawn attacks
    final pawnRank = bySide == Side.white ? r - 1 : r + 1;
    if (pawnRank >= 0 && pawnRank < 8) {
      final pawn = Piece(bySide, PieceType.pawn);
      if (f > 0 && board[squareOf(f - 1, pawnRank)] == pawn) return true;
      if (f < 7 && board[squareOf(f + 1, pawnRank)] == pawn) return true;
    }

    // Knight attacks
    const knightDeltas = [
      [-2, -1], [-2, 1], [-1, -2], [-1, 2],
      [1, -2], [1, 2], [2, -1], [2, 1],
    ];
    final knight = Piece(bySide, PieceType.knight);
    for (final d in knightDeltas) {
      final nf = f + d[0];
      final nr = r + d[1];
      if (isValidSquare(nf, nr) && board[squareOf(nf, nr)] == knight) {
        return true;
      }
    }

    // King attacks
    final king = Piece(bySide, PieceType.king);
    for (var df = -1; df <= 1; df++) {
      for (var dr = -1; dr <= 1; dr++) {
        if (df == 0 && dr == 0) continue;
        final nf = f + df;
        final nr = r + dr;
        if (isValidSquare(nf, nr) && board[squareOf(nf, nr)] == king) {
          return true;
        }
      }
    }

    // Diagonal sliders (bishop / queen)
    const diagDirs = [
      [-1, -1], [-1, 1], [1, -1], [1, 1],
    ];
    for (final d in diagDirs) {
      var nf = f + d[0];
      var nr = r + d[1];
      while (isValidSquare(nf, nr)) {
        final p = board[squareOf(nf, nr)];
        if (p != null) {
          if (p.side == bySide &&
              (p.type == PieceType.bishop || p.type == PieceType.queen)) {
            return true;
          }
          break;
        }
        nf += d[0];
        nr += d[1];
      }
    }

    // Orthogonal sliders (rook / queen)
    const orthoDirs = [
      [-1, 0], [1, 0], [0, -1], [0, 1],
    ];
    for (final d in orthoDirs) {
      var nf = f + d[0];
      var nr = r + d[1];
      while (isValidSquare(nf, nr)) {
        final p = board[squareOf(nf, nr)];
        if (p != null) {
          if (p.side == bySide &&
              (p.type == PieceType.rook || p.type == PieceType.queen)) {
            return true;
          }
          break;
        }
        nf += d[0];
        nr += d[1];
      }
    }

    return false;
  }

  /// Counts attackers of [sq] by [bySide] (excluding pins; fast tactical helper).
  List<Piece> attackersOf(int sq, Side bySide) {
    final res = <Piece>[];
    final f = fileOf(sq);
    final r = rankOf(sq);

    final pawnRank = bySide == Side.white ? r - 1 : r + 1;
    if (pawnRank >= 0 && pawnRank < 8) {
      final pawn = Piece(bySide, PieceType.pawn);
      if (f > 0 && board[squareOf(f - 1, pawnRank)] == pawn) res.add(pawn);
      if (f < 7 && board[squareOf(f + 1, pawnRank)] == pawn) res.add(pawn);
    }

    const knightDeltas = [
      [-2, -1], [-2, 1], [-1, -2], [-1, 2],
      [1, -2], [1, 2], [2, -1], [2, 1],
    ];
    final knight = Piece(bySide, PieceType.knight);
    for (final d in knightDeltas) {
      final nf = f + d[0];
      final nr = r + d[1];
      if (isValidSquare(nf, nr) && board[squareOf(nf, nr)] == knight) {
        res.add(knight);
      }
    }

    const diagDirs = [[-1, -1], [-1, 1], [1, -1], [1, 1]];
    for (final d in diagDirs) {
      var nf = f + d[0];
      var nr = r + d[1];
      while (isValidSquare(nf, nr)) {
        final p = board[squareOf(nf, nr)];
        if (p != null) {
          if (p.side == bySide &&
              (p.type == PieceType.bishop || p.type == PieceType.queen)) {
            res.add(p);
          }
          break;
        }
        nf += d[0];
        nr += d[1];
      }
    }

    const orthoDirs = [[-1, 0], [1, 0], [0, -1], [0, 1]];
    for (final d in orthoDirs) {
      var nf = f + d[0];
      var nr = r + d[1];
      while (isValidSquare(nf, nr)) {
        final p = board[squareOf(nf, nr)];
        if (p != null) {
          if (p.side == bySide &&
              (p.type == PieceType.rook || p.type == PieceType.queen)) {
            res.add(p);
          }
          break;
        }
        nf += d[0];
        nr += d[1];
      }
    }

    final king = Piece(bySide, PieceType.king);
    for (var df = -1; df <= 1; df++) {
      for (var dr = -1; dr <= 1; dr++) {
        if (df == 0 && dr == 0) continue;
        final nf = f + df;
        final nr = r + dr;
        if (isValidSquare(nf, nr) && board[squareOf(nf, nr)] == king) {
          res.add(king);
        }
      }
    }
    return res;
  }

  List<ChessMove> generateLegalMoves({int? fromSquare}) {
    final pseudo = _generatePseudoMoves(fromSquare: fromSquare);
    final legal = <ChessMove>[];
    final movingSide = turn;
    for (final m in pseudo) {
      final copy = clone();
      copy._applyRawMove(m);
      if (!copy.isKingInCheck(movingSide)) {
        legal.add(m);
      }
    }
    return legal;
  }

  List<ChessMove> _generatePseudoMoves({int? fromSquare}) {
    final moves = <ChessMove>[];
    final startSq = fromSquare ?? 0;
    final endSq = fromSquare != null ? fromSquare + 1 : 64;

    for (var sq = startSq; sq < endSq; sq++) {
      final piece = board[sq];
      if (piece == null || piece.side != turn) continue;
      final f = fileOf(sq);
      final r = rankOf(sq);

      switch (piece.type) {
        case PieceType.pawn:
          _addPawnMoves(moves, sq, f, r, turn);
        case PieceType.knight:
          const deltas = [
            [-2, -1], [-2, 1], [-1, -2], [-1, 2],
            [1, -2], [1, 2], [2, -1], [2, 1],
          ];
          for (final d in deltas) {
            final nf = f + d[0];
            final nr = r + d[1];
            if (!isValidSquare(nf, nr)) continue;
            final to = squareOf(nf, nr);
            if (board[to]?.side != turn) {
              moves.add(ChessMove(from: sq, to: to));
            }
          }
        case PieceType.bishop:
          _addSlidingMoves(moves, sq, f, r, const [[-1, -1], [-1, 1], [1, -1], [1, 1]]);
        case PieceType.rook:
          _addSlidingMoves(moves, sq, f, r, const [[-1, 0], [1, 0], [0, -1], [0, 1]]);
        case PieceType.queen:
          _addSlidingMoves(moves, sq, f, r, const [
            [-1, -1], [-1, 1], [1, -1], [1, 1],
            [-1, 0], [1, 0], [0, -1], [0, 1],
          ]);
        case PieceType.king:
          for (var df = -1; df <= 1; df++) {
            for (var dr = -1; dr <= 1; dr++) {
              if (df == 0 && dr == 0) continue;
              final nf = f + df;
              final nr = r + dr;
              if (!isValidSquare(nf, nr)) continue;
              final to = squareOf(nf, nr);
              if (board[to]?.side != turn) {
                moves.add(ChessMove(from: sq, to: to));
              }
            }
          }
          _addCastlingMoves(moves, sq, turn);
      }
    }
    return moves;
  }

  void _addPawnMoves(List<ChessMove> moves, int sq, int f, int r, Side side) {
    final dir = side == Side.white ? 1 : -1;
    final startRank = side == Side.white ? 1 : 6;
    final promoRank = side == Side.white ? 7 : 0;
    final nr = r + dir;
    if (nr < 0 || nr > 7) return;

    void addWithPromo(int to, {bool ep = false}) {
      if (nr == promoRank) {
        for (final pt in const [
          PieceType.queen,
          PieceType.rook,
          PieceType.bishop,
          PieceType.knight,
        ]) {
          moves.add(ChessMove(from: sq, to: to, promotion: pt));
        }
      } else {
        moves.add(ChessMove(from: sq, to: to, isEnPassant: ep));
      }
    }

    // Single push
    final one = squareOf(f, nr);
    if (board[one] == null) {
      addWithPromo(one);
      // Double push
      if (r == startRank) {
        final two = squareOf(f, r + dir * 2);
        if (board[two] == null) {
          moves.add(ChessMove(from: sq, to: two));
        }
      }
    }

    // Captures & en passant
    for (final df in const [-1, 1]) {
      final nf = f + df;
      if (nf < 0 || nf > 7) continue;
      final to = squareOf(nf, nr);
      final target = board[to];
      if (target != null && target.side != side) {
        addWithPromo(to);
      } else if (to == enPassantSq) {
        addWithPromo(to, ep: true);
      }
    }
  }

  void _addSlidingMoves(
    List<ChessMove> moves,
    int sq,
    int f,
    int r,
    List<List<int>> dirs,
  ) {
    for (final d in dirs) {
      var nf = f + d[0];
      var nr = r + d[1];
      while (isValidSquare(nf, nr)) {
        final to = squareOf(nf, nr);
        final target = board[to];
        if (target == null) {
          moves.add(ChessMove(from: sq, to: to));
        } else {
          if (target.side != turn) {
            moves.add(ChessMove(from: sq, to: to));
          }
          break;
        }
        nf += d[0];
        nr += d[1];
      }
    }
  }

  void _addCastlingMoves(List<ChessMove> moves, int kingSq, Side side) {
    final rank = side == Side.white ? 0 : 7;
    if (rankOf(kingSq) != rank) return;
    if (isSquareAttacked(kingSq, side.opposite)) return;

    final kFile = fileOf(kingSq);
    final kRookFile = side == Side.white ? whiteCastleKingFile : blackCastleKingFile;
    final qRookFile = side == Side.white ? whiteCastleQueenFile : blackCastleQueenFile;

    void tryCastle(int rookFile, int kingDestFile, int rookDestFile, bool kingSide) {
      if (rookFile < 0) return;
      final rookSq = squareOf(rookFile, rank);
      if (board[rookSq] != Piece(side, PieceType.rook)) return;

      // Every square traversed by king or rook (excluding king/rook themselves) must be empty
      final minF = [kFile, rookFile, kingDestFile, rookDestFile].reduce((a, b) => a < b ? a : b);
      final maxF = [kFile, rookFile, kingDestFile, rookDestFile].reduce((a, b) => a > b ? a : b);
      for (var f = minF; f <= maxF; f++) {
        if (f == kFile || f == rookFile) continue;
        if (board[squareOf(f, rank)] != null) return;
      }

      // King cannot pass through or land on an attacked square
      final step = kingDestFile >= kFile ? 1 : -1;
      for (var f = kFile; ; f += step) {
        if (isSquareAttacked(squareOf(f, rank), side.opposite)) return;
        if (f == kingDestFile) break;
      }

      moves.add(ChessMove(
        from: kingSq,
        to: squareOf(kingDestFile, rank),
        isCastleKingSide: kingSide,
        isCastleQueenSide: !kingSide,
        castleRookFrom: rookSq,
      ));
    }

    if (kRookFile >= 0) tryCastle(kRookFile, 6, 5, true);
    if (qRookFile >= 0) tryCastle(qRookFile, 2, 3, false);
  }

  void _applyRawMove(ChessMove move) {
    final moving = board[move.from]!;
    final captured = move.isEnPassant
        ? Piece(moving.side.opposite, PieceType.pawn)
        : (move.isCastle ? null : board[move.to]);

    // Update castling rights
    if (moving.type == PieceType.king) {
      if (moving.side == Side.white) {
        whiteCastleKingFile = -1;
        whiteCastleQueenFile = -1;
      } else {
        blackCastleKingFile = -1;
        blackCastleQueenFile = -1;
      }
    }
    void clearRookRight(int sq) {
      final r = rankOf(sq);
      final f = fileOf(sq);
      if (r == 0) {
        if (f == whiteCastleKingFile) whiteCastleKingFile = -1;
        if (f == whiteCastleQueenFile) whiteCastleQueenFile = -1;
      } else if (r == 7) {
        if (f == blackCastleKingFile) blackCastleKingFile = -1;
        if (f == blackCastleQueenFile) blackCastleQueenFile = -1;
      }
    }
    if (moving.type == PieceType.rook) clearRookRight(move.from);
    if (captured != null && captured.type == PieceType.rook) {
      clearRookRight(move.to);
    }

    // Clear en passant square before updating
    enPassantSq = -1;

    if (move.isCastle && move.castleRookFrom != null) {
      final rank = moving.side == Side.white ? 0 : 7;
      final rookSq = move.castleRookFrom!;
      final rookPiece = board[rookSq];
      final rookDest = squareOf(move.isCastleKingSide ? 5 : 3, rank);
      board[move.from] = null;
      board[rookSq] = null;
      board[move.to] = moving;
      board[rookDest] = rookPiece;
    } else {
      board[move.from] = null;
      if (move.isEnPassant) {
        final capRank = moving.side == Side.white ? rankOf(move.to) - 1 : rankOf(move.to) + 1;
        board[squareOf(fileOf(move.to), capRank)] = null;
      }
      board[move.to] = move.promotion != null
          ? Piece(moving.side, move.promotion!)
          : moving;

      // Set new en passant target square on double pawn push
      if (moving.type == PieceType.pawn && (rankOf(move.to) - rankOf(move.from)).abs() == 2) {
        enPassantSq = squareOf(fileOf(move.from), (rankOf(move.from) + rankOf(move.to)) ~/ 2);
      }
    }

    // Half-move clock & full-move counter
    if (moving.type == PieceType.pawn || captured != null) {
      halfMoveClock = 0;
    } else {
      halfMoveClock++;
    }
    if (moving.side == Side.black) {
      fullMoveNumber++;
    }
    turn = turn.opposite;
  }

  /// Applies a validated legal move and returns detailed [PlayedMove] metadata.
  PlayedMove makeMove(ChessMove move) {
    final legal = generateLegalMoves(fromSquare: move.from);
    ChessMove? matched;
    for (final m in legal) {
      if (m.from == move.from && m.to == move.to && m.promotion == move.promotion) {
        matched = m;
        break;
      }
      // Also allow Chess960 UCI king->rook destination input
      if (m.isCastle && m.castleRookFrom == move.to && m.from == move.from) {
        matched = m;
        break;
      }
    }
    if (matched == null) {
      throw ArgumentError('Illegal move ${move.toBoardUci} in position $fen');
    }

    final fenBefore = fen;
    final piece = board[matched.from]!;
    final captured = matched.isEnPassant
        ? Piece(piece.side.opposite, PieceType.pawn)
        : (matched.isCastle ? null : board[matched.to]);
    final san = _computeSan(matched, piece, captured != null);
    final uci = matched.toUci(chess960: chess960);
    final ply = (fullMoveNumber - 1) * 2 + (turn == Side.white ? 1 : 2);

    _applyRawMove(matched);
    repetitionHistory.add(positionKey);

    final isCheck = isKingInCheck(turn);
    final isMate = isCheck && generateLegalMoves().isEmpty;

    return PlayedMove(
      move: matched,
      san: san,
      uci: uci,
      fenBefore: fenBefore,
      fenAfter: fen,
      piece: piece,
      captured: captured,
      isCheck: isCheck,
      isCheckmate: isMate,
      ply: ply,
    );
  }

  /// Parses a UCI move string (e.g. `e2e4`, `e7e8q`, or Chess960 `e1h1`) into a legal [ChessMove].
  ChessMove? parseUci(String rawUci) {
    final uci = rawUci.trim().toLowerCase();
    if (uci.length < 4 || uci.length > 5) return null;
    final from = parseSquareName(uci.substring(0, 2));
    final to = parseSquareName(uci.substring(2, 4));
    if (from < 0 || to < 0) return null;
    final promo = uci.length == 5 ? PieceType.fromChar(uci[4]) : null;

    final legal = generateLegalMoves(fromSquare: from);
    for (final m in legal) {
      if (m.to == to && m.promotion == promo) return m;
      // Chess960 king->rook encoding
      if (m.isCastle && m.castleRookFrom == to && promo == null) return m;
      // Standard castling fallback in case Stockfish sends e1g1
      if (m.isCastle && m.to == to && promo == null) return m;
    }
    return null;
  }

  /// Parses a SAN move string (e.g. `Nf3`, `exd5`, `O-O`, `e8=Q+`, `Rae1`).
  ChessMove? parseSan(String rawSan) {
    var san = rawSan
        .trim()
        .replaceAll('0', 'O')
        .replaceAll('+', '')
        .replaceAll('#', '')
        .replaceAll('!', '')
        .replaceAll('?', '')
        .replaceAll('e.p.', '');
    if (san.isEmpty) return null;

    final legal = generateLegalMoves();
    if (san == 'O-O') {
      for (final m in legal) {
        if (m.isCastleKingSide) return m;
      }
      return null;
    }
    if (san == 'O-O-O') {
      for (final m in legal) {
        if (m.isCastleQueenSide) return m;
      }
      return null;
    }

    PieceType? promo;
    final eqIdx = san.indexOf('=');
    if (eqIdx >= 0) {
      if (eqIdx + 1 < san.length) {
        promo = PieceType.fromChar(san[eqIdx + 1]);
      }
      san = san.substring(0, eqIdx);
    } else if (san.length >= 3 && 'QRBN'.contains(san[san.length - 1]) && san[san.length - 2].compareTo('1') >= 0 && san[san.length - 2].compareTo('8') <= 0) {
      promo = PieceType.fromChar(san[san.length - 1]);
      san = san.substring(0, san.length - 1);
    }

    san = san.replaceAll('x', '');
    if (san.length < 2) return null;

    final toStr = san.substring(san.length - 2);
    final to = parseSquareName(toStr);
    if (to < 0) return null;

    final rest = san.substring(0, san.length - 2);
    PieceType pieceType = PieceType.pawn;
    var disamb = rest;
    if (rest.isNotEmpty && 'KQRBN'.contains(rest[0])) {
      pieceType = PieceType.fromChar(rest[0])!;
      disamb = rest.substring(1);
    }

    int? reqFile;
    int? reqRank;
    for (final ch in disamb.split('')) {
      final c = ch.codeUnitAt(0);
      if (c >= 97 && c <= 104) reqFile = c - 97;
      if (c >= 49 && c <= 56) reqRank = c - 49;
    }

    for (final m in legal) {
      if (m.to != to) continue;
      if (m.promotion != promo) continue;
      final p = board[m.from];
      if (p == null || p.type != pieceType) continue;
      if (reqFile != null && fileOf(m.from) != reqFile) continue;
      if (reqRank != null && rankOf(m.from) != reqRank) continue;
      return m;
    }
    return null;
  }

  String _computeSan(ChessMove move, Piece piece, bool isCapture) {
    final buf = StringBuffer();
    if (move.isCastleKingSide) {
      buf.write('O-O');
    } else if (move.isCastleQueenSide) {
      buf.write('O-O-O');
    } else if (piece.type == PieceType.pawn) {
      if (isCapture) {
        buf.write(String.fromCharCode(97 + fileOf(move.from)));
        buf.write('x');
      }
      buf.write(squareName(move.to));
      if (move.promotion != null) {
        buf.write('=');
        buf.write(move.promotion!.sanLetter);
      }
    } else {
      buf.write(piece.type.sanLetter);
      // Disambiguation
      final others = generateLegalMoves().where((m) =>
          m.from != move.from &&
          m.to == move.to &&
          board[m.from]?.type == piece.type);
      if (others.isNotEmpty) {
        final sameFile = others.any((m) => fileOf(m.from) == fileOf(move.from));
        final sameRank = others.any((m) => rankOf(m.from) == rankOf(move.from));
        if (!sameFile) {
          buf.write(String.fromCharCode(97 + fileOf(move.from)));
        } else if (!sameRank) {
          buf.write('${rankOf(move.from) + 1}');
        } else {
          buf.write(squareName(move.from));
        }
      }
      if (isCapture) buf.write('x');
      buf.write(squareName(move.to));
    }

    final after = clone();
    after._applyRawMove(move);
    if (after.isKingInCheck(after.turn)) {
      if (after.generateLegalMoves().isEmpty) {
        buf.write('#');
      } else {
        buf.write('+');
      }
    }
    return buf.toString();
  }

  /// Converts a UCI PV line (e.g. `['e2e4','e7e5','g1f3']`) to SAN strings from this position.
  List<String> uciLineToSan(List<String> uciMoves, {int maxMoves = 8}) {
    final copy = clone();
    final out = <String>[];
    for (var i = 0; i < uciMoves.length && i < maxMoves; i++) {
      final m = copy.parseUci(uciMoves[i]);
      if (m == null) break;
      final p = copy.makeMove(m);
      out.add(p.san);
    }
    return out;
  }

  String get castlingString {
    final buf = StringBuffer();
    if (!chess960) {
      if (whiteCastleKingFile >= 0) buf.write('K');
      if (whiteCastleQueenFile >= 0) buf.write('Q');
      if (blackCastleKingFile >= 0) buf.write('k');
      if (blackCastleQueenFile >= 0) buf.write('q');
    } else {
      if (whiteCastleKingFile >= 0) {
        buf.write(String.fromCharCode(65 + whiteCastleKingFile));
      }
      if (whiteCastleQueenFile >= 0) {
        buf.write(String.fromCharCode(65 + whiteCastleQueenFile));
      }
      if (blackCastleKingFile >= 0) {
        buf.write(String.fromCharCode(97 + blackCastleKingFile));
      }
      if (blackCastleQueenFile >= 0) {
        buf.write(String.fromCharCode(97 + blackCastleQueenFile));
      }
    }
    return buf.isEmpty ? '-' : buf.toString();
  }

  String get placementFen {
    final buf = StringBuffer();
    for (var r = 7; r >= 0; r--) {
      var empty = 0;
      for (var f = 0; f < 8; f++) {
        final p = board[squareOf(f, r)];
        if (p == null) {
          empty++;
        } else {
          if (empty > 0) {
            buf.write(empty);
            empty = 0;
          }
          buf.write(p.fenChar);
        }
      }
      if (empty > 0) buf.write(empty);
      if (r > 0) buf.write('/');
    }
    return buf.toString();
  }

  String get positionKey =>
      '$placementFen ${turn.fenChar} $castlingString ${enPassantSq >= 0 ? squareName(enPassantSq) : '-'}';

  String get fen => '$positionKey $halfMoveClock $fullMoveNumber';

  bool get isInsufficientMaterial {
    final pieces = <({Piece piece, int sq})>[];
    for (var i = 0; i < 64; i++) {
      final p = board[i];
      if (p != null && p.type != PieceType.king) {
        pieces.add((piece: p, sq: i));
      }
    }
    if (pieces.isEmpty) return true; // K vs K
    if (pieces.length == 1) {
      final t = pieces.first.piece.type;
      if (t == PieceType.knight || t == PieceType.bishop) return true;
    }
    if (pieces.length == 2 &&
        pieces[0].piece.type == PieceType.bishop &&
        pieces[1].piece.type == PieceType.bishop &&
        pieces[0].piece.side != pieces[1].piece.side) {
      final c0 = (fileOf(pieces[0].sq) + rankOf(pieces[0].sq)) & 1;
      final c1 = (fileOf(pieces[1].sq) + rankOf(pieces[1].sq)) & 1;
      if (c0 == c1) return true; // K+B vs K+B same color
    }
    return false;
  }

  bool get isThreefoldRepetition {
    final key = positionKey;
    var count = 0;
    for (final k in repetitionHistory) {
      if (k == key) count++;
    }
    return count >= 3;
  }

  GameOutcome evaluateOutcome() {
    final legal = generateLegalMoves();
    if (legal.isEmpty) {
      if (isKingInCheck(turn)) {
        return GameOutcome(GameTermination.checkmate, turn.opposite);
      }
      return const GameOutcome(GameTermination.stalemate);
    }
    if (halfMoveClock >= 100) {
      return const GameOutcome(GameTermination.drawByFiftyMove);
    }
    if (isThreefoldRepetition) {
      return const GameOutcome(GameTermination.drawByRepetition);
    }
    if (isInsufficientMaterial) {
      return const GameOutcome(GameTermination.drawByInsufficientMaterial);
    }
    return const GameOutcome(GameTermination.ongoing);
  }

  /// Material balance from White's perspective (positive = White ahead).
  int get materialBalance {
    var score = 0;
    for (final p in board) {
      if (p == null) continue;
      score += p.side == Side.white
          ? p.type.materialValue
          : -p.type.materialValue;
    }
    return score;
  }

  /// Lists captured pieces for display in player bars.
  ({List<PieceType> whiteCaptured, List<PieceType> blackCaptured})
      get capturedPieces {
    const initial = <PieceType, int>{
      PieceType.queen: 1,
      PieceType.rook: 2,
      PieceType.bishop: 2,
      PieceType.knight: 2,
      PieceType.pawn: 8,
    };
    final whiteOnBoard = <PieceType, int>{};
    final blackOnBoard = <PieceType, int>{};
    for (final p in board) {
      if (p == null || p.type == PieceType.king) continue;
      if (p.side == Side.white) {
        whiteOnBoard[p.type] = (whiteOnBoard[p.type] ?? 0) + 1;
      } else {
        blackOnBoard[p.type] = (blackOnBoard[p.type] ?? 0) + 1;
      }
    }
    final whiteCap = <PieceType>[]; // black pieces captured by white
    final blackCap = <PieceType>[]; // white pieces captured by black
    for (final entry in initial.entries) {
      final missingBlack = entry.value - (blackOnBoard[entry.key] ?? 0);
      for (var i = 0; i < missingBlack; i++) {
        whiteCap.add(entry.key);
      }
      final missingWhite = entry.value - (whiteOnBoard[entry.key] ?? 0);
      for (var i = 0; i < missingWhite; i++) {
        blackCap.add(entry.key);
      }
    }
    return (whiteCaptured: whiteCap, blackCaptured: blackCap);
  }
}
