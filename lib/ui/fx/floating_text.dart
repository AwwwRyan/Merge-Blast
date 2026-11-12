import 'package:flutter/widgets.dart';

/// A "+score" label that pops in, floats up and fades out, then calls [onDone].
class FloatingText extends StatelessWidget {
  const FloatingText({
    super.key,
    required this.position,
    required this.text,
    required this.style,
    required this.rise,
    required this.onDone,
    this.duration = const Duration(milliseconds: 900),
  });

  final Offset position;
  final String text;
  final TextStyle style;
  final double rise;
  final VoidCallback onDone;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: duration,
            onEnd: onDone,
            builder: (context, t, child) {
              final pop = t < 0.18
                  ? Curves.easeOutBack.transform(t / 0.18)
                  : 1.0;
              final fade = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
              return Transform.translate(
                offset: Offset(0, -rise * Curves.easeOutCubic.transform(t)),
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.scale(scale: 0.6 + 0.4 * pop, child: child),
                ),
              );
            },
            child: Text(
              text,
              style: style.copyWith(
                shadows: const [
                  Shadow(
                    color: Color(0x99000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Holds the live floating labels. Spawning only rebuilds this layer.
class FloatLayer extends StatefulWidget {
  const FloatLayer({super.key});

  @override
  State<FloatLayer> createState() => FloatLayerState();
}

class FloatLayerState extends State<FloatLayer> {
  final List<(int, Offset, String, TextStyle, double)> _items = [];
  int _next = 0;

  void spawn(Offset at, String text, TextStyle style, double rise) {
    if (!mounted) return;
    setState(() {
      if (_items.length > 24) _items.removeAt(0);
      _items.add((_next++, at, text, style, rise));
    });
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (id, at, text, style, rise) in _items)
          FloatingText(
            key: ValueKey(id),
            position: at,
            text: text,
            style: style,
            rise: rise,
            onDone: () {
              if (mounted) {
                setState(() => _items.removeWhere((e) => e.$1 == id));
              }
            },
          ),
      ],
    ),
  );
}
