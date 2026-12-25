import 'package:flutter/foundation.dart';

class PvLine {
  final int multiPv;
  final int depth;
  final int? scoreCp; // From White's perspective
  final int? mateIn; // Positive = White mates, Negative = Black mates
  final List<String> pvUci;
  final int? wdlWin; // 0..1000 from White's perspective
  final int? wdlDraw;
  final int? wdlLoss;
  final int nodes;
  final int nps;

  const PvLine({
    required this.multiPv,
    required this.depth,
    this.scoreCp,
    this.mateIn,
    required this.pvUci,
    this.wdlWin,
    this.wdlDraw,
    this.wdlLoss,
    this.nodes = 0,
    this.nps = 0,
  });

  String get bestMoveUci => pvUci.isNotEmpty ? pvUci.first : '';

  /// Normalized numeric score for sorting/bars (mate mapped to +/- 10000).
  int get normalizedCp {
    if (mateIn != null) {
      if (mateIn! > 0) return 10000 - mateIn! * 10;
      return -10000 - mateIn! * 10;
    }
    return scoreCp ?? 0;
  }

  /// Displays human score from White's perspective (`+1.45`, `-0.30`, `M3`, `-M2`).
  String formatScore() {
    if (mateIn != null) {
      return mateIn! > 0 ? 'M${mateIn!}' : '-M${mateIn!.abs()}';
    }
    final cp = (scoreCp ?? 0) / 100.0;
    if (cp.abs() < 0.05) return '0.00';
    return cp > 0 ? '+${cp.toStringAsFixed(2)}' : cp.toStringAsFixed(2);
  }
}

class EngineEvaluation {
  final String fen;
  final List<PvLine> lines;
  final int depth;
  final int nodes;
  final int nps;
  final bool isFinal;
  final String engineName;

  const EngineEvaluation({
    required this.fen,
    required this.lines,
    required this.depth,
    this.nodes = 0,
    this.nps = 0,
    this.isFinal = false,
    this.engineName = 'Stockfish 19',
  });

  PvLine? get bestLine => lines.isNotEmpty ? lines.first : null;
  int? get scoreCp => bestLine?.scoreCp;
  int? get mateIn => bestLine?.mateIn;
  int get normalizedCp => bestLine?.normalizedCp ?? 0;
  String get bestMoveUci => bestLine?.bestMoveUci ?? '';
  String formatScore() => bestLine?.formatScore() ?? '0.00';
}

enum MoveClassification {
  book,
  brilliant,
  best,
  good,
  inaccuracy,
  mistake,
  blunder;

  String get symbol => switch (this) {
        MoveClassification.book => '📖',
        MoveClassification.brilliant => '!!',
        MoveClassification.best => '★',
        MoveClassification.good => '✓',
        MoveClassification.inaccuracy => '?!',
        MoveClassification.mistake => '?',
        MoveClassification.blunder => '??',
      };

  int get colorArgb => switch (this) {
        MoveClassification.book => 0xFFA88B63,
        MoveClassification.brilliant => 0xFF26C6DA,
        MoveClassification.best => 0xFF81B64C,
        MoveClassification.good => 0xFF97AF8B,
        MoveClassification.inaccuracy => 0xFFF7C631,
        MoveClassification.mistake => 0xFFE58F2A,
        MoveClassification.blunder => 0xFFCA3431,
      };

  String label(bool hr) => switch (this) {
        MoveClassification.book => hr ? 'Teorija (Book)' : 'Book Move',
        MoveClassification.brilliant => hr ? 'Briljantno' : 'Brilliant',
        MoveClassification.best => hr ? 'Najbolje' : 'Best',
        MoveClassification.good => hr ? 'Dobro' : 'Good',
        MoveClassification.inaccuracy => hr ? 'Nepreciznost' : 'Inaccuracy',
        MoveClassification.mistake => hr ? 'Pogreška' : 'Mistake',
        MoveClassification.blunder => hr ? 'Gruba greška' : 'Blunder',
      };

  bool get isAlert =>
      this == MoveClassification.mistake || this == MoveClassification.blunder;
}

class CoachInsight {
  final String headline;
  final String detail;
  final List<String> motives;
  final MoveClassification? classification;
  final String? betterMoveUci;
  final String? betterMoveSan;
  final String? threatMoveUci;

  const CoachInsight({
    required this.headline,
    required this.detail,
    this.motives = const [],
    this.classification,
    this.betterMoveUci,
    this.betterMoveSan,
    this.threatMoveUci,
  });
}

class MoveReviewItem {
  final int ply; // 1-indexed
  final String san;
  final String uci;
  final String fenBefore;
  final String fenAfter;
  final bool isWhite;
  final int evalBeforeCp;
  final int evalAfterCp;
  final int? mateBefore;
  final int? mateAfter;
  final int winPctLoss; // 0..100 integer approx or double stored separately
  final double accuracy;
  final MoveClassification classification;
  final String bestMoveUci;
  final String bestMoveSan;
  final String explanationHr;
  final String explanationEn;
  final List<String> motivesHr;
  final List<String> motivesEn;
  final List<PvLine> topLines;

  const MoveReviewItem({
    required this.ply,
    required this.san,
    required this.uci,
    required this.fenBefore,
    required this.fenAfter,
    required this.isWhite,
    required this.evalBeforeCp,
    required this.evalAfterCp,
    this.mateBefore,
    this.mateAfter,
    required this.winPctLoss,
    required this.accuracy,
    required this.classification,
    required this.bestMoveUci,
    required this.bestMoveSan,
    required this.explanationHr,
    required this.explanationEn,
    this.motivesHr = const [],
    this.motivesEn = const [],
    this.topLines = const [],
  });
}

class GameReviewReport {
  final double whiteAccuracy;
  final double blackAccuracy;
  final Map<MoveClassification, int> whiteCounts;
  final Map<MoveClassification, int> blackCounts;
  final List<MoveReviewItem> items;
  final String engineName;

  const GameReviewReport({
    required this.whiteAccuracy,
    required this.blackAccuracy,
    required this.whiteCounts,
    required this.blackCounts,
    required this.items,
    required this.engineName,
  });

  List<MoveReviewItem> get turningPoints {
    final sorted = List<MoveReviewItem>.from(items)
      ..sort((a, b) => b.winPctLoss.compareTo(a.winPctLoss));
    return sorted.where((i) => i.winPctLoss >= 8).take(5).toList();
  }
}

@immutable
class EngineStatus {
  final bool nativeAvailable;
  final bool running;
  final bool usingFallback;
  final String engineName;
  final String primaryAbi;
  final String androidVersion;
  final String deviceModel;
  final int cpuCores;
  final int threads;
  final int hashMb;
  final String? lastError;
  final List<String> recentLog;
  final String? binaryPath;
  final int sizeBytes;

  const EngineStatus({
    this.nativeAvailable = false,
    this.running = false,
    this.usingFallback = false,
    this.engineName = 'Stockfish 19',
    this.primaryAbi = 'unknown',
    this.androidVersion = '',
    this.deviceModel = '',
    this.cpuCores = 4,
    this.threads = 2,
    this.hashMb = 32,
    this.lastError,
    this.recentLog = const [],
    this.binaryPath,
    this.sizeBytes = 0,
  });

  EngineStatus copyWith({
    bool? nativeAvailable,
    bool? running,
    bool? usingFallback,
    String? engineName,
    String? primaryAbi,
    String? androidVersion,
    String? deviceModel,
    int? cpuCores,
    int? threads,
    int? hashMb,
    String? lastError,
    bool clearError = false,
    List<String>? recentLog,
    String? binaryPath,
    int? sizeBytes,
  }) =>
      EngineStatus(
        nativeAvailable: nativeAvailable ?? this.nativeAvailable,
        running: running ?? this.running,
        usingFallback: usingFallback ?? this.usingFallback,
        engineName: engineName ?? this.engineName,
        primaryAbi: primaryAbi ?? this.primaryAbi,
        androidVersion: androidVersion ?? this.androidVersion,
        deviceModel: deviceModel ?? this.deviceModel,
        cpuCores: cpuCores ?? this.cpuCores,
        threads: threads ?? this.threads,
        hashMb: hashMb ?? this.hashMb,
        lastError: clearError ? null : (lastError ?? this.lastError),
        recentLog: recentLog ?? this.recentLog,
        binaryPath: binaryPath ?? this.binaryPath,
        sizeBytes: sizeBytes ?? this.sizeBytes,
      );
}
