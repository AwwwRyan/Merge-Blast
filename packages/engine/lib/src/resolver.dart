import 'grid.dart';
import 'mode.dart';

/// Something that happened while resolving a placement, in order. The UI
/// replays these for animation and never re-derives game logic.
sealed class ResolveEvent {
  const ResolveEvent();
}

/// Two equal cells merged: [from] emptied, [into] now holds [value].
class MergeEvent extends ResolveEvent {
  const MergeEvent({
    required this.from,
    required this.into,
    required this.value,
    required this.points,
    required this.chainIndex,
  });

  /// Grid index of the cell that disappeared.
  final int from;

  /// Grid index of the cell that holds the merged value.
  final int into;

  /// The new (doubled) value.
  final int value;

  /// Points awarded (equal to [value]).
  final int points;

  /// 0 for the first merge of this placement, 1 for the next, ...
  final int chainIndex;

  @override
  String toString() => 'Merge($from→$into = $value)';
}

/// Target modes: two neighbours made the target and both popped.
class PopEvent extends ResolveEvent {
  const PopEvent({
    required this.a,
    required this.b,
    required this.valueA,
    required this.valueB,
    required this.points,
    required this.chainIndex,
  });

  /// Grid index of the most recent cell of the pair (the anchor).
  final int a;

  /// Grid index of its partner.
  final int b;
  final int valueA;
  final int valueB;
  final int points;
  final int chainIndex;

  @override
  String toString() => 'Pop($a:$valueA, $b:$valueB +$points)';
}

/// Full rows/columns cleared together.
class ClearEvent extends ResolveEvent {
  const ClearEvent({
    required this.rows,
    required this.cols,
    required this.clearedCells,
    required this.points,
    required this.multiplier,
  });

  final List<int> rows;
  final List<int> cols;

  /// Grid index → value of every cell removed (each listed once, even where a
  /// row and column cross). Useful for particles.
  final Map<int, int> clearedCells;

  final int points;
  final int multiplier;

  int get lineCount => rows.length + cols.length;

  @override
  String toString() => 'Clear(rows: $rows, cols: $cols, +$points ×$multiplier)';
}

class ResolveOutcome {
  const ResolveOutcome({
    required this.grid,
    required this.nextStamp,
    required this.events,
    required this.mergePoints,
    required this.clearPoints,
    required this.linesCleared,
    required this.highestValue,
  });

  final Grid grid;
  final int nextStamp;
  final List<ResolveEvent> events;
  final int mergePoints;
  final int clearPoints;
  final int linesCleared;

  /// Highest value that existed at any moment during resolution (including
  /// merged tiles that were later cleared).
  final int highestValue;

  int get totalPoints => mergePoints + clearPoints;
  List<MergeEvent> get merges => events.whereType<MergeEvent>().toList();
  List<PopEvent> get pops => events.whereType<PopEvent>().toList();

  /// Merges (classic) or pops (target modes).
  int get combineCount => events.where((e) => e is MergeEvent || e is PopEvent).length;
  List<ClearEvent> get clears => events.whereType<ClearEvent>().toList();
}

/// Resolves a board after a placement:
///
/// 1. Combines: repeatedly take the most recent cell (highest stamp, ties
///    broken by higher index) that has an orthogonal neighbour it combines
///    with (neighbour order: up, right, down, left).
///    - [DoublingRule]: equal neighbours merge into the recent cell, which
///      doubles and gets a fresh stamp; this chains (2+2→4, then 4+4→8 ...).
///    - [TargetRule]: neighbours that make the target pop; both empty. Each
///      further pop in the same placement scores more.
/// 2. Line clears: all full rows and columns clear at once.
/// 3. Repeat until nothing changes.
abstract final class Resolver {
  static const _dirs = [(-1, 0), (0, 1), (1, 0), (0, -1)];

  static ResolveOutcome resolve(
    Grid grid, {
    required int nextStamp,
    required int clearMultiplier,
    required int pointsPerLine,
    MergeRule rule = const DoublingRule(),
    int pointsPerPop = 30,
  }) {
    final cells = grid.toMutableList();
    final events = <ResolveEvent>[];
    var stamp = nextStamp;
    var mergePoints = 0, clearPoints = 0, lines = 0, chain = 0;
    var highest = grid.maxValue;

    while (true) {
      // 1. Merges until none remain.
      while (true) {
        final pair = _findPair(cells, rule);
        if (pair == null) break;
        final (into, from) = pair;
        switch (rule) {
          case DoublingRule():
            final value = cells[into]!.value * 2;
            cells[into] = Cell(value, stamp++);
            cells[from] = null;
            mergePoints += value;
            if (value > highest) highest = value;
            events.add(MergeEvent(
              from: from,
              into: into,
              value: value,
              points: value,
              chainIndex: chain++,
            ));
          case TargetRule():
            final points = pointsPerPop * (chain + 1);
            events.add(PopEvent(
              a: into,
              b: from,
              valueA: cells[into]!.value,
              valueB: cells[from]!.value,
              points: points,
              chainIndex: chain++,
            ));
            cells[into] = null;
            cells[from] = null;
            mergePoints += points;
        }
      }

      // 2. Line clears (simultaneous).
      final g = Grid.fromCells(cells);
      final rows = g.fullRows(), cols = g.fullCols();
      if (rows.isEmpty && cols.isEmpty) break;

      final cleared = <int, int>{};
      for (final r in rows) {
        for (var c = 0; c < Grid.size; c++) {
          final i = Grid.index(r, c);
          cleared[i] = cells[i]!.value;
        }
      }
      for (final c in cols) {
        for (var r = 0; r < Grid.size; r++) {
          final i = Grid.index(r, c);
          cleared[i] = cells[i]!.value;
        }
      }
      for (final i in cleared.keys) {
        cells[i] = null;
      }
      final n = rows.length + cols.length;
      final points = pointsPerLine * n * clearMultiplier;
      lines += n;
      clearPoints += points;
      events.add(ClearEvent(
        rows: rows,
        cols: cols,
        clearedCells: Map.unmodifiable(cleared),
        points: points,
        multiplier: clearMultiplier,
      ));
      // 3. Loop: clearing can't create new equal neighbours today, but keep
      // the loop so the rules stay correct if that ever changes.
    }

    return ResolveOutcome(
      grid: Grid.fromCells(cells),
      nextStamp: stamp,
      events: List.unmodifiable(events),
      mergePoints: mergePoints,
      clearPoints: clearPoints,
      linesCleared: lines,
      highestValue: highest,
    );
  }

  static bool _combines(MergeRule rule, int a, int b) => switch (rule) {
        DoublingRule() => a == b,
        TargetRule() => rule.matches(a, b),
      };

  /// Returns (anchor, partner) or null. The anchor is the highest-ranked cell
  /// (stamp, then index) that combines with a neighbour; since combining is
  /// symmetric, any such neighbour of the anchor necessarily ranks lower.
  static (int, int)? _findPair(List<Cell?> cells, MergeRule rule) {
    int? bestAnchor;
    int? bestPartner;
    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      if (cell == null) continue;
      if (bestAnchor != null) {
        final b = cells[bestAnchor]!;
        // Iterating by index ascending, so equal stamps favour later index.
        if (cell.stamp < b.stamp) continue;
      }
      final r = Grid.rowOf(i), c = Grid.colOf(i);
      for (final (dr, dc) in _dirs) {
        final nr = r + dr, nc = c + dc;
        if (!Grid.inBounds(nr, nc)) continue;
        final j = Grid.index(nr, nc);
        final n = cells[j];
        if (n != null && _combines(rule, cell.value, n.value)) {
          bestAnchor = i;
          bestPartner = j;
          break;
        }
      }
    }
    if (bestAnchor == null) return null;
    return (bestAnchor, bestPartner!);
  }
}
