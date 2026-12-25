import 'package:flutter/services.dart';
import '../core/chess_position.dart';
import '../core/chess_types.dart';

class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const MethodChannel _channel =
      MethodChannel('com.voyagersquare.chess_m2/native');

  bool soundEnabled = true;
  bool hapticsEnabled = true;
  bool ttsEnabled = false;
  String langCode = 'hr';

  Future<void> playMove({
    bool capture = false,
    bool check = false,
    bool castle = false,
    bool promote = false,
  }) async {
    if (check) {
      await _play('check', 0.9);
      if (hapticsEnabled) HapticFeedback.mediumImpact();
    } else if (promote) {
      await _play('promote', 0.9);
      if (hapticsEnabled) HapticFeedback.mediumImpact();
    } else if (castle) {
      await _play('castle', 0.85);
      if (hapticsEnabled) HapticFeedback.lightImpact();
    } else if (capture) {
      await _play('capture', 0.9);
      if (hapticsEnabled) HapticFeedback.lightImpact();
    } else {
      await _play('move', 0.82);
      if (hapticsEnabled) HapticFeedback.selectionClick();
    }
  }

  Future<void> playBlunder() async {
    await _play('blunder', 0.88);
    if (hapticsEnabled) HapticFeedback.heavyImpact();
  }

  Future<void> playPuzzleOk() async {
    await _play('puzzle_ok', 0.85);
    if (hapticsEnabled) HapticFeedback.mediumImpact();
  }

  Future<void> playPuzzleFail() async {
    await _play('puzzle_fail', 0.82);
    if (hapticsEnabled) HapticFeedback.vibrate();
  }

  Future<void> playGameStart() => _play('game_start', 0.72);
  Future<void> playGameEnd() => _play('game_end', 0.8);
  Future<void> playLowTime() => _play('low_time', 0.65);

  Future<void> _play(String name, double volume) async {
    if (!soundEnabled) return;
    try {
      await _channel.invokeMethod('playSound', {'name': name, 'volume': volume});
    } catch (_) {}
  }

  /// Speaks text via native Android TextToSpeech (for blind & low-vision users).
  Future<void> speak(String text, {bool flush = true, bool force = false}) async {
    if (!force && !ttsEnabled) return;
    if (text.trim().isEmpty) return;
    try {
      await _channel.invokeMethod('speak', {
        'text': text,
        'lang': langCode,
        'flush': flush,
      });
    } catch (_) {}
  }

  Future<void> stopSpeak() async {
    try {
      await _channel.invokeMethod('stopSpeak');
    } catch (_) {}
  }

  String pieceName(PieceType type) {
    final hr = langCode == 'hr' || langCode == 'sr';
    if (hr) {
      return switch (type) {
        PieceType.pawn => 'pješak',
        PieceType.knight => 'skakač',
        PieceType.bishop => 'lovac',
        PieceType.rook => 'top',
        PieceType.queen => 'dama',
        PieceType.king => 'kralj',
      };
    }
    return switch (type) {
      PieceType.pawn => 'pawn',
      PieceType.knight => 'knight',
      PieceType.bishop => 'bishop',
      PieceType.rook => 'rook',
      PieceType.queen => 'queen',
      PieceType.king => 'king',
    };
  }

  String sideName(Side side) {
    final hr = langCode == 'hr' || langCode == 'sr';
    return side == Side.white
        ? (hr ? 'Bijeli' : 'White')
        : (hr ? 'Crni' : 'Black');
  }

  String describeMove(PlayedMove m) {
    final hr = langCode == 'hr' || langCode == 'sr';
    final s = sideName(m.piece.side);
    if (m.move.isCastleKingSide) return '$s: ${hr ? "mala rokada" : "castles kingside"}';
    if (m.move.isCastleQueenSide) return '$s: ${hr ? "velika rokada" : "castles queenside"}';
    final p = pieceName(m.piece.type);
    final to = squareName(m.move.to);
    final cap = m.captured != null
        ? (hr ? ' uzima ${pieceName(m.captured!.type)} na' : ' takes ${pieceName(m.captured!.type)} on')
        : '';
    final chk = m.isCheckmate
        ? (hr ? ', šah-mat!' : ', checkmate!')
        : (m.isCheck ? (hr ? ', šah!' : ', check!') : '');
    return '$s: $p$cap $to$chk';
  }

  String describeSquare(ChessPosition pos, int sq) {
    final hr = langCode == 'hr' || langCode == 'sr';
    final p = pos.at(sq);
    final name = squareName(sq);
    if (p == null) return '$name: ${hr ? "prazno polje" : "empty"}';
    return '$name: ${sideName(p.side)} ${pieceName(p.type)}';
  }

  String describePosition(ChessPosition pos) {
    final hr = langCode == 'hr' || langCode == 'sr';
    final turn = sideName(pos.turn);
    final piecesW = <String>[];
    final piecesB = <String>[];
    for (var sq = 0; sq < 64; sq++) {
      final p = pos.board[sq];
      if (p == null) continue;
      final label = '${pieceName(p.type)} ${squareName(sq)}';
      if (p.side == Side.white) {
        piecesW.add(label);
      } else {
        piecesB.add(label);
      }
    }
    final check = pos.inCheck ? (hr ? ' Kralj je u šahu.' : ' King is in check.') : '';
    if (hr) {
      return 'Na potezu je $turn.$check Bijeli ima: ${piecesW.take(12).join(', ')}. Crni ima: ${piecesB.take(12).join(', ')}.';
    }
    return '$turn to move.$check White: ${piecesW.take(12).join(', ')}. Black: ${piecesB.take(12).join(', ')}.';
  }

  Future<void> openUrl(String url) async {
    try {
      await _channel.invokeMethod('openUrl', {'url': url});
    } catch (_) {}
  }

  Future<void> shareText(String text, {String title = 'Chess trAIner PGN'}) async {
    try {
      await _channel.invokeMethod('shareText', {'text': text, 'title': title});
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }
}
