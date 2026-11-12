import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:merge_blast_engine/engine.dart';

import '../../theme/colors.dart';
import '../tile_paint.dart';
import 'board_animator.dart';

/// Cell geometry inside the board panel's padding.
class BoardGeometry {
  BoardGeometry(this.size, this.gap)
    : cell = (size - gap * (Grid.size - 1)) / Grid.size;

  /// Inner width (= height) of the grid area.
  final double size;
  final double gap;
  final double cell;

  double get pitch => cell + gap;

  Rect cellRect(int index) => Rect.fromLTWH(
    Grid.colOf(index) * pitch,
    Grid.rowOf(index) * pitch,
    cell,
    cell,
  );

  Offset cellCentre(int index) => cellRect(index).center;
}

/// What the drag currently previews.
class GhostInfo {
  const GhostInfo({
    required this.cells,
    required this.rows,
    required this.cols,
    this.combining = const {},
  });

  static const none = GhostInfo(cells: {}, rows: {}, cols: {});

  /// Grid index → value.
  final Map<int, int> cells;
  final Set<int> rows;
  final Set<int> cols;

  /// Cells that would merge or pop (yellow outline).
  final Set<int> combining;

  bool highlights(int index) =>
      rows.contains(Grid.rowOf(index)) || cols.contains(Grid.colOf(index));

  bool combines(int index) => combining.contains(index);

  /// Outline colour for a cell: yellow if it combines, white if its line
  /// clears, none otherwise.
  Color? ringFor(int index) => combines(index)
      ? AppColors.accent
      : highlights(index)
      ? AppColors.text
      : null;
}

class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.animator,
    required this.geometry,
    required this.palette,
    required this.ghost,
  }) : super(repaint: animator);

  final BoardAnimator animator;
  final BoardGeometry geometry;
  final TilePalette palette;
  final GhostInfo ghost;

  static const _land = Curves.easeOutBack;

  @override
  void paint(Canvas canvas, Size size) {
    final a = animator;
    final g = geometry;
    final now = a.now;

    for (var i = 0; i < Grid.cellCount; i++) {
      TilePaint.emptySlot(canvas, g.cellRect(i));
    }

    // Merging tiles slide into their target.
    for (final s in a.slides) {
      final p = ((now - s.start) / BoardAnimator.slideDur).clamp(0.0, 1.0);
      if (p >= 1) continue;
      final from = g.cellRect(s.from), into = g.cellRect(s.into);
      final rect = Rect.lerp(from, into, Curves.easeIn.transform(p))!;
      TilePaint.tile(canvas, rect, s.value, palette, scale: 1 - 0.2 * p);
    }

    // Settled tiles (with land / merge pop).
    for (var i = 0; i < Grid.cellCount; i++) {
      final v = a.values[i];
      if (v == null) continue;
      var scale = 1.0;
      final land = a.landAt[i];
      if (land != null) {
        final p = ((now - land) / BoardAnimator.landDur).clamp(0.0, 1.0);
        scale = 0.6 + 0.4 * _land.transform(p);
      }
      final pop = a.popAt[i];
      if (pop != null) {
        final p = (now - pop) / BoardAnimator.popDur;
        if (p >= 0 && p < 1) {
          scale *= 1 + 0.22 * math.sin(math.pi * p) * (1 - 0.3 * p);
        }
      }
      TilePaint.tile(
        canvas,
        g.cellRect(i),
        v,
        palette,
        scale: scale,
        ring: ghost.ringFor(i) != null,
        ringColor: ghost.ringFor(i) ?? AppColors.text,
      );
    }

    // Line-clear sweep: tiles flash white and shrink away.
    for (final c in a.clears) {
      final rect = g.cellRect(c.index);
      final d = (now - c.start) / BoardAnimator.clearDur;
      if (d < 0) {
        TilePaint.tile(canvas, rect, c.value, palette, flash: 0.15);
      } else if (d < 1) {
        TilePaint.tile(
          canvas,
          rect,
          c.value,
          palette,
          scale: 1 - Curves.easeInBack.transform(d).clamp(0.0, 1.0),
          flash: 0.85 * (1 - d),
        );
      }
    }

    // Ghost preview.
    for (final e in ghost.cells.entries) {
      TilePaint.tile(
        canvas,
        g.cellRect(e.key),
        e.value,
        palette,
        opacity: 0.55,
        dashed: true,
        ring: ghost.ringFor(e.key) != null,
        ringColor: ghost.ringFor(e.key) ?? AppColors.text,
      );
    }
  }

  @override
  bool shouldRepaint(BoardPainter old) =>
      old.ghost != ghost ||
      old.palette != palette ||
      old.geometry.size != geometry.size;
}

/// The board panel: #1F2240, radius 18, padding 8 (mockup values × scale).
class BoardPanel extends StatelessWidget {
  const BoardPanel({
    super.key,
    required this.width,
    required this.scale,
    required this.animator,
    required this.palette,
    required this.ghost,
  });

  final double width;
  final double scale;
  final BoardAnimator animator;
  final TilePalette palette;
  final GhostInfo ghost;

  static double paddingFor(double s) => 8 * s;
  static double gapFor(double s) => 4 * s;

  BoardGeometry get geometry =>
      BoardGeometry(width - 2 * paddingFor(scale), gapFor(scale));

  @override
  Widget build(BuildContext context) {
    final geo = geometry;
    return Container(
      width: width,
      height: width,
      padding: EdgeInsets.all(paddingFor(scale)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18 * scale),
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(geo.size),
          painter: BoardPainter(
            animator: animator,
            geometry: geo,
            palette: palette,
            ghost: ghost,
          ),
          isComplex: true,
        ),
      ),
    );
  }
}
