import 'chess_position.dart';
import 'chess_types.dart';

class ParsedPgn {
  final Map<String, String> headers;
  final String initialFen;
  final bool chess960;
  final List<PlayedMove> moves;
  final String result;

  const ParsedPgn({
    required this.headers,
    required this.initialFen,
    required this.chess960,
    required this.moves,
    required this.result,
  });
}

class PgnCodec {
  /// Exports a game to standard PGN with optional move eval comments.
  static String export({
    required String whiteName,
    required String blackName,
    required List<PlayedMove> moves,
    required String result,
    String initialFen = ChessPosition.startFen,
    bool chess960 = false,
    String event = 'Chess trAIner Game',
    String site = 'Android (Stockfish 19)',
    DateTime? date,
    Map<int, String>? evalCommentsByPly,
    int? whiteElo,
    int? blackElo,
  }) {
    final d = date ?? DateTime.now();
    final dateStr =
        '${d.year.toString().padLeft(4, '0')}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

    final buf = StringBuffer();
    buf.writeln('[Event "$event"]');
    buf.writeln('[Site "$site"]');
    buf.writeln('[Date "$dateStr"]');
    buf.writeln('[Round "-"]');
    buf.writeln('[White "$whiteName"]');
    buf.writeln('[Black "$blackName"]');
    buf.writeln('[Result "$result"]');
    if (whiteElo != null) buf.writeln('[WhiteElo "$whiteElo"]');
    if (blackElo != null) buf.writeln('[BlackElo "$blackElo"]');
    if (chess960) buf.writeln('[Variant "Chess960"]');
    if (initialFen != ChessPosition.startFen) {
      buf.writeln('[SetUp "1"]');
      buf.writeln('[FEN "$initialFen"]');
    }
    buf.writeln();

    final tokens = <String>[];
    for (final m in moves) {
      if (m.piece.side == Side.white) {
        final moveNum = (m.ply + 1) ~/ 2;
        tokens.add('$moveNum. ${m.san}');
      } else {
        if (tokens.isEmpty) {
          final moveNum = m.ply ~/ 2;
          tokens.add('$moveNum... ${m.san}');
        } else {
          tokens.add(m.san);
        }
      }
      final comment = evalCommentsByPly?[m.ply];
      if (comment != null && comment.isNotEmpty) {
        tokens.add('{$comment}');
      }
    }
    tokens.add(result);

    // Soft-wrap at 78 chars
    final line = StringBuffer();
    for (final t in tokens) {
      if (line.isNotEmpty && line.length + t.length + 1 > 78) {
        buf.writeln(line.toString());
        line.clear();
      }
      if (line.isNotEmpty) line.write(' ');
      line.write(t);
    }
    if (line.isNotEmpty) buf.writeln(line.toString());
    return buf.toString();
  }

  /// Parses PGN text (headers, comments, NAGs, nested variations stripped).
  static ParsedPgn parse(String rawPgn) {
    final pgn = rawPgn.trim();
    if (pgn.isEmpty) {
      throw const FormatException('PGN is empty');
    }

    final headers = <String, String>{};
    final headerRegex = RegExp(r'^\[(\w+)\s+"([^"]*)"\]', multiLine: true);
    for (final match in headerRegex.allMatches(pgn)) {
      headers[match.group(1)!] = match.group(2)!;
    }

    final variant = (headers['Variant'] ?? '').toLowerCase();
    final chess960 = variant.contains('960') || variant.contains('fischer');
    final initialFen = headers['FEN'] ?? ChessPosition.startFen;
    final pos = ChessPosition.fromFen(initialFen, chess960: chess960);

    // Strip headers, {comments}, ;line comments, and nested (variations)
    var body = pgn.replaceAll(headerRegex, ' ');
    body = body.replaceAll(RegExp(r';[^\n]*'), ' ');
    body = _stripBraced(body);
    body = _stripParens(body);

    final rawTokens = body.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    final moves = <PlayedMove>[];
    var result = headers['Result'] ?? '*';

    for (var token in rawTokens) {
      if (token == '1-0' || token == '0-1' || token == '1/2-1/2' || token == '*') {
        result = token;
        break;
      }
      // Skip NAGs ($1, $4, etc.) and move numbers (1., 12..., 3.e4)
      if (token.startsWith(r'$')) continue;
      token = token.replaceFirst(RegExp(r'^\d+\.+'), '');
      if (token.isEmpty) continue;

      final move = pos.parseSan(token);
      if (move == null) {
        throw FormatException('Invalid SAN move "$token" at ply ${moves.length + 1}');
      }
      moves.add(pos.makeMove(move));
    }

    return ParsedPgn(
      headers: headers,
      initialFen: initialFen,
      chess960: pos.chess960,
      moves: moves,
      result: result,
    );
  }

  static String _stripBraced(String s) {
    final buf = StringBuffer();
    var depth = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        if (depth > 0) depth--;
      } else if (depth == 0) {
        buf.write(ch);
      }
    }
    return buf.toString();
  }

  static String _stripParens(String s) {
    final buf = StringBuffer();
    var depth = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(') {
        depth++;
      } else if (ch == ')') {
        if (depth > 0) depth--;
      } else if (depth == 0) {
        buf.write(ch);
      }
    }
    return buf.toString();
  }
}
