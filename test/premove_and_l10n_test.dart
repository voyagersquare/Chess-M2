import 'package:flutter_test/flutter_test.dart';
import 'package:chess_m2/core/chess_position.dart';
import 'package:chess_m2/core/chess_types.dart';
import 'package:chess_m2/l10n/app_strings.dart';

void main() {
  test('all 12 requested languages have non-empty core UI strings', () {
    const codes = ['hr', 'en', 'sr', 'de', 'fr', 'it', 'es', 'ru', 'cs', 'pl', 'hi', 'zh'];
    expect(kSupportedLanguages.map((e) => e.code).toSet(), codes.toSet());

    for (final c in codes) {
      final s = AppStrings(c);
      expect(s.navPlay, isNotEmpty);
      expect(s.navAnalyze, isNotEmpty);
      expect(s.navTraining, isNotEmpty);
      expect(s.navHistory, isNotEmpty);
      expect(s.navSettings, isNotEmpty);
      expect(s.famousGames, isNotEmpty);
      expect(s.book, isNotEmpty);
      expect(s.newGame, isNotEmpty);
      expect(s.noSavedGames, isNotEmpty);
      expect(s.onlinePlay, isNotEmpty);
      expect(s.drillFromStart, isNotEmpty);
      expect(s.accessibilitySection, isNotEmpty);
      expect(s.ttsLabel, isNotEmpty);
      expect(s.readPosition, isNotEmpty);
      expect(s.bufferTitle, isNotEmpty);
      expect(s.saveFenToBuffer, isNotEmpty);
      expect(s.savePgnToBuffer, isNotEmpty);
      expect(s.savedToBuffer, isNotEmpty);
      expect(s.loadFromBuffer, isNotEmpty);
      expect(s.bufferEmpty, isNotEmpty);
    }

    // Confirm Serbian Cyrillic really uses Cyrillic characters
    final sr = AppStrings('sr');
    expect(sr.navPlay, 'Играј');
    expect(sr.navAnalyze, 'Анализа');
    expect(sr.navSettings, 'Подешавања');

    // Confirm Hindi and Chinese use Devanagari and Han scripts
    final hi = AppStrings('hi');
    expect(hi.navPlay, 'खेलें');
    expect(hi.onlinePlay, 'ऑनलाइन खेलें');

    final zh = AppStrings('zh');
    expect(zh.navPlay, '对弈');
    expect(zh.onlinePlay, '在线对弈');
  });

  test('chained premoves validate cleanly against opponent replies', () {
    final pos = ChessPosition.initial();
    pos.makeMove(pos.parseUci('e2e4')!);
    final premoves = <ChessMove>[
      const ChessMove(from: 6, to: 21), // g1f3
      const ChessMove(from: 5, to: 26), // f1c4
    ];
    // Opponent plays e7e5
    pos.makeMove(pos.parseUci('e7e5')!);
    final first = pos.parseUci(premoves.removeAt(0).toBoardUci);
    expect(first, isNotNull);
    pos.makeMove(first!);
    // Opponent plays b8c6
    pos.makeMove(pos.parseUci('b8c6')!);
    final second = pos.parseUci(premoves.removeAt(0).toBoardUci);
    expect(second, isNotNull);
    pos.makeMove(second!);
    expect(premoves, isEmpty);
  });
}
