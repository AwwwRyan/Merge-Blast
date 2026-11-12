import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';

import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';
import 'buttons.dart';

/// Coin from the mockup: yellow disc with a navy inner ring.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _CoinPainter());
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final c = Offset(12 * k, 12 * k);
    canvas.drawCircle(c, 10 * k, Paint()..color = AppColors.accent);
    canvas.drawCircle(
      c,
      6 * k,
      Paint()
        ..color = AppColors.bg
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k,
    );
  }

  @override
  bool shouldRepaint(_CoinPainter old) => false;
}

/// Coin balance pill (Home, Themes).
class CoinPill extends StatelessWidget {
  const CoinPill({super.key, required this.coins, required this.d});

  final int coins;
  final Dims d;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${formatScore(coins)} coins',
    excludeSemantics: true,
    child: Container(
      padding: EdgeInsets.fromLTRB(d(8), d(8), d(14), d(8)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CoinIcon(size: d(24)),
          SizedBox(width: d(8)),
          Text(
            formatScore(coins),
            style: fredoka(d(16), weight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

/// Back button + centred title (+ optional trailing widget).
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    required this.d,
    this.trailing,
  });

  final String title;
  final Dims d;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: d.touch(44),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Text(title, style: fredoka(d(28), weight: FontWeight.w700)),
        Align(
          alignment: Alignment.centerLeft,
          child: IconSquareButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            d: d,
          ),
        ),
        if (trailing != null)
          Align(alignment: Alignment.centerRight, child: trailing),
      ],
    ),
  );
}

/// Small rounded value tile, coloured like the board tile (TOP TILE chip).
class TileChip extends StatelessWidget {
  const TileChip({
    super.key,
    required this.value,
    required this.palette,
    required this.d,
    this.fontSize = 18,
  });

  final int value;
  final TilePalette palette;
  final Dims d;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (value <= 0) {
      return Text(
        '—',
        style: fredoka(
          d(fontSize),
          weight: FontWeight.w700,
          color: AppColors.textMuted,
        ),
      );
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: d(12), vertical: d(4)),
      decoration: BoxDecoration(
        color: palette.forValue(value),
        borderRadius: BorderRadius.circular(d(10)),
      ),
      child: Text(
        '$value',
        style: fredoka(
          d(fontSize),
          weight: FontWeight.w700,
          color: AppColors.tileText,
        ),
      ),
    );
  }
}

/// Small caps label used above values ("BEST SCORE", "TOP TILE").
class CapsLabel extends StatelessWidget {
  const CapsLabel(this.text, {super.key, required this.d, this.size = 13});

  final String text;
  final Dims d;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: fredoka(
      d(size),
      weight: FontWeight.w600,
      color: AppColors.textMuted,
      letterSpacing: 1,
    ),
  );
}

/// Reserved 320×50 space for the banner ad. Only used on menu screens
/// (Home, Stats, Themes), never on gameplay. Stays empty when no ad loads,
/// so the layout never shifts.
class BannerSlot extends ConsumerWidget {
  const BannerSlot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ads = ref.watch(adServiceProvider);
    return SizedBox(
      width: 320,
      height: 50,
      child: ValueListenableBuilder<bool>(
        valueListenable: ads.adsReady,
        builder: (context, ready, _) => ready
            ? (ads.buildBanner() ?? const SizedBox.shrink())
            : const SizedBox.shrink(),
      ),
    );
  }
}

/// Stat tile for the Stats screen.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.d,
  });

  final String label;
  final Widget value;
  final Dims d;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: d(16), vertical: d(14)),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(d(18)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        CapsLabel(label, d: d, size: 12),
        SizedBox(height: d(6)),
        value,
      ],
    ),
  );
}

/// Fade + slight scale page transition.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 260),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  pageBuilder: (context, a, b) => page,
  transitionsBuilder: (context, a, b, child) {
    final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: c,
      child: ScaleTransition(
        scale: Tween(begin: 0.97, end: 1.0).animate(c),
        child: child,
      ),
    );
  },
);

/// Standard page frame: navy background, safe area, 24dp gutters, scaled dims.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({super.key, required this.builder, this.padding});

  final Widget Function(BuildContext context, Dims d) builder;
  final EdgeInsets Function(Dims d)? padding;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bg,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, c) {
          final d = Dims.fromSize(c.biggest);
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: d(390)),
              child: Padding(
                padding:
                    padding?.call(d) ??
                    EdgeInsets.fromLTRB(d(24), d(24), d(24), d(20)),
                child: builder(context, d),
              ),
            ),
          );
        },
      ),
    ),
  );
}
