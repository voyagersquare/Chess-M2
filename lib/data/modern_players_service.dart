import 'dart:convert';
import 'dart:io';
import 'famous_games_loader.dart';

/// Fetches live games of ANY modern player (Nakamura, Carlsen, Firouzja,
/// Caruana, Gukesh, Nepomniachtchi, etc.) from free public Chess.com & Lichess APIs,
/// plus live Lichess TV & FIDE World Championship Broadcasts!
class ModernPlayersService {
  ModernPlayersService._();
  static final ModernPlayersService instance = ModernPlayersService._();

  static const Map<String, String> chessComPresets = {
    'Hikaru Nakamura': 'hikaru',
    'Magnus Carlsen': 'magnuscarlsen',
    'Fabiano Caruana': 'fabianocaruana',
    'Alireza Firouzja': 'firouzja2003',
    'Gukesh D': 'gukeshdommaraju',
    'Ian Nepomniachtchi': 'lachesisq',
    'Praggnanandhaa': 'rpragchess',
    'GothamChess': 'gothamchess',
  };

  Future<List<FamousGameEntry>> fetchChessComPlayer(
    String username, {
    int limit = 25,
  }) async {
    final user = username.trim().toLowerCase();
    if (user.isEmpty) return [];
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final archUri = Uri.parse('https://api.chess.com/pub/player/$user/games/archives');
      final archReq = await client.getUrl(archUri);
      archReq.headers.set('User-Agent', 'ChessM2-Android/1.3');
      final archRes = await archReq.close().timeout(const Duration(seconds: 8));
      if (archRes.statusCode != 200) return [];
      final archJson = jsonDecode(await utf8.decodeStream(archRes)) as Map<String, dynamic>;
      final archives = (archJson['archives'] as List<dynamic>? ?? []).cast<String>();
      if (archives.isEmpty) return [];

      final out = <FamousGameEntry>[];
      for (final monthUrl in archives.reversed.take(2)) {
        final mReq = await client.getUrl(Uri.parse(monthUrl));
        mReq.headers.set('User-Agent', 'ChessM2-Android/1.3');
        final mRes = await mReq.close().timeout(const Duration(seconds: 10));
        if (mRes.statusCode != 200) continue;
        final mJson = jsonDecode(await utf8.decodeStream(mRes)) as Map<String, dynamic>;
        final games = mJson['games'] as List<dynamic>? ?? [];
        for (final raw in games.reversed) {
          if (raw is! Map<String, dynamic>) continue;
          if ((raw['rules'] ?? 'chess') != 'chess') continue;
          final pgn = (raw['pgn'] ?? '').toString();
          if (pgn.isEmpty || !pgn.contains('1. ')) continue;

          final whiteMap = raw['white'] as Map<String, dynamic>? ?? {};
          final blackMap = raw['black'] as Map<String, dynamic>? ?? {};
          final wName = (whiteMap['username'] ?? 'White').toString();
          final bName = (blackMap['username'] ?? 'Black').toString();
          final wRes = (whiteMap['result'] ?? '').toString();
          final bRes = (blackMap['result'] ?? '').toString();
          final result = wRes == 'win'
              ? '1-0'
              : (bRes == 'win' ? '0-1' : '1/2-1/2');
          final tc = (raw['time_class'] ?? 'chess').toString();
          final ecoMatch = RegExp(r'\[ECO\s+"([^"]*)"\]').firstMatch(pgn);
          final dateMatch = RegExp(r'\[Date\s+"([^"]*)"\]').firstMatch(pgn);
          final date = dateMatch?.group(1) ?? '';
          final year = date.length >= 4 ? date.substring(0, 4) : '';
          final cleanBody = pgn
              .split(RegExp(r'\r?\n\r?\n'))
              .skip(1)
              .join('\n')
              .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          if (cleanBody.length < 15) continue;

          out.add(FamousGameEntry(
            title: '$wName vs $bName',
            white: wName,
            black: bName,
            year: year,
            event: 'Chess.com ($tc)',
            eco: ecoMatch?.group(1) ?? '',
            result: result,
            collection: 'Live: $user',
            pgn: '[Event "Chess.com $tc"]\n[White "$wName"]\n[Black "$bName"]\n[Date "$date"]\n[Result "$result"]\n\n$cleanBody',
          ));
          if (out.length >= limit) return out;
        }
      }
      return out;
    } catch (_) {
      return [];
    } finally {
      client.close();
    }
  }

  Future<List<FamousGameEntry>> fetchLichessPlayer(
    String username, {
    int limit = 20,
  }) async {
    final user = username.trim();
    if (user.isEmpty) return [];
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final uri = Uri.parse(
        'https://lichess.org/api/games/user/$user?max=$limit&pgnInJson=true&clocks=false&evals=false',
      );
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/x-ndjson');
      req.headers.set('User-Agent', 'ChessM2-Android/1.3');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final text = await utf8.decodeStream(res);
      final out = <FamousGameEntry>[];
      for (final line in text.split('\n')) {
        if (line.trim().isEmpty) continue;
        final j = jsonDecode(line) as Map<String, dynamic>;
        final pgn = (j['pgn'] ?? '').toString();
        if (pgn.isEmpty) continue;
        final players = j['players'] as Map<String, dynamic>? ?? {};
        final wName = ((players['white'] as Map?)?['user'] as Map?)?['name']?.toString() ?? 'Anonymous';
        final bName = ((players['black'] as Map?)?['user'] as Map?)?['name']?.toString() ?? 'Anonymous';
        final winner = j['winner']?.toString();
        final result = winner == 'white' ? '1-0' : (winner == 'black' ? '0-1' : '1/2-1/2');
        final speed = (j['speed'] ?? 'chess').toString();
        final ts = j['createdAt'] as int? ?? 0;
        final year = ts > 0 ? DateTime.fromMillisecondsSinceEpoch(ts).year.toString() : '';
        out.add(FamousGameEntry(
          title: '$wName vs $bName',
          white: wName,
          black: bName,
          year: year,
          event: 'Lichess ($speed)',
          eco: ((j['opening'] as Map?)?['eco'] ?? '').toString(),
          result: result,
          collection: 'Lichess: $user',
          pgn: pgn,
        ));
      }
      return out;
    } catch (_) {
      return [];
    } finally {
      client.close();
    }
  }

  /// Fetches live Lichess TV top games currently in progress.
  Future<List<Map<String, dynamic>>> fetchLichessTvChannels() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse('https://lichess.org/api/tv/channels'));
      req.headers.set('User-Agent', 'ChessM2-Android/1.3');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return [];
      final json = jsonDecode(await utf8.decodeStream(res)) as Map<String, dynamic>;
      final out = <Map<String, dynamic>>[];
      json.forEach((channel, data) {
        if (data is Map<String, dynamic>) {
          final user = data['user'] as Map<String, dynamic>? ?? {};
          out.add({
            'channel': channel,
            'name': (user['name'] ?? 'Master').toString(),
            'title': (user['title'] ?? '').toString(),
            'rating': data['rating'] ?? 0,
            'gameId': (data['gameId'] ?? '').toString(),
          });
        }
      });
      return out;
    } catch (_) {
      return [];
    } finally {
      client.close();
    }
  }

  /// Fetches live FIDE / GM broadcasts from Lichess.
  Future<List<Map<String, dynamic>>> fetchLichessBroadcasts() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse('https://lichess.org/api/broadcast?nb=10'));
      req.headers.set('User-Agent', 'ChessM2-Android/1.3');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return [];
      final text = await utf8.decodeStream(res);
      final out = <Map<String, dynamic>>[];
      for (final line in text.split('\n')) {
        if (line.trim().isEmpty) continue;
        final j = jsonDecode(line) as Map<String, dynamic>;
        final tour = j['tour'] as Map<String, dynamic>? ?? {};
        out.add({
          'name': (tour['name'] ?? 'Tournament').toString(),
          'url': (tour['url'] ?? 'https://lichess.org/broadcast').toString(),
          'tier': tour['tier'] ?? 0,
        });
      }
      return out;
    } catch (_) {
      return [];
    } finally {
      client.close();
    }
  }

  /// Imports a single public Lichess game PGN by its 8-char gameId.
  Future<FamousGameEntry?> fetchLichessGameById(String gameId) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(
        Uri.parse('https://lichess.org/game/export/$gameId?clocks=false&evals=false'),
      );
      req.headers.set('User-Agent', 'ChessM2-Android/1.3');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final pgn = await utf8.decodeStream(res);
      final wm = RegExp(r'\[White\s+"([^"]*)"\]').firstMatch(pgn);
      final bm = RegExp(r'\[Black\s+"([^"]*)"\]').firstMatch(pgn);
      final rm = RegExp(r'\[Result\s+"([^"]*)"\]').firstMatch(pgn);
      final w = wm?.group(1) ?? 'White';
      final b = bm?.group(1) ?? 'Black';
      return FamousGameEntry(
        title: '$w vs $b',
        white: w,
        black: b,
        year: 'LIVE',
        event: 'Lichess TV',
        eco: '',
        result: rm?.group(1) ?? '*',
        collection: 'Lichess Live',
        pgn: pgn,
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }
}
