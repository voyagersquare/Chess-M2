import 'dart:math';

/// True Fischer Random / Chess960 starting position generator (SP #0–#959).
/// Guarantees opposite-colored bishops and king placed strictly between the two rooks.
class Chess960 {
  static final Random _rng = Random();

  /// Returns a valid Chess960 starting position ID in [0, 959] and its FEN.
  static ({int id, String fen, String backRank}) generateRandom() {
    return fromId(_rng.nextInt(960));
  }

  /// Generates exact Scharnagl Chess960 position from SP number [0..959].
  /// Standard chess corresponds to SP #518 (`RNBQKBNR`).
  static ({int id, String fen, String backRank}) fromId(int rawId) {
    final id = rawId.clamp(0, 959);
    final board = List<String>.filled(8, '');

    // Step 1: Light-squared bishop (odd files: 1,3,5,7)
    var n = id;
    final b1 = (n % 4) * 2 + 1;
    n ~/= 4;
    board[b1] = 'B';

    // Step 2: Dark-squared bishop (even files: 0,2,4,6)
    final b2 = (n % 4) * 2;
    n ~/= 4;
    board[b2] = 'B';

    // Step 3: Queen on nth empty square
    final qIdx = n % 6;
    n ~/= 6;
    _placeOnEmpty(board, qIdx, 'Q');

    // Step 4: Two knights from Scharnagl table (0..9)
    const knightPairs = <List<int>>[
      [0, 1], [0, 2], [0, 3], [0, 4],
      [1, 2], [1, 3], [1, 4],
      [2, 3], [2, 4],
      [3, 4],
    ];
    final pair = knightPairs[n];
    final emptyIndices = <int>[];
    for (var i = 0; i < 8; i++) {
      if (board[i].isEmpty) emptyIndices.add(i);
    }
    board[emptyIndices[pair[0]]] = 'N';
    board[emptyIndices[pair[1]]] = 'N';

    // Step 5: Remaining 3 squares MUST be R - K - R in order
    final rem = <int>[];
    for (var i = 0; i < 8; i++) {
      if (board[i].isEmpty) rem.add(i);
    }
    board[rem[0]] = 'R';
    board[rem[1]] = 'K';
    board[rem[2]] = 'R';

    final whiteRank = board.join();
    final blackRank = whiteRank.toLowerCase();

    // Use standard KQkq or X-FEN rook-file letters (compatible with Stockfish 19 UCI_Chess960)
    final qRookFile = String.fromCharCode(65 + rem[0]); // A..H
    final kRookFile = String.fromCharCode(65 + rem[2]);
    final castling = '$kRookFile$qRookFile${kRookFile.toLowerCase()}${qRookFile.toLowerCase()}';
    final fen = '$blackRank/pppppppp/8/8/8/8/PPPPPPPP/$whiteRank w $castling - 0 1';
    return (id: id, fen: fen, backRank: whiteRank);
  }

  static void _placeOnEmpty(List<String> board, int nth, String piece) {
    var count = 0;
    for (var i = 0; i < 8; i++) {
      if (board[i].isEmpty) {
        if (count == nth) {
          board[i] = piece;
          return;
        }
        count++;
      }
    }
  }
}
