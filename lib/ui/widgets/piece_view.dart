import 'package:flutter/widgets.dart';
import 'package:merge_blast_engine/engine.dart';

import '../theme/colors.dart';
import 'tile_paint.dart';

/// Draws a piece at a given cell size (tray, drag).
class PieceView extends StatelessWidget {
  const PieceView({
    super.key,
    required this.piece,
    required this.cell,
    required this.gap,
    required this.palette,
    this.opacity = 1,
  });

  final Piece piece;
  final double cell;
  final double gap;
  final TilePalette palette;
  final double opacity;

  static Size sizeFor(PieceShape s, double cell, double gap) => Size(
    s.width * cell + (s.width - 1) * gap,
    s.height * cell + (s.height - 1) * gap,
  );

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: sizeFor(piece.shape, cell, gap),
    painter: _PiecePainter(piece, cell, gap, palette, opacity),
  );
}

class _PiecePainter extends CustomPainter {
  _PiecePainter(this.piece, this.cell, this.gap, this.palette, this.opacity);

  final Piece piece;
  final double cell, gap, opacity;
  final TilePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    for (var k = 0; k < piece.shape.size; k++) {
      final (r, c) = piece.shape.cells[k];
      final rect = Rect.fromLTWH(
        c * (cell + gap),
        r * (cell + gap),
        cell,
        cell,
      );
      TilePaint.tile(canvas, rect, piece.values[k], palette, opacity: opacity);
    }
  }

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.piece != piece ||
      old.cell != cell ||
      old.opacity != opacity ||
      old.palette != palette;
}

/// Rounded rectangle with a dashed outline (used tray slot).
class DashedBox extends StatelessWidget {
  const DashedBox({
    super.key,
    required this.radius,
    this.color = AppColors.outline,
    this.child,
  });

  final double radius;
  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashedPainter(radius, color),
    child: child ?? const SizedBox.expand(),
  );
}

class _DashedPainter extends CustomPainter {
  _DashedPainter(this.radius, this.color);
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      Radius.circular(radius),
    );
    final path = TilePaint.dashPath(Path()..addRRect(rrect), dash: 6, gap: 5);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_DashedPainter old) =>
      old.radius != radius || old.color != color;
}
