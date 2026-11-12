import 'package:merge_blast_engine/engine.dart';

/// Player-facing names and explanations for each mode.
String modeTitle(GameMode m) => switch (m) {
  GameMode.classic => 'Classic',
  GameMode.add => 'Add',
  GameMode.subtract => 'Subtract',
  GameMode.multiply => 'Multiply',
  GameMode.divide => 'Divide',
};

/// Short symbol for the mode picker.
String modeSymbol(GameMode m) => m.op?.symbol ?? '2+2';

String modeTagline(GameMode m) => switch (m) {
  GameMode.classic => 'Equal tiles merge and double',
  GameMode.add => 'Neighbours that add up to the target pop',
  GameMode.subtract => 'Neighbours whose difference is the target pop',
  GameMode.multiply => 'Neighbours that multiply to the target pop',
  GameMode.divide => 'Neighbours that divide to the target pop',
};

String ruleText(MathOp op, int target) => switch (op) {
  MathOp.add =>
    'Put two numbers that add up to $target next to each other. They pop!',
  MathOp.subtract =>
    'Put two numbers that are $target apart next to each other. They pop!',
  MathOp.multiply =>
    'Put two numbers that multiply to make $target next to each other. They pop!',
  MathOp.divide =>
    'Put two numbers where one divided by the other is $target next to each other. They pop!',
};

/// "3 + 7 = 10", always with the larger number first for − and ÷.
String equationText(MathOp op, int a, int b) {
  final hi = a > b ? a : b, lo = a > b ? b : a;
  return switch (op) {
    MathOp.add => '$a + $b = ${a + b}',
    MathOp.subtract => '$hi − $lo = ${hi - lo}',
    MathOp.multiply => '$a × $b = ${a * b}',
    MathOp.divide => '$hi ÷ $lo = ${lo == 0 ? 0 : hi ~/ lo}',
  };
}

/// A pair of tile values that makes [target] (for examples in tips).
(int, int) examplePair(MathOp op, int target, List<int> values) {
  for (final a in values) {
    for (final b in values) {
      if (a != b && op.matches(a, b, target)) return (a, b);
    }
  }
  for (final a in values) {
    for (final b in values) {
      if (op.matches(a, b, target)) return (a, b);
    }
  }
  return (values.first, values.first);
}
