import 'config/difficulty_config.dart';
import 'grid.dart';
import 'mode.dart';
import 'piece.dart';
import 'resolver.dart';
import 'rng.dart';

/// Why a set of pieces is being dealt.
enum DealMode {
  /// Normal deal when the tray empties (or at game start).
  normal,

  /// Rewarded "New pieces": every piece is re-rolled until it fits.
  reward,

  /// Revive: every piece is guaranteed to fit.
  revive,
}

enum GamePhase { early, ramp }

/// The director's reading of the current game state. Exposed for tests,
/// debugging overlays and analytics; it is derived only from in-game state.
class DealContext {
  const DealContext({
    required this.phase,
    required this.rampLevel,
    required this.fillRatio,
    required this.mercyActive,
    required this.fitChance,
    required this.lineChance,
    required this.familyWeights,
    required this.values,
    required this.numberWeights,
  });

  final GamePhase phase;

  /// 0 at the end of the early game → 1 at [DifficultyConfig.rampEndScore].
  final double rampLevel;
  final double fillRatio;
  final bool mercyActive;
  final double fitChance;
  final double lineChance;
  final Map<ShapeFamily, double> familyWeights;

  /// Tile values that can be dealt, and their weights (same length).
  final List<int> values;
  final List<double> numberWeights;
}

/// Deals tray pieces. Same rules for every player; inputs are only the board,
/// score, play time and the run's RNG.
///
/// Every piece is a random draw under the current weights. The only bias is
/// *towards* playability: a draw may be re-rolled when it does not fit (or
/// cannot complete a line under the mercy rule). Nothing ever re-rolls a
/// piece for fitting, so the director never builds an unplaceable set on
/// purpose.
class DifficultyDirector {
  const DifficultyDirector(this.config);

  final DifficultyConfig config;

  DealContext context({
    required Grid grid,
    required int score,
    required int playTimeMs,
    DealMode mode = DealMode.normal,
    GameMode gameMode = GameMode.classic,
    int target = 0,
  }) {
    final c = config;
    final early = playTimeMs < c.earlyGameSeconds * 1000 || score < c.earlyGameScore;
    final span = (c.rampEndScore - c.rampStartScore).toDouble();
    final ramp = early
        ? 0.0
        : span <= 0
            ? 1.0
            : ((score - c.rampStartScore) / span).clamp(0.0, 1.0).toDouble();

    final family = early
        ? Map<ShapeFamily, double>.of(c.earlyFamilyWeights)
        : _lerpMap(c.midFamilyWeights, c.lateFamilyWeights, ramp);

    var fit = early ? c.earlyFitChance : _lerp(c.midFitChance, c.lateFitChance, ramp);
    var line = 0.0;
    final fill = grid.fillRatio;
    final mercy = fill > c.mercyFillThreshold;
    if (mercy) {
      if (c.mercyFitChance > fit) fit = c.mercyFitChance;
      line = c.mercyLineChance;
    }
    if (mode != DealMode.normal) fit = 1.0;

    final List<int> values;
    final List<double> numbers;
    final op = gameMode.op;
    if (op == null) {
      values = DifficultyConfig.numberValues;
      numbers = early
          ? List<double>.of(c.startNumberWeights)
          : _lerpList(c.startNumberWeights, c.lateNumberWeights, ramp);
    } else {
      // Favour values that can make the target with some other value.
      var useful = early ? c.earlyUsefulWeight : _lerp(c.earlyUsefulWeight, c.lateUsefulWeight, ramp);
      if (mercy && c.mercyUsefulWeight > useful) useful = c.mercyUsefulWeight;
      values = gameMode.tileValues;
      numbers = [
        for (final v in values) values.any((w) => op.matches(v, w, target)) ? useful : 1.0,
      ];
    }

    return DealContext(
      phase: early ? GamePhase.early : GamePhase.ramp,
      rampLevel: ramp,
      fillRatio: fill,
      mercyActive: mercy,
      fitChance: fit,
      lineChance: line,
      familyWeights: family,
      values: values,
      numberWeights: numbers,
    );
  }

  /// Deals 3 pieces. Advances [rng].
  List<Piece> deal({
    required Grid grid,
    required int score,
    required int playTimeMs,
    required Rng rng,
    DealMode mode = DealMode.normal,
    GameMode gameMode = GameMode.classic,
    int target = 0,
  }) {
    final ctx = context(
      grid: grid,
      score: score,
      playTimeMs: playTimeMs,
      mode: mode,
      gameMode: gameMode,
      target: target,
    );
    final rule = gameMode.rule(target);
    final lineSlot = rng.chance(ctx.lineChance) ? rng.nextInt(3) : -1;
    final guarantee = mode != DealMode.normal;

    final pieces = <Piece>[];
    for (var slot = 0; slot < 3; slot++) {
      final wantLine = slot == lineSlot;
      final wantFit = wantLine || rng.chance(ctx.fitChance);
      var piece = randomPiece(ctx, rng);
      var tries = 0;
      while (tries < config.maxRerolls &&
          ((wantFit && !grid.fitsAnywhere(piece.shape)) ||
              (wantLine && !canCompleteLine(grid, piece, rule: rule)))) {
        piece = randomPiece(ctx, rng);
        tries++;
      }
      if (guarantee && !grid.fitsAnywhere(piece.shape)) {
        piece = _fallbackFittingPiece(grid, ctx, rng) ?? piece;
      }
      pieces.add(piece);
    }
    return pieces;
  }

  /// One random piece under the context's weights.
  Piece randomPiece(DealContext ctx, Rng rng) {
    const families = ShapeFamily.values;
    final fw = [for (final f in families) ctx.familyWeights[f] ?? 0.0];
    final family = families[rng.weightedIndex(fw)];
    final options = Shapes.byFamily[family]!;
    final shape = options[rng.nextInt(options.length)];
    final values = [
      for (var i = 0; i < shape.size; i++) ctx.values[rng.weightedIndex(ctx.numberWeights)],
    ];
    return Piece(shape, values);
  }

  /// Picks the next target for a Target mode (0 for classic). Only targets
  /// that some pair of tile values can actually make are ever chosen.
  int nextTarget({
    required GameMode gameMode,
    required int score,
    required int playTimeMs,
    required Rng rng,
  }) {
    final op = gameMode.op;
    if (op == null) return 0;
    final early = playTimeMs < config.earlyGameSeconds * 1000 || score < config.earlyGameScore;
    bool reachable(int t) =>
        gameMode.tileValues.any((a) => gameMode.tileValues.any((b) => op.matches(a, b, t)));
    var list = [...?(early ? config.earlyTargets : config.targets)[gameMode.name]]..retainWhere(reachable);
    if (list.isEmpty) {
      list = [...?config.targets[gameMode.name]]..retainWhere(reachable);
    }
    if (list.isEmpty) {
      // Misconfigured: fall back to the sum/product of the two smallest values.
      final v = gameMode.tileValues;
      list = [
        switch (op) {
          MathOp.add => v[0] + v[1],
          MathOp.subtract => v[1] - v[0],
          MathOp.multiply => v[0] * v[1],
          MathOp.divide => 2,
        },
      ];
    }
    return list[rng.nextInt(list.length)];
  }

  /// Whether placing [piece] somewhere would clear at least one line after
  /// full resolution (merges can break a line, so this simulates them).
  bool canCompleteLine(Grid grid, Piece piece, {MergeRule rule = const DoublingRule()}) {
    for (final (r, c) in grid.validPositions(piece.shape)) {
      final placed = grid.toMutableList();
      for (var k = 0; k < piece.shape.size; k++) {
        final (dr, dc) = piece.shape.cells[k];
        placed[Grid.index(r + dr, c + dc)] = Cell(piece.values[k], 1 << 30 | k);
      }
      final out = Resolver.resolve(
        Grid.fromCells(placed),
        nextStamp: (1 << 30) + 64,
        clearMultiplier: 1,
        pointsPerLine: 1,
        rule: rule,
      );
      if (out.linesCleared > 0) return true;
    }
    return false;
  }

  /// A random fitting piece among the shapes that fit, weighted by the
  /// context. Falls back to a dot. Null only on a completely full board.
  Piece? _fallbackFittingPiece(Grid grid, DealContext ctx, Rng rng) {
    final fitting = [for (final s in Shapes.all) if (grid.fitsAnywhere(s)) s];
    if (fitting.isEmpty) return null;
    final weights = [
      for (final s in fitting)
        (ctx.familyWeights[s.family] ?? 0) /
            Shapes.byFamily[s.family]!.length,
    ];
    final shape = weights.any((w) => w > 0)
        ? fitting[rng.weightedIndex(weights)]
        : fitting.first;
    final values = [
      for (var i = 0; i < shape.size; i++) ctx.values[rng.weightedIndex(ctx.numberWeights)],
    ];
    return Piece(shape, values);
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

Map<ShapeFamily, double> _lerpMap(
  Map<ShapeFamily, double> a,
  Map<ShapeFamily, double> b,
  double t,
) =>
    {
      for (final f in ShapeFamily.values) f: _lerp(a[f] ?? 0, b[f] ?? 0, t),
    };

List<double> _lerpList(List<double> a, List<double> b, double t) =>
    [for (var i = 0; i < a.length; i++) _lerp(a[i], b[i], t)];
