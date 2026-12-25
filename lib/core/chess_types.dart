/// Fundamental chess primitives used across engine, UI, coach, and PGN/FEN codecs.
library;

enum Side {
  white,
  black;

  Side get opposite => this == Side.white ? Side.black : Side.white;
  String get fenChar => this == Side.white ? 'w' : 'b';
}

enum PieceType {
  pawn,
  knight,
  bishop,
  rook,
  queen,
  king;

  int get materialValue => switch (this) {
        PieceType.pawn => 1,
        PieceType.knight => 3,
        PieceType.bishop => 3,
        PieceType.rook => 5,
        PieceType.queen => 9,
        PieceType.king => 0,
      };

  int get centipawnValue => switch (this) {
        PieceType.pawn => 100,
        PieceType.knight => 320,
        PieceType.bishop => 330,
        PieceType.rook => 500,
        PieceType.queen => 900,
        PieceType.king => 20000,
      };

  String get sanLetter => switch (this) {
        PieceType.pawn => '',
        PieceType.knight => 'N',
        PieceType.bishop => 'B',
        PieceType.rook => 'R',
        PieceType.queen => 'Q',
        PieceType.king => 'K',
      };

  String get lowerChar => switch (this) {
        PieceType.pawn => 'p',
        PieceType.knight => 'n',
        PieceType.bishop => 'b',
        PieceType.rook => 'r',
        PieceType.queen => 'q',
        PieceType.king => 'k',
      };

  static PieceType? fromChar(String ch) => switch (ch.toLowerCase()) {
        'p' => PieceType.pawn,
        'n' => PieceType.knight,
        'b' => PieceType.bishop,
        'r' => PieceType.rook,
        'q' => PieceType.queen,
        'k' => PieceType.king,
        _ => null,
      };
}

class Piece {
  final Side side;
  final PieceType type;

  const Piece(this.side, this.type);

  String get code =>
      '${side == Side.white ? 'w' : 'b'}${type.lowerChar.toUpperCase()}';

  String get fenChar =>
      side == Side.white ? type.lowerChar.toUpperCase() : type.lowerChar;

  static Piece? fromFenChar(String ch) {
    final t = PieceType.fromChar(ch);
    if (t == null) return null;
    final isUpper = ch == ch.toUpperCase();
    return Piece(isUpper ? Side.white : Side.black, t);
  }

  @override
  bool operator ==(Object other) =>
      other is Piece && other.side == side && other.type == type;

  @override
  int get hashCode => Object.hash(side, type);

  @override
  String toString() => fenChar;
}

/// Square indexing: 0 = a1, 7 = h1, 56 = a8, 63 = h8.
int squareOf(int file, int rank) => rank * 8 + file;
int fileOf(int sq) => sq & 7;
int rankOf(int sq) => sq >> 3;
bool isValidSquare(int file, int rank) =>
    file >= 0 && file < 8 && rank >= 0 && rank < 8;

String squareName(int sq) =>
    '${String.fromCharCode(97 + fileOf(sq))}${rankOf(sq) + 1}';

int parseSquareName(String s) {
  if (s.length != 2) return -1;
  final f = s.codeUnitAt(0) - 97;
  final r = s.codeUnitAt(1) - 49;
  if (!isValidSquare(f, r)) return -1;
  return squareOf(f, r);
}

class ChessMove {
  final int from;
  final int to;
  final PieceType? promotion;
  final bool isEnPassant;

  /// For castling (both standard and Chess960), [to] is the king's destination
  /// square (c1/g1/c8/g8) and [castleRookFrom] stores the rook's starting square.
  /// In Chess960 UCI protocol, Stockfish expects king-captures-rook (e.g. e1h1).
  final bool isCastleKingSide;
  final bool isCastleQueenSide;
  final int? castleRookFrom;

  const ChessMove({
    required this.from,
    required this.to,
    this.promotion,
    this.isEnPassant = false,
    this.isCastleKingSide = false,
    this.isCastleQueenSide = false,
    this.castleRookFrom,
  });

  bool get isCastle => isCastleKingSide || isCastleQueenSide;

  /// Standard UCI string (`e2e4`, `e7e8q`, or in Chess960 castling: king->rook).
  String toUci({bool chess960 = false}) {
    if (chess960 && isCastle && castleRookFrom != null) {
      return '${squareName(from)}${squareName(castleRookFrom!)}';
    }
    final promo = promotion?.lowerChar ?? '';
    return '${squareName(from)}${squareName(to)}$promo';
  }

  /// Standard UI destination UCI (always king's landing square for arrows/highlights).
  String get toBoardUci {
    final promo = promotion?.lowerChar ?? '';
    return '${squareName(from)}${squareName(to)}$promo';
  }

  @override
  bool operator ==(Object other) =>
      other is ChessMove &&
      other.from == from &&
      other.to == to &&
      other.promotion == promotion;

  @override
  int get hashCode => Object.hash(from, to, promotion);

  @override
  String toString() => toBoardUci;
}

class PlayedMove {
  final ChessMove move;
  final String san;
  final String uci;
  final String fenBefore;
  final String fenAfter;
  final Piece piece;
  final Piece? captured;
  final bool isCheck;
  final bool isCheckmate;
  final int ply; // 1-indexed

  const PlayedMove({
    required this.move,
    required this.san,
    required this.uci,
    required this.fenBefore,
    required this.fenAfter,
    required this.piece,
    this.captured,
    required this.isCheck,
    required this.isCheckmate,
    required this.ply,
  });
}

enum GameTermination {
  ongoing,
  checkmate,
  stalemate,
  drawByRepetition,
  drawByFiftyMove,
  drawByInsufficientMaterial,
  resignation,
  timeout,
  drawAgreed,
}

class GameOutcome {
  final GameTermination termination;
  final Side? winner; // null = draw or ongoing

  const GameOutcome(this.termination, [this.winner]);

  bool get isOver => termination != GameTermination.ongoing;

  String get pgnResult {
    if (!isOver) return '*';
    if (winner == Side.white) return '1-0';
    if (winner == Side.black) return '0-1';
    return '1/2-1/2';
  }
}

class BoardArrow {
  final int from;
  final int to;
  final int colorArgb;
  final double thickness;
  final String? label;

  const BoardArrow({
    required this.from,
    required this.to,
    required this.colorArgb,
    this.thickness = 1.0,
    this.label,
  });

  @override
  bool operator ==(Object other) =>
      other is BoardArrow &&
      other.from == from &&
      other.to == to &&
      other.colorArgb == colorArgb;

  @override
  int get hashCode => Object.hash(from, to, colorArgb);
}
