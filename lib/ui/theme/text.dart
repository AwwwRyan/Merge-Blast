import 'package:flutter/painting.dart';

import 'colors.dart';

/// Fredoka is bundled as a variable font; set the `wght` axis explicitly so
/// every weight renders correctly on all Android versions.
TextStyle fredoka(
  double size, {
  FontWeight weight = FontWeight.w600,
  Color color = AppColors.text,
  double? height,
  double letterSpacing = 0,
}) => TextStyle(
  fontFamily: 'Fredoka',
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);

/// 12480 → "12,480".
String formatScore(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
