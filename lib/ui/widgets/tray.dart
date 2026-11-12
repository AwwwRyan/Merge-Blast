import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:merge_blast_engine/engine.dart';

import '../theme/colors.dart';
import '../theme/dims.dart';
import 'piece_view.dart';

typedef TrayPointerDown = void Function(int slot, PointerDownEvent e);

/// The 3-slot piece tray. Cards are 112 tall, radius 16, 12 apart.
class Tray extends StatelessWidget {
  const Tray({
    super.key,
    required this.tray,
    required this.fits,
    required this.draggingSlot,
    required this.palette,
    required this.d,
    required this.onPointerDown,
    required this.onPointerMove,
    required this.onPointerUp,
    required this.onPointerCancel,
  });

  final List<Piece?> tray;
  final List<bool> fits;
  final int? draggingSlot;
  final TilePalette palette;
  final Dims d;
  final TrayPointerDown onPointerDown;
  final void Function(PointerMoveEvent) onPointerMove;
  final void Function(PointerUpEvent) onPointerUp;
  final void Function(PointerCancelEvent) onPointerCancel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) SizedBox(width: d(12)),
          Expanded(child: _animated(i, _slot(i))),
        ],
      ],
    );
  }

  /// New pieces shrink the old ones away, then pop in one after another
  /// (left to right) so the player clearly sees the tray change.
  Widget _animated(int i, Widget child) {
    final piece = tray[i];
    const base = 320;
    final delay = i * 110;
    final total = base + 3 * 110;
    final start = delay / total;
    return AnimatedSwitcher(
      duration: Duration(milliseconds: total),
      reverseDuration: const Duration(milliseconds: 180),
      switchInCurve: Interval(start, 1, curve: Curves.easeOutBack),
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (c, anim) => ScaleTransition(
        scale: anim,
        child: FadeTransition(opacity: anim, child: c),
      ),
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.center, children: [...previous, ?current]),
      child: KeyedSubtree(
        key: piece == null ? ValueKey('empty-$i') : ObjectKey(piece),
        child: child,
      ),
    );
  }

  Widget _slot(int i) {
    final piece = tray[i];
    final h = d(112);
    if (piece == null) {
      return SizedBox(
        height: h,
        child: DashedBox(radius: d(16)),
      );
    }
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => onPointerDown(i, e),
      onPointerMove: onPointerMove,
      onPointerUp: onPointerUp,
      onPointerCancel: onPointerCancel,
      child: Semantics(
        label:
            'Piece ${i + 1}, ${piece.shape.size} cells${fits[i] ? '' : ', does not fit'}',
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(d(16)),
          ),
          alignment: Alignment.center,
          child: draggingSlot == i
              ? null
              : LayoutBuilder(
                  builder: (context, c) {
                    final gap = d(3);
                    final pad = d(10);
                    final s = piece.shape;
                    final cell = math.min(
                      d(30),
                      math.min(
                        (c.maxWidth - 2 * pad - (s.width - 1) * gap) / s.width,
                        (h - 2 * pad - (s.height - 1) * gap) / s.height,
                      ),
                    );
                    return PieceView(
                      piece: piece,
                      cell: cell,
                      gap: gap,
                      palette: palette,
                      opacity: fits[i] ? 1 : 0.35,
                    );
                  },
                ),
        ),
      ),
    );
  }
}
