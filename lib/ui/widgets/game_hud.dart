import 'package:flutter/material.dart';

import 'package:merge_blast_engine/engine.dart';

import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';

/// Crown outline from the mockup (24×24 viewBox: M3 18h18l-2-11-5 4-2-6-2 6-5-4z).
class CrownIcon extends StatelessWidget {
  const CrownIcon({
    super.key,
    required this.size,
    this.color = AppColors.accent,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _CrownPainter(color));
}

class _CrownPainter extends CustomPainter {
  _CrownPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final p = Path()
      ..moveTo(3 * k, 18 * k)
      ..lineTo(21 * k, 18 * k)
      ..lineTo(19 * k, 7 * k)
      ..lineTo(14 * k, 11 * k)
      ..lineTo(12 * k, 5 * k)
      ..lineTo(10 * k, 11 * k)
      ..lineTo(5 * k, 7 * k)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CrownPainter old) => old.color != color;
}

/// Score (44, w700) with the best score underneath and, once past 70% of
/// the best, a progress bar toward it.
class ScoreHeader extends StatelessWidget {
  const ScoreHeader({
    super.key,
    required this.score,
    required this.best,
    required this.progress,
    required this.gapToBest,
    required this.beatBest,
    required this.d,
  });

  final int score;
  final int best;
  final double? progress;
  final int gapToBest;
  final bool beatBest;
  final Dims d;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CountingText(
          value: score,
          style: fredoka(d(44), weight: FontWeight.w700, height: 1),
        ),
        SizedBox(height: d(4)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CrownIcon(size: d(16)),
            SizedBox(width: d(6)),
            Text(
              formatScore(best),
              style: fredoka(
                d(14),
                weight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        SizedBox(height: d(6)),
        SizedBox(
          height: d(16),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
              child: FadeTransition(opacity: a, child: child),
            ),
            child: beatBest
                ? Text(
                    'NEW BEST!',
                    key: const ValueKey('beat'),
                    style: fredoka(
                      d(13),
                      weight: FontWeight.w700,
                      color: AppColors.accent,
                      letterSpacing: 1,
                    ),
                  )
                : progress == null
                ? const SizedBox.shrink(key: ValueKey('none'))
                : _BestBar(
                    key: const ValueKey('bar'),
                    progress: progress!,
                    gap: gapToBest,
                    d: d,
                  ),
          ),
        ),
      ],
    );
  }
}

class _BestBar extends StatelessWidget {
  const _BestBar({
    super.key,
    required this.progress,
    required this.gap,
    required this.d,
  });

  final double progress;
  final int gap;
  final Dims d;

  @override
  Widget build(BuildContext context) {
    final w = d(120);
    return Semantics(
      label: '${formatScore(gap)} points to beat your best',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: w,
            height: d(6),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(d(3)),
            ),
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (context, p, _) => Container(
                width: w * p,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(d(3)),
                ),
              ),
            ),
          ),
          SizedBox(width: d(8)),
          Text(
            '${formatScore(gap)} to beat',
            style: fredoka(
              d(12),
              weight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Counts up to the new score instead of jumping.
class _CountingText extends StatefulWidget {
  const _CountingText({required this.value, required this.style});

  final int value;
  final TextStyle style;

  @override
  State<_CountingText> createState() => _CountingTextState();
}

class _CountingTextState extends State<_CountingText> {
  late int _from = widget.value;

  @override
  void didUpdateWidget(_CountingText old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _from = old.value;
  }

  @override
  Widget build(BuildContext context) {
    final up = widget.value >= _from;
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.value),
      tween: Tween(
        begin: up ? _from.toDouble() : widget.value.toDouble(),
        end: widget.value.toDouble(),
      ),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          Text(formatScore(v.round()), style: widget.style),
    );
  }
}

/// "COMBO ×N" pill. Reserves its height so the board never jumps.
class ComboPill extends StatelessWidget {
  const ComboPill({super.key, required this.multiplier, required this.d});

  /// Multiplier the next line clear will use; hidden below 2.
  final int multiplier;
  final Dims d;

  @override
  Widget build(BuildContext context) {
    final visible = multiplier >= 2;
    return SizedBox(
      height: d(30),
      child: Center(
        child: AnimatedScale(
          scale: visible ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          curve: visible ? Curves.easeOutBack : Curves.easeIn,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(multiplier),
            tween: Tween(begin: 1.25, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.elasticOut,
            builder: (context, s, child) =>
                Transform.scale(scale: s, child: child),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: d(16), vertical: d(6)),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'COMBO ×${visible ? multiplier : 2}',
                style: fredoka(
                  d(15),
                  weight: FontWeight.w700,
                  color: AppColors.tileText,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Target modes: "× MAKE 12". Bounces whenever the target changes.
class TargetPill extends StatelessWidget {
  const TargetPill({
    super.key,
    required this.op,
    required this.target,
    required this.d,
  });

  final MathOp op;
  final int target;
  final Dims d;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Target: make $target using ${op.name}',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(target),
        tween: Tween(begin: 1.35, end: 1),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (context, s, child) => Transform.scale(scale: s, child: child),
        child: Container(
          padding: EdgeInsets.fromLTRB(d(6), d(3), d(16), d(3)),
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.accent, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: d(22),
                height: d(22),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  op.symbol,
                  style: fredoka(
                    d(15),
                    weight: FontWeight.w700,
                    color: AppColors.tileText,
                    height: 1,
                  ),
                ),
              ),
              SizedBox(width: d(8)),
              Text(
                'MAKE $target',
                style: fredoka(
                  d(15),
                  weight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
