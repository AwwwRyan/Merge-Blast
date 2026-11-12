import 'package:merge_blast_engine/engine.dart';

/// Checkerboard value for (r, c): never equal to an orthogonal neighbour.
int checker(int r, int c) => (r + c).isEven ? 2 : 4;

Piece piece(String shapeId, List<int> values) => Piece(Shapes.get(shapeId), values);

Piece dot(int v) => piece('dot', [v]);

/// Builds a grid from a predicate: cell (r, c) is filled with checker(r, c)
/// when [filled] returns true.
Grid gridWhere(bool Function(int r, int c) filled) => Grid.fromValues([
      for (var r = 0; r < 8; r++)
        [for (var c = 0; c < 8; c++) filled(r, c) ? checker(r, c) : 0],
    ]);

/// Two holes per row and column, none orthogonally adjacent, ~75% full:
/// only a single dot fits anywhere.
Grid sparseHolesGrid() =>
    gridWhere((r, c) => !(c == r || c == (r + 4) % 8));

List<List<int>> emptyRows() => List.generate(8, (_) => List.filled(8, 0));

GameState stateWith(
  Grid grid,
  List<Piece?> tray, {
  int score = 0,
  int combo = 0,
  int playTimeMs = 0,
  bool isGameOver = false,
  bool reviveUsed = false,
  int seed = 1,
}) =>
    GameState(
      grid: grid,
      tray: List<Piece?>.unmodifiable(tray),
      score: score,
      combo: combo,
      maxCombo: combo,
      topTile: grid.maxValue,
      placements: 0,
      linesCleared: 0,
      merges: 0,
      playTimeMs: playTimeMs,
      rngState: Rng(seed).state,
      nextStamp: 1,
      reviveUsed: reviveUsed,
      isGameOver: isGameOver,
    );

/// True if any two orthogonally adjacent cells share a value.
bool hasAdjacentEqual(Grid g) {
  for (var r = 0; r < 8; r++) {
    for (var c = 0; c < 8; c++) {
      final v = g.at(r, c)?.value;
      if (v == null) continue;
      if (c + 1 < 8 && g.at(r, c + 1)?.value == v) return true;
      if (r + 1 < 8 && g.at(r + 1, c)?.value == v) return true;
    }
  }
  return false;
}
