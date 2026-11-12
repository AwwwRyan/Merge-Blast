import 'piece.dart';

/// One occupied grid cell. [stamp] increases every time a cell is placed or
/// created by a merge; the highest stamp is the "most recent" cell.
class Cell {
  const Cell(this.value, this.stamp);

  final int value;
  final int stamp;

  List<int> toJson() => [value, stamp];

  factory Cell.fromJson(List<Object?> json) =>
      Cell(json[0]! as int, json[1]! as int);

  @override
  bool operator ==(Object other) =>
      other is Cell && other.value == value && other.stamp == stamp;

  @override
  int get hashCode => Object.hash(value, stamp);

  @override
  String toString() => 'Cell($value@$stamp)';
}

/// Immutable 8×8 board. Cells are stored row-major; index = row * 8 + col.
class Grid {
  Grid._(this.cells);

  static const int size = 8;
  static const int cellCount = size * size;

  factory Grid.empty() => Grid._(List<Cell?>.unmodifiable(
        List<Cell?>.filled(cellCount, null),
      ));

  factory Grid.fromCells(List<Cell?> cells) {
    if (cells.length != cellCount) {
      throw ArgumentError('Grid needs $cellCount cells, got ${cells.length}');
    }
    return Grid._(List<Cell?>.unmodifiable(cells));
  }

  /// Builds a grid from 8 rows of values (0 = empty). All stamps are 0.
  /// Handy for tests and debugging.
  factory Grid.fromValues(List<List<int>> rows) {
    if (rows.length != size || rows.any((r) => r.length != size)) {
      throw ArgumentError('Need an 8×8 value matrix');
    }
    return Grid.fromCells([
      for (final row in rows)
        for (final v in row) v == 0 ? null : Cell(v, 0),
    ]);
  }

  /// Unmodifiable, row-major.
  final List<Cell?> cells;

  static int index(int row, int col) => row * size + col;
  static int rowOf(int index) => index ~/ size;
  static int colOf(int index) => index % size;
  static bool inBounds(int row, int col) =>
      row >= 0 && row < size && col >= 0 && col < size;

  Cell? at(int row, int col) => cells[index(row, col)];

  bool isEmptyAt(int row, int col) => cells[index(row, col)] == null;

  int get filledCount {
    var n = 0;
    for (final c in cells) {
      if (c != null) n++;
    }
    return n;
  }

  double get fillRatio => filledCount / cellCount;

  int get maxValue {
    var m = 0;
    for (final c in cells) {
      if (c != null && c.value > m) m = c.value;
    }
    return m;
  }

  /// Whether [shape] placed with its bounding-box top-left at (row, col)
  /// lies fully on empty cells.
  bool fits(PieceShape shape, int row, int col) {
    for (final (dr, dc) in shape.cells) {
      final r = row + dr, c = col + dc;
      if (!inBounds(r, c) || cells[index(r, c)] != null) return false;
    }
    return true;
  }

  /// All top-left positions where [shape] fits, in reading order.
  List<(int, int)> validPositions(PieceShape shape) => [
        for (var r = 0; r <= size - shape.height; r++)
          for (var c = 0; c <= size - shape.width; c++)
            if (fits(shape, r, c)) (r, c),
      ];

  bool fitsAnywhere(PieceShape shape) {
    for (var r = 0; r <= size - shape.height; r++) {
      for (var c = 0; c <= size - shape.width; c++) {
        if (fits(shape, r, c)) return true;
      }
    }
    return false;
  }

  int rowFillCount(int row) {
    var n = 0;
    for (var c = 0; c < size; c++) {
      if (cells[index(row, c)] != null) n++;
    }
    return n;
  }

  List<int> fullRows() => [
        for (var r = 0; r < size; r++)
          if (rowFillCount(r) == size) r,
      ];

  List<int> fullCols() => [
        for (var c = 0; c < size; c++)
          if (_colFull(c)) c,
      ];

  bool _colFull(int col) {
    for (var r = 0; r < size; r++) {
      if (cells[index(r, col)] == null) return false;
    }
    return true;
  }

  List<Cell?> toMutableList() => List<Cell?>.of(cells);

  List<Object?> toJson() => [for (final c in cells) c?.toJson()];

  factory Grid.fromJson(List<Object?> json) => Grid.fromCells([
        for (final c in json) c == null ? null : Cell.fromJson(c as List<Object?>),
      ]);

  /// Values only, 0 = empty. Useful in tests.
  List<List<int>> toValues() => [
        for (var r = 0; r < size; r++)
          [for (var c = 0; c < size; c++) at(r, c)?.value ?? 0],
      ];

  @override
  String toString() =>
      toValues().map((r) => r.map((v) => v.toString().padLeft(4)).join()).join('\n');
}
