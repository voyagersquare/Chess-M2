import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../core/chess_position.dart';
import '../core/chess_types.dart';
import '../core/local_engine.dart';
import 'engine_models.dart';

/// Manages the official native Stockfish 19 ARM64 UCI process on Android 14
/// with buffered EventChannel delivery, awaited initialization gate, auto-retry,
/// strict FEN validation, Multi-PV, WDL, UCI_Elo strength limiting, Chess960,
/// full diagnostics, and graceful pure-Dart fallback.
class StockfishService {
  StockfishService._();
  static final StockfishService instance = StockfishService._();

  static const MethodChannel _channel =
      MethodChannel('com.voyagersquare.chess_m2/native');
  static const EventChannel _streamChannel =
      EventChannel('com.voyagersquare.chess_m2/stockfish_stream');

  StreamSubscription<dynamic>? _streamSub;
  Completer<void>? _initCompleter;
  Completer<void>? _uciOkCompleter;
  Completer<void>? _readyOkCompleter;
  Completer<String?>? _bestMoveCompleter;

  final ValueNotifier<EngineStatus> status =
      ValueNotifier(const EngineStatus());

  final Map<int, PvLine> _currentLines = {};
  String _currentFen = ChessPosition.startFen;
  Side _currentTurn = Side.white;
  int _currentDepth = 0;
  int _currentNodes = 0;
  int _currentNps = 0;
  bool _initialized = false;
  bool _busy = false;
  bool _cancelRequested = false;
  bool _chess960Mode = false;
  int _threads = 2;
  int _hashMb = 32;
  int _multiPv = 3;
  void Function(EngineEvaluation eval)? _liveCallback;
  final Random _rng = Random();

  // Serializes engine commands so search calls never collide
  Future<void> _queue = Future.value();

  Future<void> _ensureInitialized() async {
    if (_initCompleter != null) {
      await _initCompleter!.future;
    }
  }

  Future<void> initialize({int threads = 2, int hashMb = 32}) async {
    _threads = threads.clamp(1, 4);
    _hashMb = hashMb.clamp(16, 128);
    if (_initialized) {
      await _ensureInitialized();
      return;
    }
    _initialized = true;
    _initCompleter = Completer<void>();

    try {
      await _refreshInfo();

      if (!status.value.nativeAvailable) {
        status.value = status.value.copyWith(
          usingFallback: true,
          engineName: 'Fallback Engine (Dart)',
          lastError: status.value.lastError ?? 'libstockfish.so not found in nativeLibraryDir',
        );
        return;
      }

      _streamSub ??= _streamChannel.receiveBroadcastStream().listen(
            _handleEvent,
            onError: (_) {},
          );

      // Brief yield so Android EventChannel registers onListen before handshake
      await Future<void>.delayed(const Duration(milliseconds: 60));

      var ok = await _startAndHandshake();
      if (!ok) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
        ok = await _startAndHandshake();
      }
      await _refreshInfo();
    } on MissingPluginException {
      status.value = status.value.copyWith(
        nativeAvailable: false,
        usingFallback: true,
        engineName: 'Fallback Engine (Dart)',
        lastError: 'Native plugin channel unavailable',
      );
    } catch (e) {
      status.value = status.value.copyWith(
        usingFallback: true,
        engineName: 'Fallback Engine (Dart)',
        lastError: e.toString(),
      );
    } finally {
      if (_initCompleter != null && !_initCompleter!.isCompleted) {
        _initCompleter!.complete();
      }
    }
  }

  Future<void> _refreshInfo() async {
    try {
      final infoRaw = await _channel.invokeMapMethod<String, dynamic>('sfInfo');
      final info = infoRaw ?? {};
      final available = info['available'] == true;
      final running = info['running'] == true;
      final primaryAbi = (info['primaryAbi'] ?? 'unknown').toString();
      final androidVersion = (info['androidVersion'] ?? '').toString();
      final deviceModel = (info['deviceModel'] ?? '').toString();
      final cpuCores = (info['cpuCores'] is int) ? info['cpuCores'] as int : 4;
      final sizeBytes = (info['sizeBytes'] is int) ? info['sizeBytes'] as int : 0;
      final path = info['path']?.toString();
      final err = info['lastError']?.toString();
      final logsRaw = info['recentLog'];
      final logs = logsRaw is List
          ? logsRaw.map((e) => e.toString()).toList()
          : const <String>[];

      status.value = status.value.copyWith(
        nativeAvailable: available,
        running: running || status.value.running,
        primaryAbi: primaryAbi,
        androidVersion: androidVersion,
        deviceModel: deviceModel,
        cpuCores: cpuCores,
        threads: _threads,
        hashMb: _hashMb,
        binaryPath: path,
        sizeBytes: sizeBytes,
        lastError: (err != null && err.isNotEmpty) ? err : status.value.lastError,
        recentLog: logs,
      );
    } catch (_) {}
  }

  Future<Map<String, dynamic>> fetchDiagnostics() async {
    await _refreshInfo();
    return {
      'engineName': status.value.engineName,
      'nativeAvailable': status.value.nativeAvailable,
      'running': status.value.running,
      'usingFallback': status.value.usingFallback,
      'primaryAbi': status.value.primaryAbi,
      'androidVersion': status.value.androidVersion,
      'deviceModel': status.value.deviceModel,
      'cpuCores': status.value.cpuCores,
      'binaryPath': status.value.binaryPath ?? '',
      'sizeBytes': status.value.sizeBytes,
      'lastError': status.value.lastError ?? '',
      'recentLog': status.value.recentLog,
    };
  }

  Future<bool> restart() async {
    await _ensureInitialized();
    try {
      await _channel.invokeMethod('sfStop');
    } catch (_) {}
    _streamSub ??= _streamChannel.receiveBroadcastStream().listen(
          _handleEvent,
          onError: (_) {},
        );
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await _refreshInfo();
    if (!status.value.nativeAvailable) return false;
    final ok = await _startAndHandshake();
    await _refreshInfo();
    return ok;
  }

  Future<bool> _startAndHandshake() async {
    try {
      final started = await _channel.invokeMethod<bool>('sfStart') ?? false;
      if (!started) {
        await _refreshInfo();
        status.value = status.value.copyWith(
          running: false,
          usingFallback: true,
          engineName: 'Fallback Engine (Dart)',
          lastError: status.value.lastError ?? 'Failed to launch libstockfish.so',
        );
        return false;
      }

      _uciOkCompleter = Completer<void>();
      final sent = await _send('uci');
      if (!sent) {
        await _refreshInfo();
        status.value = status.value.copyWith(
          running: false,
          usingFallback: true,
          engineName: 'Fallback Engine (Dart)',
          lastError: status.value.lastError ?? 'Failed to write uci command to Stockfish',
        );
        return false;
      }
      // Generous timeout for first SFNNv16 NNUE initialization on Snapdragon 680
      await _uciOkCompleter!.future.timeout(const Duration(seconds: 15));

      await _send('setoption name Threads value $_threads');
      await _send('setoption name Hash value $_hashMb');
      await _send('setoption name UCI_ShowWDL value true');
      await _send('setoption name MultiPV value $_multiPv');
      await _send('setoption name UCI_Chess960 value $_chess960Mode');
      await _waitReady(timeoutSec: 12);

      status.value = status.value.copyWith(
        running: true,
        usingFallback: false,
        engineName: status.value.engineName.contains('Fallback')
            ? 'Stockfish 19'
            : status.value.engineName,
        clearError: true,
      );
      return true;
    } catch (e) {
      await _refreshInfo();
      status.value = status.value.copyWith(
        running: false,
        usingFallback: true,
        engineName: 'Fallback Engine (Dart)',
        lastError: status.value.lastError ?? e.toString(),
      );
      return false;
    }
  }

  Future<void> configure({int? threads, int? hashMb}) async {
    await _ensureInitialized();
    if (threads != null) _threads = threads.clamp(1, 4);
    if (hashMb != null) _hashMb = hashMb.clamp(16, 128);
    status.value = status.value.copyWith(threads: _threads, hashMb: _hashMb);
    if (!status.value.running || status.value.usingFallback) return;
    await _runExclusive(() async {
      await _stopSearchInternal();
      await _send('setoption name Threads value $_threads');
      await _send('setoption name Hash value $_hashMb');
      await _waitReady();
    });
  }

  Future<void> newGame({bool chess960 = false}) async {
    await _ensureInitialized();
    _chess960Mode = chess960;
    if (!status.value.running || status.value.usingFallback) {
      if (status.value.nativeAvailable) {
        await _startAndHandshake();
      }
      if (!status.value.running || status.value.usingFallback) return;
    }
    await _runExclusive(() async {
      await _stopSearchInternal();
      await _send('setoption name UCI_Chess960 value $_chess960Mode');
      await _send('ucinewgame');
      await _waitReady();
    });
  }

  Future<void> stopSearch() async {
    _cancelRequested = true;
    _liveCallback = null;
    if (status.value.running && !status.value.usingFallback) {
      await _send('stop');
    }
  }

  Future<EngineEvaluation> evaluatePosition({
    required String fen,
    bool chess960 = false,
    int multiPv = 3,
    int movetimeMs = 900,
    int? maxDepth,
    void Function(EngineEvaluation eval)? onUpdate,
  }) {
    final completer = Completer<EngineEvaluation>();
    _queue = _queue.then((_) async {
      try {
        await _ensureInitialized();
        final res = await _evaluateInternal(
          fen: fen,
          chess960: chess960,
          multiPv: multiPv,
          movetimeMs: movetimeMs,
          maxDepth: maxDepth,
          onUpdate: onUpdate,
        );
        completer.complete(res);
      } catch (e) {
        completer.completeError(e);
      }
    });
    return completer.future;
  }

  Future<({String bestMoveUci, EngineEvaluation evaluation})> findBestMove({
    required String fen,
    bool chess960 = false,
    required int? targetElo,
    int movetimeMs = 700,
  }) {
    final completer = Completer<({String bestMoveUci, EngineEvaluation evaluation})>();
    _queue = _queue.then((_) async {
      try {
        await _ensureInitialized();
        final res = await _findBestMoveInternal(
          fen: fen,
          chess960: chess960,
          targetElo: targetElo,
          movetimeMs: movetimeMs,
        );
        completer.complete(res);
      } catch (e) {
        completer.completeError(e);
      }
    });
    return completer.future;
  }

  Future<bool> _ensureNativeReady() async {
    if (status.value.running && !status.value.usingFallback) return true;
    if (!status.value.nativeAvailable) return false;
    return _startAndHandshake();
  }

  Future<EngineEvaluation> _evaluateInternal({
    required String fen,
    required bool chess960,
    required int multiPv,
    required int movetimeMs,
    int? maxDepth,
    void Function(EngineEvaluation eval)? onUpdate,
  }) async {
    final validationErr = ChessPosition.validateFen(fen, chess960: chess960);
    if (validationErr != null) {
      throw FormatException('Blocked invalid FEN before Stockfish 19: $validationErr');
    }
    final pos = ChessPosition.fromFen(fen, chess960: chess960);

    final ready = await _ensureNativeReady();
    if (!ready) {
      return _fallbackEvaluate(pos, multiPv: multiPv, depth: maxDepth ?? 3);
    }

    await _stopSearchInternal();
    _cancelRequested = false;
    _busy = true;
    _currentFen = pos.fen;
    _currentTurn = pos.turn;
    _currentLines.clear();
    _currentDepth = 0;
    _currentNodes = 0;
    _currentNps = 0;
    _liveCallback = onUpdate;

    if (_chess960Mode != pos.chess960) {
      _chess960Mode = pos.chess960;
      await _send('setoption name UCI_Chess960 value $_chess960Mode');
    }
    if (_multiPv != multiPv) {
      _multiPv = multiPv.clamp(1, 5);
      await _send('setoption name MultiPV value $_multiPv');
    }
    await _send('setoption name UCI_LimitStrength value false');
    await _send('setoption name Skill Level value 20');
    await _waitReady();

    final okPos = await _send('position fen ${pos.fen}');
    if (!okPos) {
      _busy = false;
      return _fallbackEvaluate(pos, multiPv: multiPv, depth: maxDepth ?? 3);
    }
    _bestMoveCompleter = Completer<String?>();
    if (maxDepth != null) {
      await _send('go depth $maxDepth movetime $movetimeMs');
    } else {
      await _send('go movetime $movetimeMs');
    }

    final bestMove = await _bestMoveCompleter!.future
        .timeout(Duration(milliseconds: movetimeMs + 5000), onTimeout: () {
      _send('stop');
      return null;
    });

    _busy = false;
    _liveCallback = null;

    final sortedLines = _sortedLines();
    if (sortedLines.isEmpty && bestMove != null && bestMove != '(none)') {
      sortedLines.add(PvLine(
        multiPv: 1,
        depth: _currentDepth,
        scoreCp: 0,
        pvUci: [bestMove],
      ));
    }

    return EngineEvaluation(
      fen: pos.fen,
      lines: sortedLines,
      depth: _currentDepth,
      nodes: _currentNodes,
      nps: _currentNps,
      isFinal: true,
      engineName: status.value.engineName,
    );
  }

  Future<({String bestMoveUci, EngineEvaluation evaluation})>
      _findBestMoveInternal({
    required String fen,
    required bool chess960,
    required int? targetElo,
    required int movetimeMs,
  }) async {
    final validationErr = ChessPosition.validateFen(fen, chess960: chess960);
    if (validationErr != null) {
      throw FormatException('Blocked invalid FEN before Stockfish 19: $validationErr');
    }
    final pos = ChessPosition.fromFen(fen, chess960: chess960);
    final legal = pos.generateLegalMoves();
    if (legal.isEmpty) {
      return (
        bestMoveUci: '',
        evaluation: EngineEvaluation(
          fen: pos.fen,
          lines: const [],
          depth: 0,
          isFinal: true,
          engineName: status.value.engineName,
        ),
      );
    }

    if (targetElo != null && targetElo < 1320) {
      final ev = await _evaluateInternal(
        fen: pos.fen,
        chess960: pos.chess960,
        multiPv: 3,
        movetimeMs: min(450, movetimeMs),
        maxDepth: targetElo < 700 ? 4 : 6,
      );
      if (targetElo <= 550 && legal.length > 1 && _rng.nextDouble() < 0.55) {
        final picked = legal[_rng.nextInt(legal.length)].toUci(chess960: pos.chess960);
        return (bestMoveUci: picked, evaluation: ev);
      } else if (targetElo <= 950 && ev.lines.length >= 2) {
        final roll = _rng.nextDouble();
        if (roll < 0.35 && ev.lines.length >= 3) {
          return (bestMoveUci: ev.lines[2].bestMoveUci, evaluation: ev);
        }
        if (roll < 0.65) {
          return (bestMoveUci: ev.lines[1].bestMoveUci, evaluation: ev);
        }
      } else if (ev.lines.length >= 2 && _rng.nextDouble() < 0.32) {
        return (bestMoveUci: ev.lines[1].bestMoveUci, evaluation: ev);
      }
      final fallbackBest = ev.bestMoveUci.isNotEmpty
          ? ev.bestMoveUci
          : legal.first.toUci(chess960: pos.chess960);
      return (bestMoveUci: fallbackBest, evaluation: ev);
    }

    final ready = await _ensureNativeReady();
    if (!ready) {
      final depth = (targetElo == null || targetElo >= 2400) ? 3 : 2;
      final ev = await _fallbackEvaluate(pos, multiPv: 3, depth: depth);
      return (
        bestMoveUci: ev.bestMoveUci.isNotEmpty
            ? ev.bestMoveUci
            : legal.first.toUci(chess960: pos.chess960),
        evaluation: ev,
      );
    }

    await _stopSearchInternal();
    _cancelRequested = false;
    _busy = true;
    _currentFen = pos.fen;
    _currentTurn = pos.turn;
    _currentLines.clear();
    _currentDepth = 0;
    _currentNodes = 0;
    _currentNps = 0;

    if (_chess960Mode != pos.chess960) {
      _chess960Mode = pos.chess960;
      await _send('setoption name UCI_Chess960 value $_chess960Mode');
    }
    if (_multiPv != 1) {
      _multiPv = 1;
      await _send('setoption name MultiPV value 1');
    }

    if (targetElo == null) {
      await _send('setoption name UCI_LimitStrength value false');
      await _send('setoption name Skill Level value 20');
    } else {
      final clamped = targetElo.clamp(1320, 3190);
      await _send('setoption name UCI_LimitStrength value true');
      await _send('setoption name UCI_Elo value $clamped');
    }
    await _waitReady();

    await _send('position fen ${pos.fen}');
    _bestMoveCompleter = Completer<String?>();
    await _send('go movetime $movetimeMs');

    final bestMove = await _bestMoveCompleter!.future
        .timeout(Duration(milliseconds: movetimeMs + 5000), onTimeout: () {
      _send('stop');
      return null;
    });
    _busy = false;

    final sortedLines = _sortedLines();
    final chosen = (bestMove != null && bestMove != '(none)')
        ? bestMove
        : (sortedLines.isNotEmpty
            ? sortedLines.first.bestMoveUci
            : legal.first.toUci(chess960: pos.chess960));

    return (
      bestMoveUci: chosen,
      evaluation: EngineEvaluation(
        fen: pos.fen,
        lines: sortedLines,
        depth: _currentDepth,
        nodes: _currentNodes,
        nps: _currentNps,
        isFinal: true,
        engineName: status.value.engineName,
      ),
    );
  }

  Future<EngineEvaluation> _fallbackEvaluate(
    ChessPosition pos, {
    required int multiPv,
    required int depth,
  }) async {
    final top = await compute(_runFallbackIsolate, (
      fen: pos.fen,
      chess960: pos.chess960,
      multiPv: multiPv,
      depth: depth,
    ));
    final lines = <PvLine>[];
    for (var i = 0; i < top.length; i++) {
      lines.add(PvLine(
        multiPv: i + 1,
        depth: depth,
        scoreCp: top[i].scoreCp,
        pvUci: top[i].pv,
      ));
    }
    return EngineEvaluation(
      fen: pos.fen,
      lines: lines,
      depth: depth,
      isFinal: true,
      engineName: 'Fallback Engine (Dart)',
    );
  }

  Future<void> _runExclusive(Future<void> Function() task) {
    final completer = Completer<void>();
    _queue = _queue.then((_) async {
      try {
        await task();
      } finally {
        completer.complete();
      }
    });
    return completer.future;
  }

  Future<void> _stopSearchInternal() async {
    if (_busy) {
      await _send('stop');
      await Future.delayed(const Duration(milliseconds: 30));
      _busy = false;
    }
  }

  Future<void> _waitReady({int timeoutSec = 8}) async {
    _readyOkCompleter = Completer<void>();
    await _send('isready');
    await _readyOkCompleter!.future.timeout(
      Duration(seconds: timeoutSec),
      onTimeout: () {},
    );
  }

  Future<bool> _send(String cmd) async {
    try {
      final ok = await _channel.invokeMethod<bool>('sfSend', {'command': cmd});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  void _handleEvent(dynamic raw) {
    if (raw is! Map) return;
    final type = raw['type']?.toString();
    final data = raw['data']?.toString() ?? '';

    if (type == 'state') {
      if (data.startsWith('exited:') ||
          data.startsWith('critical_error:') ||
          data.startsWith('error:')) {
        status.value = status.value.copyWith(
          running: false,
          lastError: data,
        );
        if (_uciOkCompleter != null && !_uciOkCompleter!.isCompleted) {
          _uciOkCompleter!.completeError(data);
        }
        if (_bestMoveCompleter != null && !_bestMoveCompleter!.isCompleted) {
          _bestMoveCompleter!.complete(null);
        }
        if (_readyOkCompleter != null && !_readyOkCompleter!.isCompleted) {
          _readyOkCompleter!.complete();
        }
      }
      return;
    }

    if (type != 'line' || data.isEmpty) return;

    if (data.startsWith('id name ')) {
      final name = data.substring(8).trim();
      if (name.isNotEmpty) {
        status.value = status.value.copyWith(engineName: name);
      }
      return;
    }

    if (data == 'uciok') {
      if (_uciOkCompleter != null && !_uciOkCompleter!.isCompleted) {
        _uciOkCompleter!.complete();
      }
      return;
    }

    if (data == 'readyok') {
      if (_readyOkCompleter != null && !_readyOkCompleter!.isCompleted) {
        _readyOkCompleter!.complete();
      }
      return;
    }

    if (data.startsWith('info ')) {
      _parseInfoLine(data);
      return;
    }

    if (data.startsWith('bestmove ')) {
      final parts = data.split(RegExp(r'\s+'));
      final mv = parts.length >= 2 ? parts[1] : null;
      if (_bestMoveCompleter != null && !_bestMoveCompleter!.isCompleted) {
        _bestMoveCompleter!.complete(mv);
      }
    }
  }

  void _parseInfoLine(String line) {
    if (line.contains(' currmove ') || line.startsWith('info string')) return;
    final tokens = line.split(RegExp(r'\s+'));

    int? depth;
    int multiPv = 1;
    int? scoreCp;
    int? mateIn;
    int? wdlW, wdlD, wdlL;
    int nodes = _currentNodes;
    int nps = _currentNps;
    List<String>? pv;

    for (var i = 1; i < tokens.length; i++) {
      switch (tokens[i]) {
        case 'depth':
          if (i + 1 < tokens.length) depth = int.tryParse(tokens[++i]);
        case 'multipv':
          if (i + 1 < tokens.length) {
            multiPv = int.tryParse(tokens[++i]) ?? 1;
          }
        case 'nodes':
          if (i + 1 < tokens.length) nodes = int.tryParse(tokens[++i]) ?? nodes;
        case 'nps':
          if (i + 1 < tokens.length) nps = int.tryParse(tokens[++i]) ?? nps;
        case 'score':
          if (i + 2 < tokens.length) {
            final kind = tokens[++i];
            final val = int.tryParse(tokens[++i]);
            if (val != null) {
              final signed = _currentTurn == Side.white ? val : -val;
              if (kind == 'cp') {
                scoreCp = signed;
              } else if (kind == 'mate') {
                mateIn = signed;
              }
            }
          }
        case 'wdl':
          if (i + 3 < tokens.length) {
            final w = int.tryParse(tokens[++i]);
            final d = int.tryParse(tokens[++i]);
            final l = int.tryParse(tokens[++i]);
            if (w != null && d != null && l != null) {
              if (_currentTurn == Side.white) {
                wdlW = w;
                wdlD = d;
                wdlL = l;
              } else {
                wdlW = l;
                wdlD = d;
                wdlL = w;
              }
            }
          }
        case 'pv':
          pv = tokens.sublist(i + 1);
          i = tokens.length;
      }
    }

    if (depth == null || (scoreCp == null && mateIn == null) || pv == null || pv.isEmpty) {
      return;
    }

    if (depth > _currentDepth) _currentDepth = depth;
    _currentNodes = nodes;
    _currentNps = nps;

    _currentLines[multiPv] = PvLine(
      multiPv: multiPv,
      depth: depth,
      scoreCp: scoreCp,
      mateIn: mateIn,
      pvUci: pv,
      wdlWin: wdlW,
      wdlDraw: wdlD,
      wdlLoss: wdlL,
      nodes: nodes,
      nps: nps,
    );

    if (!_cancelRequested && _liveCallback != null) {
      _liveCallback!(EngineEvaluation(
        fen: _currentFen,
        lines: _sortedLines(),
        depth: _currentDepth,
        nodes: _currentNodes,
        nps: _currentNps,
        isFinal: false,
        engineName: status.value.engineName,
      ));
    }
  }

  List<PvLine> _sortedLines() {
    final keys = _currentLines.keys.toList()..sort();
    return keys.map((k) => _currentLines[k]!).toList();
  }

  Future<void> dispose() async {
    await _streamSub?.cancel();
    if (status.value.running) {
      await _channel.invokeMethod('sfStop');
    }
  }
}

List<({String uci, int scoreCp, List<String> pv})> _runFallbackIsolate(
  ({String fen, bool chess960, int multiPv, int depth}) req,
) {
  final pos = ChessPosition.fromFen(req.fen, chess960: req.chess960);
  final raw = LocalFallbackEngine.analyzeTopMoves(
    pos,
    depth: req.depth,
    multiPv: req.multiPv,
  );
  return raw
      .map((e) => (
            uci: e.move.toUci(chess960: pos.chess960),
            scoreCp: e.scoreCp,
            pv: e.pv,
          ))
      .toList();
}
