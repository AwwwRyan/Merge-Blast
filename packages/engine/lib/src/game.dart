import 'config/difficulty_config.dart';
import 'director.dart';
import 'game_state.dart';
import 'grid.dart';
import 'mode.dart';
import 'piece.dart';
import 'resolver.dart';
import 'rng.dart';

/// Result of [GameEngine.place].
class PlacementResult {
  const PlacementResult({
    required this.state,
    required this.placedIndices,
    required this.events,
    required this.points,
    required this.linesCleared,
    required this.comboMultiplier,
    required this.dealtNewTray,
    required this.newTopTile,
    this.newTarget = false,
  });

  final GameState state;

  /// Grid indices the piece landed on, in piece cell order.
  final List<int> placedIndices;
  final List<ResolveEvent> events;
  final int points;
  final int linesCleared;

  /// Multiplier used for line clears in this placement (0 if none cleared).
  final int comboMultiplier;
  final bool dealtNewTray;

  /// The new top tile if this placement raised it, else null.
  final int? newTopTile;

  /// Target modes: a new tray came with a new target.
  final bool newTarget;

  bool get gameOver => state.isGameOver;
}

/// Result of [GameEngine.preview], for the ghost while dragging.
class PlacementPreview {
  const PlacementPreview.invalid()
      : valid = false,
        cells = const [],
        rows = const [],
        cols = const [],
        combining = const {},
        points = 0;

  const PlacementPreview({
    required this.cells,
    required this.rows,
    required this.cols,
    required this.combining,
    required this.points,
  }) : valid = true;

  final bool valid;

  /// Grid indices the piece would occupy.
  final List<int> cells;

  /// Rows / columns that would actually clear after merges resolve.
  final List<int> rows;
  final List<int> cols;

  /// Grid indices (board or ghost) that would merge or pop. Shown while
  /// dragging so players see which neighbours "make" the target.
  final Set<int> combining;
  final int points;
}

class ReviveOffer {
  const ReviveOffer({
    required this.eligible,
    required this.gapToBest,
    required this.isNewBest,
  });

  final bool eligible;

  /// Points still needed to beat the best (0 when already beaten).
  final int gapToBest;
  final bool isNewBest;
}

class ReviveResult {
  const ReviveResult({required this.state, required this.clearedRows, required this.clearedCells});

  final GameState state;
  final List<int> clearedRows;

  /// Grid index → value of removed cells (for particles).
  final Map<int, int> clearedCells;
}

/// Pure game rules. Stateless: every call takes a [GameState] and returns a
/// new one.
class GameEngine {
  GameEngine({this.config = const DifficultyConfig()})
      : director = DifficultyDirector(config);

  final DifficultyConfig config;
  final DifficultyDirector director;

  GameState newGame({required int seed, GameMode mode = GameMode.classic}) {
    final rng = Rng(seed);
    final grid = Grid.empty();
    final target = director.nextTarget(gameMode: mode, score: 0, playTimeMs: 0, rng: rng);
    final tray = director.deal(
      grid: grid,
      score: 0,
      playTimeMs: 0,
      rng: rng,
      gameMode: mode,
      target: target,
    );
    return GameState(
      grid: grid,
      tray: List<Piece?>.unmodifiable(tray),
      score: 0,
      combo: 0,
      maxCombo: 0,
      topTile: 0,
      placements: 0,
      linesCleared: 0,
      merges: 0,
      playTimeMs: 0,
      rngState: rng.state,
      nextStamp: 1,
      reviveUsed: false,
      isGameOver: false,
      mode: mode,
      target: target,
    );
  }

  ResolveOutcome _resolve(GameState s, List<Cell?> cells, int stamp, int multiplier) =>
      Resolver.resolve(
        Grid.fromCells(cells),
        nextStamp: stamp,
        clearMultiplier: multiplier,
        pointsPerLine: config.pointsPerLine,
        rule: s.rule,
        pointsPerPop: config.pointsPerPop,
      );

  GameState addPlayTime(GameState s, int ms) =>
      ms <= 0 ? s : s.copyWith(playTimeMs: s.playTimeMs + ms);

  bool canPlace(GameState s, int trayIndex, int row, int col) {
    if (s.isGameOver || trayIndex < 0 || trayIndex >= s.tray.length) return false;
    final piece = s.tray[trayIndex];
    return piece != null && s.grid.fits(piece.shape, row, col);
  }

  /// Whether any remaining tray piece fits anywhere.
  bool anyPieceFits(GameState s) => _anyFits(s.grid, s.tray);

  /// Whether a specific tray slot fits anywhere (UI dims pieces that don't).
  bool pieceFits(GameState s, int trayIndex) {
    final p = s.tray[trayIndex];
    return p != null && s.grid.fitsAnywhere(p.shape);
  }

  PlacementPreview preview(GameState s, int trayIndex, int row, int col) {
    if (!canPlace(s, trayIndex, row, col)) return const PlacementPreview.invalid();
    final piece = s.tray[trayIndex]!;
    final (cells, indices, stamp) = _stampPiece(s.grid, piece, row, col, s.nextStamp);
    final out = _resolve(s, cells, stamp, s.combo + 1);
    final rows = <int>{}, cols = <int>{};
    final combining = <int>{};
    for (final e in out.events) {
      switch (e) {
        case ClearEvent():
          rows.addAll(e.rows);
          cols.addAll(e.cols);
        case MergeEvent():
          combining
            ..add(e.from)
            ..add(e.into);
        case PopEvent():
          combining
            ..add(e.a)
            ..add(e.b);
      }
    }
    return PlacementPreview(
      cells: indices,
      rows: rows.toList()..sort(),
      cols: cols.toList()..sort(),
      combining: combining,
      points: out.totalPoints,
    );
  }

  /// Places tray piece [trayIndex] with its top-left at (row, col).
  /// Throws [ArgumentError] if the placement is not legal.
  PlacementResult place(GameState s, int trayIndex, int row, int col) {
    if (!canPlace(s, trayIndex, row, col)) {
      throw ArgumentError('Illegal placement: slot $trayIndex at ($row, $col)');
    }
    final piece = s.tray[trayIndex]!;
    final (cells, indices, stamp) = _stampPiece(s.grid, piece, row, col, s.nextStamp);
    final multiplier = s.combo + 1;
    final out = _resolve(s, cells, stamp, multiplier);

    final cleared = out.linesCleared > 0;
    final combo = cleared ? s.combo + 1 : 0;
    final score = s.score + out.totalPoints;
    var tray = List<Piece?>.of(s.tray)..[trayIndex] = null;
    var rngState = s.rngState;
    var dealt = false;
    var target = s.target;
    final topTile = s.topTile > out.highestValue ? s.topTile : out.highestValue;

    if (tray.every((p) => p == null)) {
      final rng = Rng.fromState(rngState);
      // Target modes: each new tray brings a new target.
      target = director.nextTarget(
        gameMode: s.mode,
        score: score,
        playTimeMs: s.playTimeMs,
        rng: rng,
      );
      final fresh = director.deal(
        grid: out.grid,
        score: score,
        playTimeMs: s.playTimeMs,
        rng: rng,
        gameMode: s.mode,
        target: target,
      );
      tray = fresh;
      rngState = rng.state;
      dealt = true;
    }

    final next = s.copyWith(
      grid: out.grid,
      tray: tray,
      score: score,
      combo: combo,
      maxCombo: combo > s.maxCombo ? combo : s.maxCombo,
      topTile: topTile,
      placements: s.placements + 1,
      linesCleared: s.linesCleared + out.linesCleared,
      merges: s.merges + out.combineCount,
      rngState: rngState,
      target: target,
      nextStamp: out.nextStamp,
      isGameOver: !_anyFits(out.grid, tray),
      undo: s.copyWith(clearUndo: true),
    );

    return PlacementResult(
      state: next,
      placedIndices: indices,
      events: out.events,
      points: out.totalPoints,
      linesCleared: out.linesCleared,
      comboMultiplier: cleared ? multiplier : 0,
      dealtNewTray: dealt,
      newTopTile: topTile > s.topTile ? topTile : null,
      newTarget: s.mode.isTarget && target != s.target,
    );
  }

  bool canUndo(GameState s) => s.undo != null && !s.isGameOver;

  /// Restores the state before the last placement. Play time keeps counting.
  GameState undo(GameState s) {
    if (!canUndo(s)) throw StateError('Nothing to undo');
    return s.undo!.copyWith(playTimeMs: s.playTimeMs, clearUndo: true);
  }

  /// Rewarded "New pieces": replaces the whole tray with 3 pieces that fit
  /// (when anything can fit at all).
  GameState redealTray(GameState s) {
    if (s.isGameOver) throw StateError('Cannot redeal after game over; use revive');
    final rng = Rng.fromState(s.rngState);
    final tray = director.deal(
      grid: s.grid,
      score: s.score,
      playTimeMs: s.playTimeMs,
      rng: rng,
      mode: DealMode.reward,
      gameMode: s.mode,
      target: s.target,
    );
    return s.copyWith(
      tray: tray,
      rngState: rng.state,
      isGameOver: !_anyFits(s.grid, tray),
      clearUndo: true,
    );
  }

  /// Game over with no moves: "New pieces" can deal 3 pieces that fit the
  /// board as it is (nothing is cleared). Once per run, and only if there's
  /// at least one empty cell.
  bool canRescue(GameState s) =>
      s.isGameOver && !s.rescueUsed && s.grid.filledCount < Grid.cellCount;

  GameState rescue(GameState s) {
    if (!canRescue(s)) throw StateError('Rescue not available');
    final rng = Rng.fromState(s.rngState);
    final tray = director.deal(
      grid: s.grid,
      score: s.score,
      playTimeMs: s.playTimeMs,
      rng: rng,
      mode: DealMode.revive,
      gameMode: s.mode,
      target: s.target,
    );
    return s.copyWith(
      tray: tray,
      rngState: rng.state,
      combo: 0,
      rescueUsed: true,
      isGameOver: !_anyFits(s.grid, tray),
      clearUndo: true,
    );
  }

  /// Whether this finished run is worth offering a revive for.
  ReviveOffer reviveOffer(GameState s, {required int bestScore}) {
    final isNewBest = s.score > bestScore;
    final gap = isNewBest ? 0 : bestScore - s.score;
    if (!s.isGameOver || s.reviveUsed) {
      return ReviveOffer(eligible: false, gapToBest: gap, isNewBest: isNewBest);
    }
    final bool eligible;
    if (bestScore <= 0) {
      eligible = s.score >= config.reviveMinScoreFirstRun;
    } else if (isNewBest) {
      eligible = true;
    } else {
      eligible = s.score > bestScore * config.reviveMinFractionOfBest ||
          gap <= config.reviveWithinReachPoints;
    }
    return ReviveOffer(eligible: eligible && s.score > 0, gapToBest: gap, isNewBest: isNewBest);
  }

  /// Clears the most-filled rows (ties: lower rows on screen first) and deals
  /// 3 pieces that fit. Allowed once per run.
  ReviveResult revive(GameState s) {
    if (s.reviveUsed) throw StateError('Revive already used this run');
    if (!s.isGameOver) throw StateError('Revive is only for a finished run');

    final rows = List<int>.generate(Grid.size, (r) => r)
      ..sort((a, b) {
        final d = s.grid.rowFillCount(b).compareTo(s.grid.rowFillCount(a));
        return d != 0 ? d : b.compareTo(a);
      });
    final chosen = rows.take(config.reviveRowsToClear).toList()..sort();

    final cells = s.grid.toMutableList();
    final cleared = <int, int>{};
    for (final r in chosen) {
      for (var c = 0; c < Grid.size; c++) {
        final i = Grid.index(r, c);
        final cell = cells[i];
        if (cell != null) cleared[i] = cell.value;
        cells[i] = null;
      }
    }
    final grid = Grid.fromCells(cells);
    final rng = Rng.fromState(s.rngState);
    final tray = director.deal(
      grid: grid,
      score: s.score,
      playTimeMs: s.playTimeMs,
      rng: rng,
      mode: DealMode.revive,
      gameMode: s.mode,
      target: s.target,
    );
    final next = s.copyWith(
      grid: grid,
      tray: tray,
      combo: 0,
      rngState: rng.state,
      reviveUsed: true,
      isGameOver: !_anyFits(grid, tray),
      clearUndo: true,
    );
    return ReviveResult(state: next, clearedRows: chosen, clearedCells: Map.unmodifiable(cleared));
  }

  /// Where the director currently stands (for debug overlays/analytics).
  DealContext dealContext(GameState s) => director.context(
        grid: s.grid,
        score: s.score,
        playTimeMs: s.playTimeMs,
        gameMode: s.mode,
        target: s.target,
      );

  static (List<Cell?>, List<int>, int) _stampPiece(
    Grid grid,
    Piece piece,
    int row,
    int col,
    int nextStamp,
  ) {
    final cells = grid.toMutableList();
    final indices = <int>[];
    var stamp = nextStamp;
    for (var k = 0; k < piece.shape.size; k++) {
      final (dr, dc) = piece.shape.cells[k];
      final i = Grid.index(row + dr, col + dc);
      cells[i] = Cell(piece.values[k], stamp++);
      indices.add(i);
    }
    return (cells, indices, stamp);
  }

  static bool _anyFits(Grid grid, List<Piece?> tray) {
    for (final p in tray) {
      if (p != null && grid.fitsAnywhere(p.shape)) return true;
    }
    return false;
  }
}
