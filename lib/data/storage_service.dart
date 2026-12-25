import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../audio/sound_service.dart';

class AppSettings {
  final String langCode; // hr, en, sr, de, fr, it, es, ru, cs, pl
  final String boardThemeId;
  final String pieceStyleId;
  final bool showCoords;
  final bool showLegalMoves;
  final bool showArrows;
  final bool liveCoach;
  final bool showMultiPv;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool ttsEnabled;
  final bool accessibilityMode;
  final int sfThreads;
  final int sfHashMb;
  final int customTimeMin;
  final int customTimeSec;
  final int customIncSec;

  bool get isCroatian => langCode == 'hr';

  const AppSettings({
    this.langCode = 'hr',
    this.boardThemeId = 'tournament_green',
    this.pieceStyleId = 'cburnett',
    this.showCoords = true,
    this.showLegalMoves = true,
    this.showArrows = true,
    this.liveCoach = true,
    this.showMultiPv = true,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.ttsEnabled = false,
    this.accessibilityMode = false,
    this.sfThreads = 2,
    this.sfHashMb = 32,
    this.customTimeMin = 10,
    this.customTimeSec = 0,
    this.customIncSec = 5,
  });

  AppSettings copyWith({
    String? langCode,
    bool? isCroatian,
    String? boardThemeId,
    String? pieceStyleId,
    bool? showCoords,
    bool? showLegalMoves,
    bool? showArrows,
    bool? liveCoach,
    bool? showMultiPv,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? ttsEnabled,
    bool? accessibilityMode,
    int? sfThreads,
    int? sfHashMb,
    int? customTimeMin,
    int? customTimeSec,
    int? customIncSec,
  }) =>
      AppSettings(
        langCode: langCode ?? (isCroatian == null ? this.langCode : (isCroatian ? 'hr' : 'en')),
        boardThemeId: boardThemeId ?? this.boardThemeId,
        pieceStyleId: pieceStyleId ?? this.pieceStyleId,
        showCoords: showCoords ?? this.showCoords,
        showLegalMoves: showLegalMoves ?? this.showLegalMoves,
        showArrows: showArrows ?? this.showArrows,
        liveCoach: liveCoach ?? this.liveCoach,
        showMultiPv: showMultiPv ?? this.showMultiPv,
        soundEnabled: soundEnabled ?? this.soundEnabled,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        ttsEnabled: ttsEnabled ?? this.ttsEnabled,
        accessibilityMode: accessibilityMode ?? this.accessibilityMode,
        sfThreads: sfThreads ?? this.sfThreads,
        sfHashMb: sfHashMb ?? this.sfHashMb,
        customTimeMin: customTimeMin ?? this.customTimeMin,
        customTimeSec: customTimeSec ?? this.customTimeSec,
        customIncSec: customIncSec ?? this.customIncSec,
      );

  Map<String, dynamic> toJson() => {
        'langCode': langCode,
        'isCroatian': isCroatian,
        'boardThemeId': boardThemeId,
        'pieceStyleId': pieceStyleId,
        'showCoords': showCoords,
        'showLegalMoves': showLegalMoves,
        'showArrows': showArrows,
        'liveCoach': liveCoach,
        'showMultiPv': showMultiPv,
        'soundEnabled': soundEnabled,
        'hapticsEnabled': hapticsEnabled,
        'ttsEnabled': ttsEnabled,
        'accessibilityMode': accessibilityMode,
        'sfThreads': sfThreads,
        'sfHashMb': sfHashMb,
        'customTimeMin': customTimeMin,
        'customTimeSec': customTimeSec,
        'customIncSec': customIncSec,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        langCode: j['langCode'] as String? ??
            ((j['isCroatian'] as bool? ?? true) ? 'hr' : 'en'),
        boardThemeId: j['boardThemeId'] as String? ?? 'tournament_green',
        pieceStyleId: j['pieceStyleId'] as String? ?? 'cburnett',
        showCoords: j['showCoords'] as bool? ?? true,
        showLegalMoves: j['showLegalMoves'] as bool? ?? true,
        showArrows: j['showArrows'] as bool? ?? true,
        liveCoach: j['liveCoach'] as bool? ?? true,
        showMultiPv: j['showMultiPv'] as bool? ?? true,
        soundEnabled: j['soundEnabled'] as bool? ?? true,
        hapticsEnabled: j['hapticsEnabled'] as bool? ?? true,
        ttsEnabled: j['ttsEnabled'] as bool? ?? false,
        accessibilityMode: j['accessibilityMode'] as bool? ?? false,
        sfThreads: (j['sfThreads'] as int? ?? 2).clamp(1, 4),
        sfHashMb: (j['sfHashMb'] as int? ?? 32).clamp(16, 128),
        customTimeMin: (j['customTimeMin'] as int? ?? 10).clamp(0, 180),
        customTimeSec: (j['customTimeSec'] as int? ?? 0).clamp(0, 59),
        customIncSec: (j['customIncSec'] as int? ?? 5).clamp(0, 180),
      );
}

class SavedGameRecord {
  final String id;
  final String whiteName;
  final String blackName;
  final String result; // 1-0, 0-1, 1/2-1/2
  final String termination;
  final String pgn;
  final String initialFen;
  final bool chess960;
  final int moveCount;
  final DateTime date;
  final double? whiteAccuracy;
  final double? blackAccuracy;
  final int? opponentElo;

  const SavedGameRecord({
    required this.id,
    required this.whiteName,
    required this.blackName,
    required this.result,
    required this.termination,
    required this.pgn,
    required this.initialFen,
    this.chess960 = false,
    required this.moveCount,
    required this.date,
    this.whiteAccuracy,
    this.blackAccuracy,
    this.opponentElo,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'whiteName': whiteName,
        'blackName': blackName,
        'result': result,
        'termination': termination,
        'pgn': pgn,
        'initialFen': initialFen,
        'chess960': chess960,
        'moveCount': moveCount,
        'date': date.toIso8601String(),
        'whiteAccuracy': whiteAccuracy,
        'blackAccuracy': blackAccuracy,
        'opponentElo': opponentElo,
      };

  factory SavedGameRecord.fromJson(Map<String, dynamic> j) => SavedGameRecord(
        id: j['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
        whiteName: j['whiteName'] as String? ?? 'White',
        blackName: j['blackName'] as String? ?? 'Black',
        result: j['result'] as String? ?? '*',
        termination: j['termination'] as String? ?? '',
        pgn: j['pgn'] as String? ?? '',
        initialFen: j['initialFen'] as String? ?? '',
        chess960: j['chess960'] as bool? ?? false,
        moveCount: j['moveCount'] as int? ?? 0,
        date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
        whiteAccuracy: (j['whiteAccuracy'] as num?)?.toDouble(),
        blackAccuracy: (j['blackAccuracy'] as num?)?.toDouble(),
        opponentElo: j['opponentElo'] as int?,
      );
}

class PlayerStats {
  final int puzzleRating;
  final int puzzlesSolved;
  final int puzzleBestStreak;
  final int puzzleRushBest;
  final int visionBest30s;
  final int visionBest60s;
  final int gamesWon;
  final int gamesLost;
  final int gamesDrawn;

  const PlayerStats({
    this.puzzleRating = 1200,
    this.puzzlesSolved = 0,
    this.puzzleBestStreak = 0,
    this.puzzleRushBest = 0,
    this.visionBest30s = 0,
    this.visionBest60s = 0,
    this.gamesWon = 0,
    this.gamesLost = 0,
    this.gamesDrawn = 0,
  });

  PlayerStats copyWith({
    int? puzzleRating,
    int? puzzlesSolved,
    int? puzzleBestStreak,
    int? puzzleRushBest,
    int? visionBest30s,
    int? visionBest60s,
    int? gamesWon,
    int? gamesLost,
    int? gamesDrawn,
  }) =>
      PlayerStats(
        puzzleRating: puzzleRating ?? this.puzzleRating,
        puzzlesSolved: puzzlesSolved ?? this.puzzlesSolved,
        puzzleBestStreak: puzzleBestStreak ?? this.puzzleBestStreak,
        puzzleRushBest: puzzleRushBest ?? this.puzzleRushBest,
        visionBest30s: visionBest30s ?? this.visionBest30s,
        visionBest60s: visionBest60s ?? this.visionBest60s,
        gamesWon: gamesWon ?? this.gamesWon,
        gamesLost: gamesLost ?? this.gamesLost,
        gamesDrawn: gamesDrawn ?? this.gamesDrawn,
      );

  Map<String, dynamic> toJson() => {
        'puzzleRating': puzzleRating,
        'puzzlesSolved': puzzlesSolved,
        'puzzleBestStreak': puzzleBestStreak,
        'puzzleRushBest': puzzleRushBest,
        'visionBest30s': visionBest30s,
        'visionBest60s': visionBest60s,
        'gamesWon': gamesWon,
        'gamesLost': gamesLost,
        'gamesDrawn': gamesDrawn,
      };

  factory PlayerStats.fromJson(Map<String, dynamic> j) => PlayerStats(
        puzzleRating: j['puzzleRating'] as int? ?? 1200,
        puzzlesSolved: j['puzzlesSolved'] as int? ?? 0,
        puzzleBestStreak: j['puzzleBestStreak'] as int? ?? 0,
        puzzleRushBest: j['puzzleRushBest'] as int? ?? 0,
        visionBest30s: j['visionBest30s'] as int? ?? 0,
        visionBest60s: j['visionBest60s'] as int? ?? 0,
        gamesWon: j['gamesWon'] as int? ?? 0,
        gamesLost: j['gamesLost'] as int? ?? 0,
        gamesDrawn: j['gamesDrawn'] as int? ?? 0,
      );
}

class BufferEntry {
  final String id;
  final String type; // 'fen' or 'pgn'
  final String label;
  final String content;
  final DateTime createdAt;

  const BufferEntry({
    required this.id,
    required this.type,
    required this.label,
    required this.content,
    required this.createdAt,
  });

  bool get isFen => type == 'fen';
  bool get isPgn => type == 'pgn';

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'label': label,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BufferEntry.fromJson(Map<String, dynamic> j) => BufferEntry(
        id: j['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        type: (j['type'] as String? ?? 'pgn').toLowerCase(),
        label: j['label'] as String? ?? '',
        content: j['content'] as String? ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  static const _settingsKey = 'chess_m2_settings_v1';
  static const _historyKey = 'chess_m2_history_v1';
  static const _statsKey = 'chess_m2_stats_v1';
  static const _bufferKey = 'chess_m2_buffer_v1';

  SharedPreferences? _prefs;
  final ValueNotifier<AppSettings> settings = ValueNotifier(const AppSettings());
  final ValueNotifier<List<SavedGameRecord>> history = ValueNotifier([]);
  final ValueNotifier<PlayerStats> stats = ValueNotifier(const PlayerStats());
  final ValueNotifier<List<BufferEntry>> buffer = ValueNotifier([]);

  BufferEntry? get latestBufferEntry => buffer.value.isNotEmpty ? buffer.value.first : null;
  BufferEntry? get latestFenEntry {
    for (final e in buffer.value) {
      if (e.isFen) return e;
    }
    return null;
  }

  BufferEntry? get latestPgnEntry {
    for (final e in buffer.value) {
      if (e.isPgn) return e;
    }
    return null;
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    final sRaw = _prefs?.getString(_settingsKey);
    if (sRaw != null) {
      try {
        settings.value = AppSettings.fromJson(jsonDecode(sRaw) as Map<String, dynamic>);
      } catch (_) {}
    }
    _syncSound(settings.value);

    final hRaw = _prefs?.getString(_historyKey);
    if (hRaw != null) {
      try {
        final list = jsonDecode(hRaw) as List<dynamic>;
        history.value = list
            .map((e) => SavedGameRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    final stRaw = _prefs?.getString(_statsKey);
    if (stRaw != null) {
      try {
        stats.value = PlayerStats.fromJson(jsonDecode(stRaw) as Map<String, dynamic>);
      } catch (_) {}
    }

    final bRaw = _prefs?.getString(_bufferKey);
    if (bRaw != null) {
      try {
        final list = jsonDecode(bRaw) as List<dynamic>;
        buffer.value = list
            .map((e) => BufferEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
  }

  Future<void> updateSettings(AppSettings next) async {
    settings.value = next;
    _syncSound(next);
    await _prefs?.setString(_settingsKey, jsonEncode(next.toJson()));
  }

  void _syncSound(AppSettings s) {
    SoundService.instance.soundEnabled = s.soundEnabled;
    SoundService.instance.hapticsEnabled = s.hapticsEnabled;
    SoundService.instance.ttsEnabled = s.ttsEnabled || s.accessibilityMode;
    SoundService.instance.langCode = s.langCode;
  }

  Future<void> saveGame(SavedGameRecord record) async {
    final updated = [record, ...history.value.where((g) => g.id != record.id)];
    final trimmed = updated.take(100).toList();
    history.value = trimmed;
    await _prefs?.setString(
      _historyKey,
      jsonEncode(trimmed.map((g) => g.toJson()).toList()),
    );
  }

  Future<void> deleteGame(String id) async {
    final updated = history.value.where((g) => g.id != id).toList();
    history.value = updated;
    await _prefs?.setString(
      _historyKey,
      jsonEncode(updated.map((g) => g.toJson()).toList()),
    );
  }

  Future<void> updateStats(PlayerStats next) async {
    stats.value = next;
    await _prefs?.setString(_statsKey, jsonEncode(next.toJson()));
  }

  Future<void> saveToBuffer({
    required String type,
    required String content,
    String? label,
  }) async {
    final clean = content.trim();
    if (clean.isEmpty) return;
    final normType = type.toLowerCase() == 'fen' ? 'fen' : 'pgn';
    final entry = BufferEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: normType,
      label: (label != null && label.trim().isNotEmpty)
          ? label.trim()
          : (normType == 'fen' ? 'FEN' : 'PGN'),
      content: clean,
      createdAt: DateTime.now(),
    );
    final updated = [
      entry,
      ...buffer.value.where((e) => !(e.type == normType && e.content == clean)),
    ].take(100).toList();
    buffer.value = updated;
    await _prefs?.setString(
      _bufferKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> deleteBufferEntry(String id) async {
    final updated = buffer.value.where((e) => e.id != id).toList();
    buffer.value = updated;
    await _prefs?.setString(
      _bufferKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearBuffer() async {
    buffer.value = [];
    await _prefs?.setString(_bufferKey, '[]');
  }
}
