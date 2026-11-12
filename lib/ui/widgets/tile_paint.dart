import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../theme/colors.dart';
import '../theme/text.dart';

/// Shared tile drawing for the board, tray and dragged pieces.
abstract final class TilePaint {
  static final Map<(int, int), TextPainter> _labels = {};

  static double radiusFor(double cell) => cell * 0.237;

  static double fontFor(double cell, int value) {
    if (value < 100) return cell * 0.43;
    if (value < 1000) return cell * 0.35;
    return cell * 0.28;
  }

  static TextPainter _label(int value, double fontSize) {
    final key = (value, (fontSize * 4).round());
    return _labels.putIfAbsent(key, () {
      if (_labels.length > 400) _labels.clear();
      return TextPainter(
        text: TextSpan(
          text: '$value',
          style: fredoka(
            fontSize,
            weight: FontWeight.w700,
            color: AppColors.tileText,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  static void emptySlot(Canvas canvas, Rect rect) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radiusFor(rect.width))),
      Paint()..color = AppColors.surface2,
    );
  }

  /// Draws a value tile. [scale] scales around the centre; [opacity] fades the
  /// whole tile; [ring] draws the white "will clear" outline; [dashed] draws
  /// the dashed ghost border.
  static void tile(
    Canvas canvas,
    Rect rect,
    int value,
    TilePalette palette, {
    double scale = 1,
    double opacity = 1,
    bool ring = false,
    Color ringColor = AppColors.text,
    bool dashed = false,
    double flash = 0,
  }) {
    if (scale <= 0.01 || opacity <= 0.01) return;
    final cell = rect.width;
    final r = rect.center;
    final scaled = Rect.fromCenter(
      center: r,
      width: rect.width * scale,
      height: rect.height * scale,
    );
    final radius = Radius.circular(radiusFor(cell) * scale);
    final rrect = RRect.fromRectAndRadius(scaled, radius);

    if (ring) {
      canvas.drawRRect(
        rrect.inflate(2),
        Paint()..color = ringColor.withValues(alpha: opacity),
      );
    }
    final fill = palette.forValue(value);
    // Chunky 3D look: a darker lip under the tile, the face, a soft shine.
    final lip = cell * 0.07 * scale;
    final face = RRect.fromRectAndRadius(
      Rect.fromLTRB(scaled.left, scaled.top, scaled.right, scaled.bottom - lip),
      radius,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Color.lerp(
          fill,
          const Color(0xFF000000),
          0.28,
        )!.withValues(alpha: opacity),
    );
    canvas.drawRRect(face, Paint()..color = fill.withValues(alpha: opacity));
    final shine = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        face.left + cell * 0.12 * scale,
        face.top + cell * 0.08 * scale,
        face.right - cell * 0.12 * scale,
        face.top + face.height * 0.36,
      ),
      Radius.circular(cell * 0.12 * scale),
    );
    canvas.drawRRect(
      shine,
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.22 * opacity),
    );
    if (flash > 0) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = AppColors.text.withValues(
            alpha: flash.clamp(0, 1) * opacity,
          ),
      );
    }
    if (dashed) _dashedRRect(canvas, rrect.deflate(1), AppColors.text, 2);

    final label = _label(value, fontFor(cell, value));
    canvas.save();
    canvas.translate(r.dx, r.dy - lip / 2);
    if (scale != 1) canvas.scale(scale);
    if (opacity < 1) {
      canvas.saveLayer(
        Rect.fromCenter(
          center: Offset.zero,
          width: label.width + 4,
          height: label.height + 4,
        ),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    }
    label.paint(canvas, Offset(-label.width / 2, -label.height / 2));
    if (opacity < 1) canvas.restore();
    canvas.restore();
  }

  static void _dashedRRect(
    Canvas canvas,
    RRect rrect,
    Color color,
    double width,
  ) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = Path()..addRRect(rrect);
    canvas.drawPath(dashPath(path, dash: 4, gap: 3), paint);
  }

  static Path dashPath(
    Path source, {
    required double dash,
    required double gap,
  }) {
    final out = Path();
    for (final ui.PathMetric m in source.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        out.addPath(m.extractPath(d, d + dash), Offset.zero);
        d += dash + gap;
      }
    }
    return out;
  }
}
