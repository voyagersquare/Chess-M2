import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_m2/core/pgn_codec.dart';

void main() {
  test('every famous game in famous_games.json parses legally via PgnCodec', () {
    final raw = File('assets/games/famous_games.json').readAsStringSync();
    final list = jsonDecode(raw) as List<dynamic>;
    expect(list.length, greaterThan(50));

    final broken = <String>[];
    for (final item in list) {
      final map = item as Map<String, dynamic>;
      final title = map['title'] as String;
      final pgn = map['pgn'] as String;
      try {
        final parsed = PgnCodec.parse(pgn);
        if (parsed.moves.isEmpty) {
          broken.add('$title: empty moves');
        }
      } catch (e) {
        broken.add('$title: $e');
      }
    }
    expect(broken, isEmpty, reason: 'Broken famous games:\n${broken.join('\n')}');
  });
}
