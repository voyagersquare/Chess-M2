import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../core/chess_position.dart';
import 'polyglot_book.dart';

class EcoOpeningInfo {
  final String eco;
  final String name;
  final List<String> movesSan;
  final String finalPlacementKey; // board+turn+castling+ep prefix key

  const EcoOpeningInfo({
    required this.eco,
    required this.name,
    required this.movesSan,
    required this.finalPlacementKey,
  });
}

class ExplorerMoveStat {
  final String uci;
  final String san;
  final int white;
  final int draws;
  final int black;
  final int? averageRating;
  final String? openingName;
  final bool isOnlineMaster;

  const ExplorerMoveStat({
    required this.uci,
    required this.san,
    required this.white,
    required this.draws,
    required this.black,
    this.averageRating,
    this.openingName,
    this.isOnlineMaster = false,
  });

  int get total => white + draws + black;
}

class ExplorerTopGame {
  final String white;
  final String black;
  final int whiteRating;
  final int blackRating;
  final String winner; // white, black, draw
  final int year;
  final String id;

  const ExplorerTopGame({
    required this.white,
    required this.black,
    required this.whiteRating,
    required this.blackRating,
    required this.winner,
    required this.year,
    required this.id,
  });
}

class ExplorerResult {
  final String sourceName;
  final int white;
  final int draws;
  final int black;
  final String? eco;
  final String? openingName;
  final List<ExplorerMoveStat> moves;
  final List<ExplorerTopGame> topGames;
  final bool isOnline;

  const ExplorerResult({
    required this.sourceName,
    required this.white,
    required this.draws,
    required this.black,
    this.eco,
    this.openingName,
    required this.moves,
    this.topGames = const [],
    this.isOnline = false,
  });

  int get total => white + draws + black;
}

/// Unifies ALL opening & Master databases:
/// 1. Bundled 3,865 Lichess ECO openings (`eco_openings.tsv`, CC0) — offline
/// 2. Bundled GM 2530+ Polyglot Book (`gm2001.bin`, 30,416 entries) — offline
/// 3. Bundled Rodent Polyglot Book (`rodent.bin`, 175,355 entries) — offline
/// 4. Bundled Komodo Polyglot Book (`komodo.bin`, 578,126 entries) — offline
/// 5. Live Lichess Masters Database API (`explorer.lichess.ovh/masters`) — online
/// 6. Live Lichess Global Database API (`explorer.lichess.ovh/lichess`) — online
class OpeningDatabaseService {
  OpeningDatabaseService._();
  static final OpeningDatabaseService instance = OpeningDatabaseService._();

  bool _loaded = false;
  Future<void>? _loadFuture;

  PolyglotBook? gmBook;
  PolyglotBook? rodentBook;
  PolyglotBook? komodoBook;

  final List<EcoOpeningInfo> allEcoOpenings = [];
  // Map SAN prefix key -> EcoOpeningInfo
  final Map<String, EcoOpeningInfo> _ecoByMovePrefix = {};

  final Map<String, ExplorerResult> _onlineCache = {};

  Future<void> ensureLoaded() {
    if (_loaded) return Future.value();
    _loadFuture ??= _loadAll();
    return _loadFuture!;
  }

  Future<void> _loadAll() async {
    try {
      gmBook = await PolyglotBook.loadAsset('GM 2530+ (gm2001)', 'assets/books/gm2001.bin');
    } catch (_) {}
    try {
      rodentBook = await PolyglotBook.loadAsset('Rodent Book', 'assets/books/rodent.bin');
    } catch (_) {}
    try {
      komodoBook = await PolyglotBook.loadAsset('Komodo Book', 'assets/books/komodo.bin');
    } catch (_) {}

    // Load 3,865 Lichess ECO openings (fast line parser)
    try {
      final tsv = await rootBundle.loadString('assets/openings/eco_openings.tsv');
      final lines = tsv.split('\n');
      for (var i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;
        final parts = line.split('\t');
        if (parts.length < 3) continue;
        final eco = parts[0].trim();
        final name = parts[1].trim();
        final pgn = parts[2].trim();
        final tokens = pgn
            .split(RegExp(r'\s+'))
            .map((t) => t.replaceFirst(RegExp(r'^\d+\.+'), ''))
            .where((t) => t.isNotEmpty)
            .toList();
        if (tokens.isEmpty) continue;

        final info = EcoOpeningInfo(
          eco: eco,
          name: name,
          movesSan: tokens,
          finalPlacementKey: '',
        );
        allEcoOpenings.add(info);
        _ecoByMovePrefix[tokens.join(' ')] = info;
      }
      // Sort all 3,865 openings alphabetically by name (A -> Z)
      allEcoOpenings.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    } catch (_) {}
    _loaded = true;
  }

  /// Detects the deepest known ECO opening name for the played SAN sequence.
  EcoOpeningInfo? identifyBySanMoves(List<String> movesSan) {
    if (movesSan.isEmpty) return null;
    for (var len = movesSan.length; len >= 1; len--) {
      final key = movesSan.take(len).join(' ');
      final hit = _ecoByMovePrefix[key];
      if (hit != null) return hit;
    }
    return null;
  }

  /// Fast offline check: is [nextUci] a known Grandmaster Book Move in [pos]?
  bool isBookMove(ChessPosition pos, String nextUci) {
    if (pos.chess960) return false;
    final clean = nextUci.toLowerCase();
    for (final book in [gmBook, rodentBook, komodoBook]) {
      if (book == null) continue;
      final hits = book.lookup(pos);
      if (hits.any((h) => h.uci == clean)) return true;
    }
    return false;
  }

  /// Returns instant offline book moves from selected Polyglot book + ECO DB.
  ExplorerResult lookupOfflineBook(
    ChessPosition pos, {
    List<String> playedSanMoves = const [],
    String bookId = 'gm2001',
  }) {
    final ecoInfo = identifyBySanMoves(playedSanMoves);
    final book = switch (bookId) {
      'rodent' => rodentBook ?? gmBook,
      'komodo' => komodoBook ?? gmBook,
      _ => gmBook ?? rodentBook ?? komodoBook,
    };

    final entries = book?.lookup(pos) ?? const <BookMoveEntry>[];
    final moves = <ExplorerMoveStat>[];
    var totalW = 0;

    if (entries.isNotEmpty) {
      for (final e in entries.take(10)) {
        final mv = pos.parseUci(e.uci);
        if (mv == null) continue;
        final san = pos.clone().makeMove(mv).san;
        final nextEco = identifyBySanMoves([...playedSanMoves, san]);
        totalW += e.weight;
        moves.add(ExplorerMoveStat(
          uci: e.uci,
          san: san,
          white: e.weight,
          draws: 0,
          black: 0,
          openingName: nextEco != null ? '${nextEco.eco} ${nextEco.name}' : null,
        ));
      }
    } else if (playedSanMoves.length <= 10) {
      // Supplement with matching ECO openings continuing from current prefix
      final prefix = playedSanMoves.join(' ');
      final counts = <String, int>{};
      final names = <String, String>{};
      for (final o in allEcoOpenings) {
        if (o.movesSan.length <= playedSanMoves.length) continue;
        final matches = playedSanMoves.isEmpty ||
            o.movesSan.take(playedSanMoves.length).join(' ') == prefix;
        if (!matches) continue;
        final nextSan = o.movesSan[playedSanMoves.length];
        counts[nextSan] = (counts[nextSan] ?? 0) + 1;
        names.putIfAbsent(nextSan, () => '${o.eco} ${o.name}');
      }
      final sorted = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final kv in sorted.take(10)) {
        final mv = pos.parseSan(kv.key);
        if (mv == null) continue;
        totalW += kv.value;
        moves.add(ExplorerMoveStat(
          uci: mv.toBoardUci,
          san: kv.key,
          white: kv.value,
          draws: 0,
          black: 0,
          openingName: names[kv.key],
        ));
      }
    }

    return ExplorerResult(
      sourceName: book?.name ?? 'Lichess ECO (3,865)',
      white: totalW,
      draws: 0,
      black: 0,
      eco: ecoInfo?.eco,
      openingName: ecoInfo?.name,
      moves: moves,
      isOnline: false,
    );
  }

  /// Queries live **Lichess Masters DB** (1952–2026 OTB Master/GM games)
  /// or **Lichess Global DB** (`/lichess`), caching results in memory and
  /// automatically falling back to our offline GM Polyglot books when offline.
  Future<ExplorerResult> queryMastersOnline(
    ChessPosition pos, {
    List<String> playedSanMoves = const [],
    bool lichessGlobal = false,
  }) async {
    final endpoint = lichessGlobal ? 'lichess' : 'masters';
    final cacheKey = '$endpoint:${pos.fen}';
    final cached = _onlineCache[cacheKey];
    if (cached != null) return cached;

    try {
      final uri = Uri.parse(
        'https://explorer.lichess.ovh/$endpoint?fen=${Uri.encodeQueryComponent(pos.fen)}&moves=10&topGames=5',
      );
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/json');
      req.headers.set('User-Agent', 'ChessM2-Android/1.1');
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        client.close();
        return lookupOfflineBook(pos, playedSanMoves: playedSanMoves);
      }
      final body = await utf8.decodeStream(res);
      client.close();
      final json = jsonDecode(body) as Map<String, dynamic>;

      final w = json['white'] as int? ?? 0;
      final d = json['draws'] as int? ?? 0;
      final b = json['black'] as int? ?? 0;
      final op = json['opening'] as Map<String, dynamic>?;
      final ecoInfo = identifyBySanMoves(playedSanMoves);

      final movesRaw = json['moves'] as List<dynamic>? ?? [];
      final moves = <ExplorerMoveStat>[];
      for (final mr in movesRaw) {
        if (mr is! Map<String, dynamic>) continue;
        final mop = mr['opening'] as Map<String, dynamic>?;
        moves.add(ExplorerMoveStat(
          uci: (mr['uci'] ?? '').toString(),
          san: (mr['san'] ?? '').toString(),
          white: mr['white'] as int? ?? 0,
          draws: mr['draws'] as int? ?? 0,
          black: mr['black'] as int? ?? 0,
          averageRating: mr['averageRating'] as int?,
          openingName: mop != null ? '${mop['eco'] ?? ''} ${mop['name'] ?? ''}'.trim() : null,
          isOnlineMaster: true,
        ));
      }

      final topRaw = json['topGames'] as List<dynamic>? ?? [];
      final topGames = <ExplorerTopGame>[];
      for (final tg in topRaw) {
        if (tg is! Map<String, dynamic>) continue;
        final wp = tg['white'] as Map<String, dynamic>? ?? {};
        final bp = tg['black'] as Map<String, dynamic>? ?? {};
        topGames.add(ExplorerTopGame(
          id: (tg['id'] ?? '').toString(),
          white: (wp['name'] ?? 'White').toString(),
          black: (bp['name'] ?? 'Black').toString(),
          whiteRating: wp['rating'] as int? ?? 0,
          blackRating: bp['rating'] as int? ?? 0,
          winner: (tg['winner'] ?? 'draw').toString(),
          year: tg['year'] as int? ?? 0,
        ));
      }

      final result = ExplorerResult(
        sourceName: lichessGlobal ? 'Lichess Database (Live)' : 'Lichess Masters DB (Live)',
        white: w,
        draws: d,
        black: b,
        eco: (op?['eco'] as String?) ?? ecoInfo?.eco,
        openingName: (op?['name'] as String?) ?? ecoInfo?.name,
        moves: moves,
        topGames: topGames,
        isOnline: true,
      );
      if (_onlineCache.length > 200) _onlineCache.clear();
      _onlineCache[cacheKey] = result;
      return result;
    } catch (_) {
      return lookupOfflineBook(pos, playedSanMoves: playedSanMoves);
    }
  }
}
