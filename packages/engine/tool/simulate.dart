// Difficulty simulator. Plays many games with simple bots and prints how long
// runs last, how scores spread, and how often the player gets stuck.
//
//   cd packages/engine
//   dart run tool/simulate.dart            # 300 games per mode and bot
//   dart run tool/simulate.dart 1000       # more games
//
// Bots never see the RNG: they only choose among legal moves, like a player.
// "Seconds" assumes ~3 s per placement, the pace of a casual player.
import 'dart:math' as math;

import 'package:merge_blast_engine/engine.dart';

const _secondsPerMove = 3000;

typedef Bot = (int, int, int) Function(GameEngine e, GameState s, Rng r);

(int, int, int) randomBot(GameEngine e, GameState s, Rng r) {
  final moves = _moves(s);
  return moves[r.nextInt(moves.length)];
}

/// Greedy: points now, plus a little for keeping space open and few
/// isolated holes. Roughly a decent casual player.
(int, int, int) greedyBot(GameEngine e, GameState s, Rng r) {
  final moves = _moves(s);
  var best = moves.first;
  var bestScore = double.negativeInfinity;
  for (final m in moves) {
    final res = e.place(s, m.$1, m.$2, m.$3);
    final g = res.state.grid;
    var holes = 0;
    var empty = 0;
    for (var i = 0; i < Grid.cellCount; i++) {
      if (g.cells[i] != null) continue;
      empty++;
      final row = Grid.rowOf(i), col = Grid.colOf(i);
      var open = 0;
      for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
        final rr = row + dr, cc = col + dc;
        if (Grid.inBounds(rr, cc) && g.at(rr, cc) == null) open++;
      }
      if (open == 0) holes++;
    }
    final v = res.points + 0.6 * empty - 4.0 * holes + r.nextDouble() * 0.01;
    if (v > bestScore) {
      bestScore = v;
      best = m;
    }
  }
  return best;
}

List<(int, int, int)> _moves(GameState s) => [
      for (var t = 0; t < 3; t++)
        if (s.tray[t] != null)
          for (final (r, c) in s.grid.validPositions(s.tray[t]!.shape)) (t, r, c),
    ];

class _Stats {
  final scores = <int>[];
  final moves = <int>[];
  final tops = <int>[];
  int dealsEarly = 0, dealsEarlyAllFit = 0;
  int dealsCrowded = 0, dealsCrowdedSomeFit = 0;
}

void main(List<String> args) {
  final games = args.isNotEmpty ? int.parse(args.first) : 300;
  final engine = GameEngine();
  final bots = <String, Bot>{'random': randomBot, 'greedy': greedyBot};

  print('Merge Blast difficulty simulation: $games games per mode and bot\n');
  print('${'mode'.padRight(9)} ${'bot'.padRight(7)} '
      '${'median'.padLeft(7)} ${'p90'.padLeft(7)} ${'avgMoves'.padLeft(9)} '
      '${'avgMin'.padLeft(7)} ${'earlyFit%'.padLeft(10)} ${'crowdFit%'.padLeft(10)} topTile');

  for (final mode in GameMode.values) {
    for (final entry in bots.entries) {
      final st = _Stats();
      for (var g = 0; g < games; g++) {
        final rng = Rng(g * 7919 + 13);
        var s = engine.newGame(seed: g + 1, mode: mode);
        var guard = 0;
        while (!s.isGameOver && guard++ < 3000) {
          final m = entry.value(engine, s, rng);
          final res = engine.place(s, m.$1, m.$2, m.$3);
          s = engine.addPlayTime(res.state, _secondsPerMove);
          if (res.dealtNewTray) {
            final early = s.playTimeMs < engine.config.earlyGameSeconds * 1000 ||
                s.score < engine.config.earlyGameScore;
            final fits = [for (var i = 0; i < 3; i++) engine.pieceFits(s, i)];
            if (early) {
              st.dealsEarly++;
              if (fits.every((f) => f)) st.dealsEarlyAllFit++;
            }
            if (s.grid.fillRatio > engine.config.mercyFillThreshold) {
              st.dealsCrowded++;
              if (fits.any((f) => f)) st.dealsCrowdedSomeFit++;
            }
          }
        }
        st.scores.add(s.score);
        st.moves.add(s.placements);
        st.tops.add(s.topTile);
      }
      st.scores.sort();
      final median = st.scores[st.scores.length ~/ 2];
      final p90 = st.scores[(st.scores.length * 0.9).floor()];
      final avgMoves = st.moves.reduce((a, b) => a + b) / st.moves.length;
      final avgMin = avgMoves * _secondsPerMove / 60000;
      String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(0)}%';
      final topCounts = <int, int>{};
      for (final t in st.tops) {
        topCounts[t] = (topCounts[t] ?? 0) + 1;
      }
      final commonTop = mode == GameMode.classic
          ? (topCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key
          : 0;
      print('${mode.name.padRight(9)} ${entry.key.padRight(7)} '
          '${median.toString().padLeft(7)} ${p90.toString().padLeft(7)} '
          '${avgMoves.toStringAsFixed(1).padLeft(9)} ${avgMin.toStringAsFixed(1).padLeft(7)} '
          '${pct(st.dealsEarlyAllFit, st.dealsEarly).padLeft(10)} '
          '${pct(st.dealsCrowdedSomeFit, st.dealsCrowded).padLeft(10)} '
          '${mode == GameMode.classic ? commonTop : '-'}');
    }
  }
  print('\nearlyFit%: early-game deals where all 3 pieces fit.'
      '\ncrowdFit%: deals on a >${(engine.config.mercyFillThreshold * 100).round()}% full board where at least one piece fits.'
      '\ntopTile: most common top tile (Classic).');
  math.max(0, 0);
}
