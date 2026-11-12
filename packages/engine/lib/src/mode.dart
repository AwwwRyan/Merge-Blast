/// Maths operation used by a Target mode.
enum MathOp {
  add('+'),
  subtract('−'),
  multiply('×'),
  divide('÷');

  const MathOp(this.symbol);

  /// Display symbol.
  final String symbol;

  /// Whether neighbours [a] and [b] make [target] with this operation.
  /// Order never matters: subtraction and division use the larger value
  /// first, so the player only has to think "which two numbers".
  bool matches(int a, int b, int target) {
    switch (this) {
      case MathOp.add:
        return a + b == target;
      case MathOp.subtract:
        return (a - b).abs() == target;
      case MathOp.multiply:
        return a * b == target;
      case MathOp.divide:
        final hi = a > b ? a : b, lo = a > b ? b : a;
        return lo > 0 && hi % lo == 0 && hi ~/ lo == target;
    }
  }
}

/// How two neighbouring tiles combine.
sealed class MergeRule {
  const MergeRule();
}

/// Classic: equal neighbours merge into one tile of double the value.
class DoublingRule extends MergeRule {
  const DoublingRule();
}

/// Target modes: neighbours that make [target] with [op] pop (both vanish).
class TargetRule extends MergeRule {
  const TargetRule(this.op, this.target);

  final MathOp op;
  final int target;

  bool matches(int a, int b) => op.matches(a, b, target);
}

/// A way to play. Classic uses doubling merges; the others are Target modes.
enum GameMode {
  classic(null, [2, 4, 8]),
  add(MathOp.add, [1, 2, 3, 4, 5, 6, 7, 8, 9]),
  subtract(MathOp.subtract, [1, 2, 3, 4, 5, 6, 7, 8, 9]),
  multiply(MathOp.multiply, [2, 3, 4, 5, 6, 7, 8, 9]),
  divide(MathOp.divide, [1, 2, 3, 4, 5, 6, 7, 8, 9]);

  const GameMode(this.op, this.tileValues);

  /// Null for classic.
  final MathOp? op;

  /// Values a dealt tile can carry.
  final List<int> tileValues;

  bool get isTarget => op != null;

  MergeRule rule(int target) => op == null ? const DoublingRule() : TargetRule(op!, target);

  static GameMode byName(String? name) =>
      GameMode.values.firstWhere((m) => m.name == name, orElse: () => GameMode.classic);
}
