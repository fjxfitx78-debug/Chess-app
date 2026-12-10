import 'dart:convert';
import 'dart:ui' show FontFeature;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/hybrid_orchestrator.dart';

class StudioHome extends StatefulWidget {
  const StudioHome({super.key, required this.preferences});
  final SharedPreferences preferences;

  @override
  State<StudioHome> createState() => _StudioHomeState();
}

class _StudioHomeState extends State<StudioHome> {
  Position position = Chess.initial;
  final List<Position> timeline = [Chess.initial];
  final List<Move> playedMoves = [];
  final List<String> sanMoves = [];
  late ChessboardController boardController;
  int tab = 0;
  bool busy = false;
  String engineStatus = 'Stockfish ready to initialize';
  List<HybridCandidate> candidates = [];
  String? engineError;

  @override
  void initState() {
    super.initState();
    boardController = ChessboardController(game: _gameData());
  }

  GameData _gameData() {
    final legal = <Square, Set<Square>>{};
    for (final entry in position.legalMoves.entries) {
      final destinations = entry.value.squares.toSet();
      if (destinations.isEmpty) continue;
      if (entry.key == position.board.kingOf(position.turn) && entry.key.value % 8 == 4) {
        if (destinations.contains(Square.a1)) destinations.add(Square.c1);
        if (destinations.contains(Square.h1)) destinations.add(Square.g1);
        if (destinations.contains(Square.a8)) destinations.add(Square.c8);
        if (destinations.contains(Square.h8)) destinations.add(Square.g8);
      }
      legal[entry.key] = destinations;
    }
    return GameData(
      fen: position.fen,
      playerSide: PlayerSide.both,
      sideToMove: position.turn,
      validMoves: legal,
      lastMove: playedMoves.isEmpty ? null : playedMoves.last,
      kingSquareInCheck: position.isCheck ? position.board.kingOf(position.turn) : null,
    );
  }

  void _playMove(Move move, {bool? viaDragAndDrop}) {
    if (!position.isLegal(move)) return;
    final (next, san) = position.makeSan(move);
    setState(() {
      position = next;
      timeline.add(next);
      playedMoves.add(move);
      sanMoves.add(san);
      candidates = [];
    });
    boardController.updatePosition(_gameData());
    _persistPosition();
  }

  void _undo() {
    if (timeline.length < 2) return;
    setState(() {
      timeline.removeLast();
      if (playedMoves.isNotEmpty) playedMoves.removeLast();
      if (sanMoves.isNotEmpty) sanMoves.removeLast();
      position = timeline.last;
      candidates = [];
    });
    boardController.updatePosition(_gameData(), animate: false, resetPremove: true);
  }

  void _reset() {
    setState(() {
      position = Chess.initial;
      timeline..clear()..add(Chess.initial);
      playedMoves.clear();
      sanMoves.clear();
      candidates = [];
      engineError = null;
    });
    boardController.updatePosition(_gameData(), animate: false, resetPremove: true);
  }

  Future<void> _persistPosition() async {
    final games = widget.preferences.getStringList('ashlok_saved_games') ?? [];
    final record = jsonEncode({
      'fen': position.fen,
      'moves': sanMoves,
      'savedAt': DateTime.now().toIso8601String(),
    });
    await widget.preferences.setStringList('ashlok_saved_games', [record, ...games].take(100).toList());
  }

  Future<void> _analyse() async {
    setState(() {
      busy = true;
      engineStatus = 'Starting native Stockfish analysis…';
      engineError = null;
    });
    final orchestrator = HybridOrchestrator.stockfishOnly();
    try {
      final result = await orchestrator.analyse(
        position,
        timeLimit: const Duration(milliseconds: 900),
        multipv: 4,
      );
      if (!mounted) return;
      setState(() {
        candidates = result.candidates;
        engineStatus = result.message;
        if (candidates.isEmpty) engineError = 'No legal candidate returned. Check engine setup.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        engineError = error.toString();
        engineStatus = 'Analysis unavailable';
      });
    } finally {
      await orchestrator.dispose();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _loadFen() async {
    final controller = TextEditingController(text: position.fen);
    final fen = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Load FEN position'),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Paste a complete FEN string'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Load')),
        ],
      ),
    );
    if (fen == null || fen.isEmpty || !mounted) return;
    try {
      final next = Chess.fromSetup(Setup.parseFen(fen));
      setState(() {
        position = next;
        timeline..clear()..add(next);
        playedMoves.clear();
        sanMoves.clear();
        candidates.clear();
        engineError = null;
        tab = 0;
      });
      boardController.updatePosition(_gameData(), animate: false, resetPremove: true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Invalid FEN: $error')));
    }
  }

  @override
  void dispose() {
    boardController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_analysisPage(), _trainingPage(), _libraryPage(), _profilePage()];
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.sports_esports_rounded, color: StudioColors.gold),
          SizedBox(width: 10),
          Text('ASHLOK CHESS LAB', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
        ]),
        actions: [
          IconButton(onPressed: _loadFen, icon: const Icon(Icons.input_rounded), tooltip: 'Load FEN'),
          IconButton(onPressed: _reset, icon: const Icon(Icons.restart_alt_rounded), tooltip: 'New game'),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        backgroundColor: const Color(0xFF171B17),
        indicatorColor: StudioColors.gold.withValues(alpha: .16),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.analytics_outlined), selectedIcon: Icon(Icons.analytics), label: 'Analyze'),
          NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school), label: 'Train'),
          NavigationDestination(icon: Icon(Icons.library_books_outlined), selectedIcon: Icon(Icons.library_books), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _analysisPage() => LayoutBuilder(builder: (context, constraints) {
        final boardSize = (constraints.maxWidth - 24).clamp(260.0, 620.0);
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          children: [
            Row(children: [
              const Expanded(child: Text('ANALYSIS BOARD', style: TextStyle(color: StudioColors.muted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.6))),
              _pill('LOCAL-FIRST'),
            ]),
            const SizedBox(height: 12),
            Center(
              child: SizedBox(
                width: boardSize,
                height: boardSize,
                child: Chessboard(controller: boardController, size: boardSize, orientation: Side.white, onMove: _playMove),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _statCard('POSITION', position.isCheckmate ? 'Checkmate' : position.isCheck ? 'Check' : 'Active')),
              const SizedBox(width: 8),
              Expanded(child: _statCard('PLY', '${sanMoves.length}')),
              const SizedBox(width: 8),
              Expanded(child: _statCard('TURN', position.turn == Side.white ? 'White' : 'Black')),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: timeline.length > 1 ? _undo : null, icon: const Icon(Icons.undo), label: const Text('Undo'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: _reset, icon: const Icon(Icons.restart_alt), label: const Text('Reset'))),
              const SizedBox(width: 8),
              Expanded(child: FilledButton.icon(
                onPressed: busy ? null : _analyse,
                icon: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.bolt),
                label: const Text('Analyze'),
              )),
            ]),
            const SizedBox(height: 18),
            _enginePanel(),
            const SizedBox(height: 14),
            _movesPanel(),
          ],
        );
      });

  Widget _enginePanel() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Expanded(child: Text('HYBRID INTELLIGENCE', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1))), _pill('STOCKFISH')]),
            const SizedBox(height: 8),
            const Text('Parallel candidates → legality filter → candidate pool → Stockfish root-move verification', style: TextStyle(color: StudioColors.muted, fontSize: 12, height: 1.4)),
            const SizedBox(height: 10),
            Text(engineStatus, style: const TextStyle(fontSize: 12, color: StudioColors.gold)),
            if (engineError != null) ...[
              const SizedBox(height: 8),
              Text(engineError!, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
            ],
            if (candidates.isNotEmpty) ...[
              const Divider(height: 22),
              for (var i = 0; i < candidates.length && i < 5; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    SizedBox(width: 22, child: Text('${i + 1}.', style: const TextStyle(color: StudioColors.muted))),
                    Expanded(child: Text(candidates[i].san, style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text(candidates[i].scoreCp == null ? '—' : (candidates[i].scoreCp! / 100).toStringAsFixed(2),
                      style: const TextStyle(color: StudioColors.gold, fontFeatures: [FontFeature.tabularFigures()])),
                    const SizedBox(width: 8),
                    Text(candidates[i].sources.join(' · '), style: const TextStyle(color: StudioColors.muted, fontSize: 10)),
                  ]),
                ),
            ],
          ]),
        ),
      );

  Widget _movesPanel() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('MOVE HISTORY', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
            const SizedBox(height: 8),
            if (sanMoves.isEmpty)
              const Text('Your moves will appear here.', style: TextStyle(color: StudioColors.muted, fontSize: 12))
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [for (var i = 0; i < sanMoves.length; i++) Text('${i ~/ 2 + 1}${i.isEven ? '.' : '...'} ${sanMoves[i]}', style: const TextStyle(fontSize: 12))],
              ),
          ]),
        ),
      );

  Widget _trainingPage() => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('TRAINING STUDIO', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('A repeatable improvement loop built around your own games and mistakes.', style: TextStyle(color: StudioColors.muted)),
        const SizedBox(height: 18),
        _featureCard(Icons.extension_rounded, 'Puzzle trainer', 'Spaced repetition, themes, streaks and mistake-based puzzles.', 'NEXT MODULE'),
        _featureCard(Icons.menu_book_rounded, 'Opening lab', 'Repertoire explorer, move-order trainer and position memory.', 'NEXT MODULE'),
        _featureCard(Icons.school_rounded, 'Game review', 'Blunder patterns, accuracy trends and actionable lessons.', 'NEXT MODULE'),
      ]);

  Widget _libraryPage() {
    final games = widget.preferences.getStringList('ashlok_saved_games') ?? [];
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('YOUR LIBRARY', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Saved positions stay on this device.', style: TextStyle(color: StudioColors.muted)),
      const SizedBox(height: 16),
      if (games.isEmpty)
        const Text('No saved positions yet. Play a few moves to start your library.', style: TextStyle(color: StudioColors.muted))
      else
        for (final game in games.take(30)) _gameTile(game),
    ]);
  }

  Widget _gameTile(String raw) {
    try {
      final item = jsonDecode(raw) as Map<String, dynamic>;
      return Card(child: ListTile(
        leading: const Icon(Icons.sports_esports_outlined, color: StudioColors.gold),
        title: Text('${(item['moves'] as List).length} plies • ${(item['fen'] as String).substring(0, 18)}…'),
        subtitle: Text('${item['savedAt']}'),
        onTap: () {
          final next = Chess.fromSetup(Setup.parseFen(item['fen'] as String));
          setState(() {
            position = next;
            timeline..clear()..add(next);
            playedMoves.clear();
            sanMoves.clear();
            candidates.clear();
            tab = 0;
          });
          boardController.updatePosition(_gameData(), animate: false, resetPremove: true);
        },
      ));
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  Widget _profilePage() => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('PLAYER PROFILE', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('A private chess workspace. No account is required for local analysis.', style: TextStyle(color: StudioColors.muted)),
        const SizedBox(height: 18),
        _featureCard(Icons.storage_rounded, 'Local-first storage', 'Your saved positions stay on this device.', 'ENABLED'),
        _featureCard(Icons.memory_rounded, 'Engine stack', 'Stockfish primary; secondary and neural adapters are pluggable.', 'CONFIGURABLE'),
        _featureCard(Icons.info_outline, 'About', 'Independent open-source project. Not affiliated with Lichess.', 'GPL-3.0+'),
      ]);

  Widget _featureCard(IconData icon, String title, String detail, String status) => Card(
        child: ListTile(
          leading: Icon(icon, color: StudioColors.gold),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text(detail, style: const TextStyle(color: StudioColors.muted, fontSize: 12))),
          trailing: Text(status, style: const TextStyle(color: StudioColors.gold, fontSize: 9, fontWeight: FontWeight.w800)),
        ),
      );

  Widget _statCard(String label, String value) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: StudioColors.muted, fontSize: 9, letterSpacing: 1)),
            const SizedBox(height: 5),
            Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  Widget _pill(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: StudioColors.gold.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: StudioColors.gold.withValues(alpha: .25)),
        ),
        child: Text(text, style: const TextStyle(color: StudioColors.gold, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: .6)),
      );
}

class StudioColors {
  static const gold = Color(0xFFE5B45B);
  static const muted = Color(0xFF9CA79D);
}
