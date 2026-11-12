import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Layout scale. The mockups are drawn at 390×844 logical px; everything is
/// multiplied by [s] so the layout keeps its proportions on any phone.
/// Touch targets never shrink below 48dp.
class Dims {
  const Dims(this.s);

  factory Dims.fromSize(Size size) {
    final s = math.min(size.width / 390, size.height / 844);
    return Dims(s.clamp(0.75, 1.4).toDouble());
  }

  static const double minTouch = 48;

  final double s;

  double call(double v) => v * s;

  /// A size that is at least [minTouch].
  double touch(double v) => math.max(minTouch, v * s);
}
