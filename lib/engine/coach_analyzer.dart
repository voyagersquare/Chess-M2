import 'dart:math';
import '../core/chess_position.dart';
import '../core/chess_types.dart';
import 'engine_models.dart';

/// Free, unlimited Chess.com/Lichess-style coach & accuracy analyzer.
/// Generates plain-language Croatian & English explanations detailing
/// material, center control, king safety, piece activity, hanging pieces,
/// threats, and move classifications.
class CoachAnalyzer {
  /// Lichess win-probability formula (White's perspective, 0..100).
  static double winChanceWhite(int normalizedCp) {
    final clamped = normalizedCp.clamp(-10000, 10000);
    if (clamped >= 9000) return 100.0;
    if (clamped <= -9000) return 0.0;
    return 50.0 + 50.0 * (2.0 / (1.0 + exp(-0.00368208 * clamped)) - 1.0);
  }

  /// Converts win-chance loss (0..100) into Lichess-style per-move accuracy (0..100).
  static double moveAccuracy(double winPctLoss) {
    final loss = winPctLoss.clamp(0.0, 100.0);
    final acc = 103.1668 * exp(-0.04354 * loss) - 3.1669;
    return acc.clamp(0.0, 100.0);
  }

  /// Classifies a played move using win-percentage loss and best-move match.
  static MoveClassification classifyMove({
    required double winPctLoss,
    required bool isBestMove,
    required bool isSacrifice,
    required int evalAfterFromMoverCp,
  }) {
    if (isBestMove && isSacrifice && evalAfterFromMoverCp >= 120) {
      return MoveClassification.brilliant;
    }
    if (isBestMove || winPctLoss <= 1.6) {
      return MoveClassification.best;
    }
    if (winPctLoss <= 5.5) return MoveClassification.good;
    if (winPctLoss <= 11.5) return MoveClassification.inaccuracy;
    if (winPctLoss <= 20.5) return MoveClassification.mistake;
    return MoveClassification.blunder;
  }

  /// Builds a rich review item for one played move comparing pre- & post-eval.
  static MoveReviewItem buildMoveReview({
    required PlayedMove move,
    required EngineEvaluation evalBefore,
    required EngineEvaluation evalAfter,
    required bool chess960,
    bool isBookMove = false,
  }) {
    final isWhite = move.piece.side == Side.white;
    final beforeCp = evalBefore.normalizedCp;
    final afterCp = evalAfter.normalizedCp;

    final winBeforeMover =
        isWhite ? winChanceWhite(beforeCp) : 100.0 - winChanceWhite(beforeCp);
    final winAfterMover =
        isWhite ? winChanceWhite(afterCp) : 100.0 - winChanceWhite(afterCp);
    final winLoss = (winBeforeMover - winAfterMover).clamp(0.0, 100.0);

    final posBefore = ChessPosition.fromFen(move.fenBefore, chess960: chess960);
    final posAfter = ChessPosition.fromFen(move.fenAfter, chess960: chess960);

    final bestUci = evalBefore.bestMoveUci;
    final isBest = bestUci.isNotEmpty &&
        (bestUci == move.uci || bestUci == move.move.toBoardUci);
    final bestMoveObj = bestUci.isNotEmpty ? posBefore.parseUci(bestUci) : null;
    final bestSan = bestMoveObj != null
        ? posBefore.clone().makeMove(bestMoveObj).san
        : move.san;

    // Detect simple piece sacrifice (moved non-pawn piece into attacked square worth >= minor piece)
    final hangingBefore = findHangingPieces(posAfter, move.piece.side);
    final isSacrifice = move.piece.type != PieceType.pawn &&
        move.piece.type != PieceType.king &&
        move.captured == null &&
        hangingBefore.any((h) => h.sq == move.move.to && h.value >= 3);

    final evalAfterMoverCp = isWhite ? afterCp : -afterCp;
    final classification = (isBookMove && winLoss < 8.5)
        ? MoveClassification.book
        : classifyMove(
            winPctLoss: winLoss,
            isBestMove: isBest,
            isSacrifice: isSacrifice,
            evalAfterFromMoverCp: evalAfterMoverCp,
          );

    final motivesHr = detectMotives(posAfter, hr: true, lastMove: move);
    final motivesEn = detectMotives(posAfter, hr: false, lastMove: move);

    final expHr = _explainMove(
      move: move,
      classification: classification,
      bestSan: bestSan,
      evalBefore: evalBefore,
      evalAfter: evalAfter,
      posAfter: posAfter,
      hr: true,
    );
    final expEn = _explainMove(
      move: move,
      classification: classification,
      bestSan: bestSan,
      evalBefore: evalBefore,
      evalAfter: evalAfter,
      posAfter: posAfter,
      hr: false,
    );

    return MoveReviewItem(
      ply: move.ply,
      san: move.san,
      uci: move.uci,
      fenBefore: move.fenBefore,
      fenAfter: move.fenAfter,
      isWhite: isWhite,
      evalBeforeCp: beforeCp,
      evalAfterCp: afterCp,
      mateBefore: evalBefore.mateIn,
      mateAfter: evalAfter.mateIn,
      winPctLoss: winLoss.round(),
      accuracy: moveAccuracy(winLoss),
      classification: classification,
      bestMoveUci: bestUci.isNotEmpty ? bestUci : move.uci,
      bestMoveSan: bestSan,
      explanationHr: expHr,
      explanationEn: expEn,
      motivesHr: motivesHr,
      motivesEn: motivesEn,
      topLines: evalBefore.lines,
    );
  }

  /// Generates a live coaching card for the current board position.
  static CoachInsight explainCurrentPosition({
    required ChessPosition pos,
    required EngineEvaluation? eval,
    MoveReviewItem? lastMoveReview,
    required bool hr,
  }) {
    final motives = detectMotives(pos, hr: hr);
    final threatUci = (eval != null && eval.bestMoveUci.isNotEmpty)
        ? eval.bestMoveUci
        : null;

    if (lastMoveReview != null && lastMoveReview.classification.isAlert) {
      return CoachInsight(
        headline:
            '${lastMoveReview.classification.symbol} ${lastMoveReview.classification.label(hr)}: ${lastMoveReview.san}',
        detail: hr ? lastMoveReview.explanationHr : lastMoveReview.explanationEn,
        motives: hr ? lastMoveReview.motivesHr : lastMoveReview.motivesEn,
        classification: lastMoveReview.classification,
        betterMoveUci: lastMoveReview.bestMoveUci,
        betterMoveSan: lastMoveReview.bestMoveSan,
        threatMoveUci: threatUci,
      );
    }

    if (eval == null) {
      return CoachInsight(
        headline: hr ? 'Analiziram poziciju...' : 'Analyzing position...',
        detail: hr
            ? 'Stockfish 19 procjenjuje najbolji plan i prijetnje.'
            : 'Stockfish 19 is evaluating candidate plans and threats.',
        motives: motives,
      );
    }

    final score = eval.normalizedCp;
    String headline;
    if (eval.mateIn != null) {
      final m = eval.mateIn!;
      if (m > 0) {
        headline = hr ? 'Forsirani mat za Bijelog (M$m)' : 'Forced mate for White (M$m)';
      } else {
        headline = hr
            ? 'Forsirani mat za Crnog (M${m.abs()})'
            : 'Forced mate for Black (M${m.abs()})';
      }
    } else if (score.abs() < 45) {
      headline = hr ? 'Izjednačena pozicija (${eval.formatScore()})' : 'Balanced position (${eval.formatScore()})';
    } else if (score > 0) {
      headline = score > 220
          ? (hr ? 'Velika prednost Bijelog (${eval.formatScore()})' : 'Winning edge for White (${eval.formatScore()})')
          : (hr ? 'Prednost Bijelog (${eval.formatScore()})' : 'Advantage White (${eval.formatScore()})');
    } else {
      headline = score < -220
          ? (hr ? 'Velika prednost Crnog (${eval.formatScore()})' : 'Winning edge for Black (${eval.formatScore()})')
          : (hr ? 'Prednost Crnog (${eval.formatScore()})' : 'Advantage Black (${eval.formatScore()})');
    }

    final bestMove = threatUci != null ? pos.parseUci(threatUci) : null;
    final bestSan = bestMove != null ? pos.clone().makeMove(bestMove).san : null;

    final detailParts = <String>[];
    if (lastMoveReview != null && lastMoveReview.classification == MoveClassification.brilliant) {
      detailParts.add(hr ? 'Izvrstan taktički potez!' : 'Brilliant tactical idea!');
    }
    if (bestSan != null) {
      detailParts.add(hr
          ? 'Preporuka motora: $bestSan (${eval.formatScore()}, dubina ${eval.depth}).'
          : 'Engine suggests: $bestSan (${eval.formatScore()}, depth ${eval.depth}).');
    }
    final hanging = findHangingPieces(pos, pos.turn);
    if (hanging.isNotEmpty) {
      final sq = squareName(hanging.first.sq);
      detailParts.add(hr
          ? 'Pazi: figura na $sq nije dovoljno zaštićena.'
          : 'Watch out: piece on $sq appears hanging.');
    }

    return CoachInsight(
      headline: headline,
      detail: detailParts.join(' '),
      motives: motives,
      classification: lastMoveReview?.classification,
      betterMoveUci: threatUci,
      betterMoveSan: bestSan,
    );
  }

  /// Finds undefended or under-defended enemy/own pieces (fast hanging-piece check).
  static List<({int sq, Piece piece, int value})> findHangingPieces(
    ChessPosition pos,
    Side side,
  ) {
    final result = <({int sq, Piece piece, int value})>[];
    for (var sq = 0; sq < 64; sq++) {
      final p = pos.board[sq];
      if (p == null || p.side != side || p.type == PieceType.king) continue;
      final attackers = pos.attackersOf(sq, side.opposite);
      if (attackers.isEmpty) continue;
      final defenders = pos.attackersOf(sq, side);
      final minAttacker = attackers
          .map((a) => a.type.materialValue)
          .reduce((a, b) => a < b ? a : b);
      if (defenders.isEmpty || minAttacker < p.type.materialValue) {
        result.add((sq: sq, piece: p, value: p.type.materialValue));
      }
    }
    result.sort((a, b) => b.value.compareTo(a.value));
    return result;
  }

  /// Extracts strategic & tactical motive badges for the position.
  static List<String> detectMotives(
    ChessPosition pos, {
    required bool hr,
    PlayedMove? lastMove,
  }) {
    final tags = <String>[];

    // Check / Checkmate
    if (pos.inCheck) {
      tags.add(hr ? 'Šah!' : 'Check!');
    }

    // Material balance
    final mat = pos.materialBalance;
    if (mat >= 2) {
      tags.add(hr ? 'Materijal +$mat (B)' : 'Material +$mat (W)');
    } else if (mat <= -2) {
      tags.add(hr ? 'Materijal +${mat.abs()} (C)' : 'Material +${mat.abs()} (B)');
    }

    // Center control (d4, e4, d5, e5)
    const center = [27, 28, 35, 36]; // d4, e4, d5, e5
    var wCenter = 0, bCenter = 0;
    for (final sq in center) {
      if (pos.isSquareAttacked(sq, Side.white)) wCenter++;
      if (pos.isSquareAttacked(sq, Side.black)) bCenter++;
      final p = pos.board[sq];
      if (p?.side == Side.white) wCenter++;
      if (p?.side == Side.black) bCenter++;
    }
    if ((wCenter - bCenter).abs() >= 2) {
      tags.add(hr ? 'Kontrola centra' : 'Center control');
    }

    // Hanging pieces
    final hangingW = findHangingPieces(pos, Side.white);
    final hangingB = findHangingPieces(pos, Side.black);
    if (hangingW.isNotEmpty || hangingB.isNotEmpty) {
      tags.add(hr ? 'Nezaštićena figura' : 'Hanging piece');
    }

    // Castling / king safety
    if (lastMove != null && lastMove.move.isCastle) {
      tags.add(hr ? 'Sigurnost kralja' : 'King safety');
    } else if (pos.fullMoveNumber >= 10) {
      final wK = pos.findKing(Side.white);
      final bK = pos.findKing(Side.black);
      if ((wK >= 0 && fileOf(wK) == 4 && rankOf(wK) == 0) ||
          (bK >= 0 && fileOf(bK) == 4 && rankOf(bK) == 7)) {
        tags.add(hr ? 'Kralj u centru' : 'King in center');
      }
    }

    // Passed pawn detection
    if (_hasPassedPawn(pos, Side.white) || _hasPassedPawn(pos, Side.black)) {
      tags.add(hr ? 'Prohodni pješak' : 'Passed pawn');
    }

    // Development / activity
    if (pos.fullMoveNumber <= 12) {
      final wDev = _developedMinors(pos, Side.white);
      final bDev = _developedMinors(pos, Side.black);
      if ((wDev - bDev).abs() >= 2) {
        tags.add(hr ? 'Aktivnost figura' : 'Piece activity');
      }
    }

    return tags.take(4).toList();
  }

  static bool _hasPassedPawn(ChessPosition pos, Side side) {
    final pawn = Piece(side, PieceType.pawn);
    final enemyPawn = Piece(side.opposite, PieceType.pawn);
    for (var sq = 0; sq < 64; sq++) {
      if (pos.board[sq] != pawn) continue;
      final f = fileOf(sq);
      final r = rankOf(sq);
      if (side == Side.white && r < 4) continue;
      if (side == Side.black && r > 3) continue;
      var blocked = false;
      final dir = side == Side.white ? 1 : -1;
      for (var nr = r + dir; nr >= 0 && nr < 8; nr += dir) {
        for (var df = -1; df <= 1; df++) {
          final nf = f + df;
          if (nf >= 0 && nf < 8 && pos.board[squareOf(nf, nr)] == enemyPawn) {
            blocked = true;
            break;
          }
        }
        if (blocked) break;
      }
      if (!blocked) return true;
    }
    return false;
  }

  static int _developedMinors(ChessPosition pos, Side side) {
    final backRank = side == Side.white ? 0 : 7;
    var dev = 0;
    for (var sq = 0; sq < 64; sq++) {
      final p = pos.board[sq];
      if (p == null || p.side != side) continue;
      if ((p.type == PieceType.knight || p.type == PieceType.bishop) &&
          rankOf(sq) != backRank) {
        dev++;
      }
    }
    return dev;
  }

  static String _explainMove({
    required PlayedMove move,
    required MoveClassification classification,
    required String bestSan,
    required EngineEvaluation evalBefore,
    required EngineEvaluation evalAfter,
    required ChessPosition posAfter,
    required bool hr,
  }) {
    final deltaScore = evalAfter.formatScore();
    final hanging = findHangingPieces(posAfter, move.piece.side);

    switch (classification) {
      case MoveClassification.book:
        return hr
            ? 'Teorijski potez (Book Move) iz baze otvaranja.'
            : 'Book move — established opening theory.';
      case MoveClassification.brilliant:
        return hr
            ? 'Briljantna žrtva ili dubok taktički potez! Ocjena: $deltaScore.'
            : 'Brilliant sacrifice or deep tactical shot! Eval: $deltaScore.';
      case MoveClassification.best:
        if (move.isCheckmate) return hr ? 'Šah-mat!' : 'Checkmate!';
        if (move.move.isCastle) {
          return hr
              ? 'Izvrstan potez — rokada osigurava kralja i aktivira topa.'
              : 'Top move — castling secures the king and activates the rook.';
        }
        return hr
            ? 'Najjači potez prema Stockfishu 19 ($deltaScore).'
            : 'Top engine choice according to Stockfish 19 ($deltaScore).';
      case MoveClassification.good:
        return hr
            ? 'Solidan potez ($deltaScore). Alternativa: $bestSan.'
            : 'Solid move ($deltaScore). Alternative: $bestSan.';
      case MoveClassification.inaccuracy:
        return hr
            ? 'Blaga nepreciznost ($deltaScore). Bolji potez je bio $bestSan.'
            : 'Slight inaccuracy ($deltaScore). Stronger was $bestSan.';
      case MoveClassification.mistake:
        if (evalAfter.mateIn != null) {
          return hr
              ? 'Pogreška dopušta forsirani mat! Trebalo je igrati $bestSan.'
              : 'Mistake allows forced mate! Better was $bestSan.';
        }
        if (hanging.isNotEmpty) {
          final sq = squareName(hanging.first.sq);
          return hr
              ? 'Pogreška: ostavlja figuru na $sq ugroženom. Bolje: $bestSan.'
              : 'Mistake: leaves the piece on $sq vulnerable. Better: $bestSan.';
        }
        return hr
            ? 'Pogreška gubi prednost ($deltaScore). Preporuka je bila $bestSan.'
            : 'Mistake drops advantage ($deltaScore). Best was $bestSan.';
      case MoveClassification.blunder:
        if (evalAfter.mateIn != null) {
          return hr
              ? 'GRUBA GREŠKA: vodi u mat (${evalAfter.formatScore()})! Igraj $bestSan.'
              : 'BLUNDER: allows forced mate (${evalAfter.formatScore()})! Play $bestSan.';
        }
        if (hanging.isNotEmpty) {
          final sq = squareName(hanging.first.sq);
          return hr
              ? 'GRUBA GREŠKA: figura na $sq visi! Bolje je bilo $bestSan.'
              : 'BLUNDER: drops the piece on $sq! Better was $bestSan.';
        }
        return hr
            ? 'GRUBA GREŠKA: veliki pad ocjene na $deltaScore. Najbolje: $bestSan.'
            : 'BLUNDER: major swing to $deltaScore. Best move was $bestSan.';
    }
  }

  /// Summarizes per-move reviews into a complete [GameReviewReport].
  static GameReviewReport buildReport({
    required List<MoveReviewItem> items,
    required String engineName,
  }) {
    final whiteAccs = <double>[];
    final blackAccs = <double>[];
    final wCounts = {for (final c in MoveClassification.values) c: 0};
    final bCounts = {for (final c in MoveClassification.values) c: 0};

    for (final item in items) {
      if (item.isWhite) {
        whiteAccs.add(item.accuracy);
        wCounts[item.classification] = (wCounts[item.classification] ?? 0) + 1;
      } else {
        blackAccs.add(item.accuracy);
        bCounts[item.classification] = (bCounts[item.classification] ?? 0) + 1;
      }
    }

    double avg(List<double> xs) =>
        xs.isEmpty ? 100.0 : xs.reduce((a, b) => a + b) / xs.length;

    return GameReviewReport(
      whiteAccuracy: avg(whiteAccs),
      blackAccuracy: avg(blackAccs),
      whiteCounts: wCounts,
      blackCounts: bCounts,
      items: items,
      engineName: engineName,
    );
  }
}
