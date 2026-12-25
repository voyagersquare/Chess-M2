import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../core/chess_position.dart';
import '../core/chess_types.dart';
import 'polyglot_random.dart';

class BookMoveEntry {
  final String uci;
  final int weight;
  final String source;

  const BookMoveEntry({
    required this.uci,
    required this.weight,
    required this.source,
  });
}

/// Fast pure-Dart reader for official Polyglot (`.bin`) Grandmaster opening books.
/// Computes the exact 64-bit Polyglot Zobrist hash (verified against `gm2001.bin`).
class PolyglotBook {
  final String name;
  final ByteData _data;
  final int entryCount;

  PolyglotBook._(this.name, Uint8List bytes)
      : _data = ByteData.sublistView(bytes),
        entryCount = bytes.length ~/ 16;

  static Future<PolyglotBook> loadAsset(String name, String assetPath) async {
    final raw = await rootBundle.load(assetPath);
    return PolyglotBook._(name, raw.buffer.asUint8List());
  }

  /// Unsigned 64-bit comparison for two Dart signed 64-bit ints.
  static int _compareUnsigned(int a, int b) {
    final ua = a ^ (1 << 63);
    final ub = b ^ (1 << 63);
    return ua.compareTo(ub);
  }

  /// Computes exact Polyglot 64-bit Zobrist hash for [pos].
  static int hashPosition(ChessPosition pos) {
    var h = 0;

    // 1. Pieces (Polyglot piece order: BP=0, WP=1, BN=2, WN=3, BB=4, WB=5, BR=6, WR=7, BQ=8, WQ=9, BK=10, WK=11)
    for (var sq = 0; sq < 64; sq++) {
      final p = pos.board[sq];
      if (p == null) continue;
      final baseKind = switch (p.type) {
        PieceType.pawn => 0,
        PieceType.knight => 2,
        PieceType.bishop => 4,
        PieceType.rook => 6,
        PieceType.queen => 8,
        PieceType.king => 10,
      };
      final kind = baseKind + (p.side == Side.white ? 1 : 0);
      final rank = rankOf(sq);
      final file = fileOf(sq);
      h ^= kPolyglotRandom64[64 * kind + 8 * rank + file];
    }

    // 2. Castling rights (offsets 768..771: WK, WQ, BK, BQ)
    if (pos.whiteCastleKingFile >= 0) h ^= kPolyglotRandom64[768];
    if (pos.whiteCastleQueenFile >= 0) h ^= kPolyglotRandom64[769];
    if (pos.blackCastleKingFile >= 0) h ^= kPolyglotRandom64[770];
    if (pos.blackCastleQueenFile >= 0) h ^= kPolyglotRandom64[771];

    // 3. En passant (offsets 772..779) — ONLY hashed if an enemy pawn can actually capture e.p.
    if (pos.enPassantSq >= 0) {
      final epFile = fileOf(pos.enPassantSq);
      final epRank = rankOf(pos.enPassantSq);
      final pawnRank = pos.turn == Side.white ? epRank - 1 : epRank + 1;
      final attacker = Piece(pos.turn, PieceType.pawn);
      final canCapture = (epFile > 0 && pos.board[squareOf(epFile - 1, pawnRank)] == attacker) ||
          (epFile < 7 && pos.board[squareOf(epFile + 1, pawnRank)] == attacker);
      if (canCapture) {
        h ^= kPolyglotRandom64[772 + epFile];
      }
    }

    // 4. Side to move (offset 780 if WHITE to move)
    if (pos.turn == Side.white) {
      h ^= kPolyglotRandom64[780];
    }
    return h;
  }

  /// Looks up all legal book moves sorted descending by weight.
  List<BookMoveEntry> lookup(ChessPosition pos) {
    if (pos.chess960 || entryCount == 0) return const [];
    final target = hashPosition(pos);
    var lo = 0;
    var hi = entryCount - 1;
    var found = -1;

    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final key = _data.getInt64(mid * 16, Endian.big);
      final cmp = _compareUnsigned(key, target);
      if (cmp < 0) {
        lo = mid + 1;
      } else if (cmp > 0) {
        hi = mid - 1;
      } else {
        found = mid;
        break;
      }
    }
    if (found < 0) return const [];

    // Rewind to first duplicate key
    while (found > 0 && _data.getInt64((found - 1) * 16, Endian.big) == target) {
      found--;
    }

    final results = <BookMoveEntry>[];
    for (var i = found; i < entryCount; i++) {
      final off = i * 16;
      if (_data.getInt64(off, Endian.big) != target) break;
      final rawMove = _data.getUint16(off + 8, Endian.big);
      final weight = _data.getUint16(off + 10, Endian.big);
      var uci = _decodePolyglotMove(rawMove, pos);
      if (uci != null) {
        results.add(BookMoveEntry(uci: uci, weight: weight, source: name));
      }
    }
    results.sort((a, b) => b.weight.compareTo(a.weight));
    return results;
  }

  String? _decodePolyglotMove(int m, ChessPosition pos) {
    final toFile = m & 7;
    final toRank = (m >> 3) & 7;
    final fromFile = (m >> 6) & 7;
    final fromRank = (m >> 9) & 7;
    final promo = (m >> 12) & 7;

    var fromSq = squareOf(fromFile, fromRank);
    var toSq = squareOf(toFile, toRank);

    // Polyglot encodes castling as king-captures-rook (e1h1, e1a1, e8h8, e8a8)
    final p = pos.board[fromSq];
    if (p?.type == PieceType.king && fromFile == 4 && (toFile == 7 || toFile == 0)) {
      toSq = squareOf(toFile == 7 ? 6 : 2, fromRank);
    }

    final promoChar = switch (promo) {
      1 => 'n',
      2 => 'b',
      3 => 'r',
      4 => 'q',
      _ => '',
    };
    final uci = '${squareName(fromSq)}${squareName(toSq)}$promoChar';
    if (pos.parseUci(uci) == null) return null;
    return uci;
  }
}
