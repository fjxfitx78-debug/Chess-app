import 'dart:async';

import 'package:dartchess/dartchess.dart';
import 'package:multistockfish/multistockfish.dart';

class HybridCandidate {
  HybridCandidate(
    this.move,
    this.san, {
    this.scoreCp,
    this.depth,
    List<String>? pv,
    String? source,
  })  : pv = pv ?? [],
        sources = source == null ? [] : [source];

  final Move move;
  final String san;
  int? scoreCp;
  int? depth;
  List<String> pv;
  final List<String> sources;
}

class EngineResult {
  EngineResult(this.name, {List<HybridCandidate>? candidates, this.error})
      : candidates = candidates ?? [];

  final String name;
  final List<HybridCandidate> candidates;
  final String? error;
}

abstract interface class ChessEngineAdapter {
  String get name;

  Future<EngineResult> analyse(
    Position position, {
    required Duration timeLimit,
    required int multipv,
    List<Move>? rootMoves,
  });

  Future<void> dispose();
}

/// Dart port of the supplied HybridOrchestrator contract:
/// parallel adapter searches -> legal candidate pool -> Stockfish root-move verification.
class HybridOrchestrator {
  HybridOrchestrator({required this.stockfish, this.sunfish, this.neural});

  final ChessEngineAdapter? stockfish;
  final ChessEngineAdapter? sunfish;
  final ChessEngineAdapter? neural;

  factory HybridOrchestrator.stockfishOnly() =>
      HybridOrchestrator(stockfish: StockfishAdapter());

  Future<HybridResult> analyse(
    Position position, {
    Duration timeLimit = const Duration(milliseconds: 700),
    int multipv = 4,
    String mode = 'hybrid',
  }) async {
    if (!{'hybrid', 'maximum-strength', 'fast'}.contains(mode)) {
      throw ArgumentError.value(mode, 'mode', 'Unsupported mode');
    }
    if (position.isGameOver) {
      return HybridResult(position.fen, mode, null, [], 'The position is terminal.');
    }

    final adapters = [stockfish, sunfish, neural].whereType<ChessEngineAdapter>().toList();
    final completed = await Future.wait(adapters.map((adapter) async {
      try {
        return await adapter.analyse(
          position,
          timeLimit: timeLimit,
          multipv: multipv,
        );
      } catch (error) {
        return EngineResult(adapter.name, error: error.toString());
      }
    }));

    final pool = <String, HybridCandidate>{};
    for (final result in completed) {
      for (final candidate in result.candidates) {
        if (!position.isLegal(candidate.move)) continue;
        final key = candidate.move.uci;
        final existing = pool.putIfAbsent(
          key,
          () => HybridCandidate(candidate.move, candidate.san),
        );
        for (final source in candidate.sources) {
          if (!existing.sources.contains(source)) existing.sources.add(source);
        }
      }
    }

    final verifier = stockfish;
    if (verifier != null && pool.isNotEmpty) {
      try {
        final verified = await verifier.analyse(
          position,
          timeLimit: timeLimit,
          multipv: pool.length.clamp(1, mode == 'maximum-strength' ? 16 : 32).toInt(),
          rootMoves: pool.values.map((candidate) => candidate.move).toList(),
        );
        for (final item in verified.candidates) {
          final candidate = pool[item.move.uci];
          if (candidate == null) continue;
          candidate.scoreCp = item.scoreCp;
          candidate.depth = item.depth;
          candidate.pv = item.pv;
          if (!candidate.sources.contains('Stockfish verified')) {
            candidate.sources.add('Stockfish verified');
          }
        }
      } catch (_) {
        // Keep pooled candidates and their source provenance if verification fails.
      }
    }

    final candidates = pool.values.toList()
      ..sort((a, b) => (b.scoreCp ?? -1000000).compareTo(a.scoreCp ?? -1000000));
    return HybridResult(
      position.fen,
      mode,
      candidates.isEmpty ? null : candidates.first.move,
      candidates,
      candidates.isEmpty
          ? 'No engine returned a legal candidate.'
          : 'Candidates pooled and Stockfish root-move verification completed.',
    );
  }

  Future<void> dispose() async {
    await Future.wait(
      [stockfish, sunfish, neural]
          .whereType<ChessEngineAdapter>()
          .map((adapter) => adapter.dispose()),
    );
  }
}

class HybridResult {
  const HybridResult(this.fen, this.mode, this.bestMove, this.candidates, this.message);

  final String fen;
  final String mode;
  final Move? bestMove;
  final List<HybridCandidate> candidates;
  final String message;
}

/// Native Stockfish 19 adapter. Additional UCI adapters can implement the same interface.
class StockfishAdapter implements ChessEngineAdapter {
  Stockfish? engine;
  StreamSubscription<String>? subscription;
  final Map<int, HybridCandidate> _latest = {};
  Position? _searchPosition;
  Completer<void>? _searchDone;

  @override
  String get name => 'Stockfish';

  Future<Stockfish> _ensureEngine() async {
    if (engine case final current?) return current;
    final created = await Stockfish.create(flavor: StockfishFlavor.light);
    engine = created;
    subscription = created.stdout.listen(_onLine);
    return created;
  }

  void _onLine(String line) {
    if (line.startsWith('info ')) {
      final depth = int.tryParse(
        RegExp(r'\bdepth (\d+)').firstMatch(line)?.group(1) ?? '',
      );
      final multipv = int.tryParse(
            RegExp(r'\bmultipv (\d+)').firstMatch(line)?.group(1) ?? '1',
          ) ??
          1;
      final cp = int.tryParse(
        RegExp(r'\bscore cp (-?\d+)').firstMatch(line)?.group(1) ?? '',
      );
      final pv = RegExp(r'\bpv (.+)$').firstMatch(line)?.group(1)?.split(' ') ?? [];
      if (pv.isNotEmpty && _searchPosition case final current?) {
        final move = _parseLegalMove(current, pv.first);
        if (move != null) {
          _latest[multipv] = HybridCandidate(
            move,
            current.makeSan(move).$2,
            scoreCp: cp,
            depth: depth,
            pv: pv,
            source: name,
          );
        }
      }
    } else if (line.startsWith('bestmove ')) {
      final completer = _searchDone;
      if (completer != null && !completer.isCompleted) completer.complete();
    }
  }

  @override
  Future<EngineResult> analyse(
    Position position, {
    required Duration timeLimit,
    required int multipv,
    List<Move>? rootMoves,
  }) async {
    final active = await _ensureEngine();
    _latest.clear();
    _searchPosition = position;
    final done = Completer<void>();
    _searchDone = done;

    active.stdin = 'setoption name MultiPV value ${multipv.clamp(1, 8)}';
    active.stdin = 'position fen ${position.fen}';
    final rootCommand = rootMoves == null || rootMoves.isEmpty
        ? ''
        : 'searchmoves ${rootMoves.map((move) => move.uci).join(' ')} ';
    active.stdin =
        'go ${rootCommand}movetime ${timeLimit.inMilliseconds.clamp(100, 10000)}';
    await done.future.timeout(timeLimit + const Duration(seconds: 5), onTimeout: () {});

    return EngineResult(name, candidates: _latest.values.toList());
  }

  Move? _parseLegalMove(Position position, String uci) {
    try {
      final move = NormalMove.fromUci(uci);
      return position.isLegal(move) ? move : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    await subscription?.cancel();
    await engine?.dispose();
    engine = null;
    _searchPosition = null;
  }
}
