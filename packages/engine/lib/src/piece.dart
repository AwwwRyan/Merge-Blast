/// Shape families. The difficulty director weights families; every
/// orientation inside a family is equally likely. Pieces never rotate.
enum ShapeFamily {
  dot,
  domino,
  line3,
  corner3,
  line4,
  square,
  tee,
  ell,
  skew,
}

/// A fixed polyomino orientation. [cells] are (row, col) offsets from the
/// top-left of the bounding box, in reading order. That order defines which
/// placed cell counts as "most recently placed" (the last one).
class PieceShape {
  const PieceShape(this.id, this.family, this.cells);

  final String id;
  final ShapeFamily family;
  final List<(int, int)> cells;

  int get size => cells.length;

  int get height {
    var h = 0;
    for (final (r, _) in cells) {
      if (r + 1 > h) h = r + 1;
    }
    return h;
  }

  int get width {
    var w = 0;
    for (final (_, c) in cells) {
      if (c + 1 > w) w = c + 1;
    }
    return w;
  }

  @override
  String toString() => 'PieceShape($id)';
}

/// All shapes in the game.
abstract final class Shapes {
  static const dot = PieceShape('dot', ShapeFamily.dot, [(0, 0)]);

  static const List<PieceShape> all = [
    dot,
    PieceShape('dom_h', ShapeFamily.domino, [(0, 0), (0, 1)]),
    PieceShape('dom_v', ShapeFamily.domino, [(0, 0), (1, 0)]),
    PieceShape('i3_h', ShapeFamily.line3, [(0, 0), (0, 1), (0, 2)]),
    PieceShape('i3_v', ShapeFamily.line3, [(0, 0), (1, 0), (2, 0)]),
    PieceShape('c3_a', ShapeFamily.corner3, [(0, 1), (1, 0), (1, 1)]),
    PieceShape('c3_b', ShapeFamily.corner3, [(0, 0), (1, 0), (1, 1)]),
    PieceShape('c3_c', ShapeFamily.corner3, [(0, 0), (0, 1), (1, 1)]),
    PieceShape('c3_d', ShapeFamily.corner3, [(0, 0), (0, 1), (1, 0)]),
    PieceShape('i4_h', ShapeFamily.line4, [(0, 0), (0, 1), (0, 2), (0, 3)]),
    PieceShape('i4_v', ShapeFamily.line4, [(0, 0), (1, 0), (2, 0), (3, 0)]),
    PieceShape('o4', ShapeFamily.square, [(0, 0), (0, 1), (1, 0), (1, 1)]),
    PieceShape('t_up', ShapeFamily.tee, [(0, 1), (1, 0), (1, 1), (1, 2)]),
    PieceShape('t_down', ShapeFamily.tee, [(0, 0), (0, 1), (0, 2), (1, 1)]),
    PieceShape('t_left', ShapeFamily.tee, [(0, 1), (1, 0), (1, 1), (2, 1)]),
    PieceShape('t_right', ShapeFamily.tee, [(0, 0), (1, 0), (1, 1), (2, 0)]),
    PieceShape('l_a', ShapeFamily.ell, [(0, 0), (1, 0), (2, 0), (2, 1)]),
    PieceShape('l_b', ShapeFamily.ell, [(0, 1), (1, 1), (2, 0), (2, 1)]),
    PieceShape('l_c', ShapeFamily.ell, [(0, 0), (0, 1), (1, 1), (2, 1)]),
    PieceShape('l_d', ShapeFamily.ell, [(0, 0), (0, 1), (1, 0), (2, 0)]),
    PieceShape('l_e', ShapeFamily.ell, [(0, 0), (0, 1), (0, 2), (1, 0)]),
    PieceShape('l_f', ShapeFamily.ell, [(0, 0), (0, 1), (0, 2), (1, 2)]),
    PieceShape('l_g', ShapeFamily.ell, [(0, 0), (1, 0), (1, 1), (1, 2)]),
    PieceShape('l_h', ShapeFamily.ell, [(0, 2), (1, 0), (1, 1), (1, 2)]),
    PieceShape('s_h', ShapeFamily.skew, [(0, 1), (0, 2), (1, 0), (1, 1)]),
    PieceShape('z_h', ShapeFamily.skew, [(0, 0), (0, 1), (1, 1), (1, 2)]),
    PieceShape('s_v', ShapeFamily.skew, [(0, 0), (1, 0), (1, 1), (2, 1)]),
    PieceShape('z_v', ShapeFamily.skew, [(0, 1), (1, 0), (1, 1), (2, 0)]),
  ];

  static final Map<String, PieceShape> byId = {for (final s in all) s.id: s};

  static final Map<ShapeFamily, List<PieceShape>> byFamily = {
    for (final f in ShapeFamily.values)
      f: [for (final s in all) if (s.family == f) s],
  };

  static PieceShape get(String id) {
    final s = byId[id];
    if (s == null) throw ArgumentError.value(id, 'id', 'unknown shape');
    return s;
  }
}

/// A tray piece: a shape plus one value per cell (same order as shape.cells).
class Piece {
  Piece(this.shape, List<int> values) : values = List.unmodifiable(values) {
    if (values.length != shape.size) {
      throw ArgumentError('Expected ${shape.size} values, got ${values.length}');
    }
  }

  final PieceShape shape;
  final List<int> values;

  Map<String, Object?> toJson() => {'s': shape.id, 'v': values};

  factory Piece.fromJson(Map<String, Object?> json) => Piece(
        Shapes.get(json['s']! as String),
        [for (final v in json['v']! as List<Object?>) v! as int],
      );

  @override
  bool operator ==(Object other) =>
      other is Piece &&
      other.shape.id == shape.id &&
      _listEq(other.values, values);

  @override
  int get hashCode => Object.hash(shape.id, Object.hashAll(values));

  @override
  String toString() => 'Piece(${shape.id}, $values)';
}

bool _listEq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
