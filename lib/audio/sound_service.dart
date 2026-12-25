import 'package:flutter/services.dart';

class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const MethodChannel _channel =
      MethodChannel('com.voyagersquare.chess_m2/native');

  bool soundEnabled = true;
  bool hapticsEnabled = true;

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

  Future<void> shareText(String text, {String title = 'Chess M2 PGN'}) async {
    try {
      await _channel.invokeMethod('shareText', {'text': text, 'title': title});
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }
}
