import 'dart:convert';
import 'package:flutter/services.dart';

class FamousGameEntry {
  final String title;
  final String white;
  final String black;
  final String year;
  final String event;
  final String eco;
  final String result;
  final String collection;
  final String pgn;

  const FamousGameEntry({
    required this.title,
    required this.white,
    required this.black,
    required this.year,
    required this.event,
    required this.eco,
    required this.result,
    required this.collection,
    required this.pgn,
  });

  bool colMatch(String q) => collection.toLowerCase().contains(q);
}

class FamousGamesLoader {
  FamousGamesLoader._();
  static final FamousGamesLoader instance = FamousGamesLoader._();

  List<FamousGameEntry>? _cache;

  Future<List<FamousGameEntry>> loadAll() async {
    if (_cache != null) return _cache!;
    final out = <FamousGameEntry>[];
    try {
      final raw = await rootBundle.loadString('assets/games/famous_games.json');
      final list = jsonDecode(raw) as List<dynamic>;
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        out.add(FamousGameEntry(
          title: (item['title'] ?? '').toString(),
          white: (item['white'] ?? 'White').toString(),
          black: (item['black'] ?? 'Black').toString(),
          year: (item['year'] ?? '').toString(),
          event: (item['event'] ?? '').toString(),
          eco: (item['eco'] ?? '').toString(),
          result: (item['result'] ?? '*').toString(),
          collection: (item['col'] ?? '').toString(),
          pgn: (item['pgn'] ?? '').toString(),
        ));
      }
    } catch (_) {}
    _cache = out;
    return out;
  }
}
