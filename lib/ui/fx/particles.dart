import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class _Particle {
  _Particle({
    required this.pos,
    required this.vel,
    required this.color,
    required this.size,
    required this.life,
    required this.confetti,
    required this.spin,
  });

  Offset pos;
  Offset vel;
  final Color color;
  final double size;
  final double life;
  final bool confetti;
  final double spin;
  double age = 0;
  double angle = 0;
}

/// Lightweight particle system: one ticker, one painter, capped count.
/// Only ticks while particles are alive.
class ParticleController extends ChangeNotifier {
  ParticleController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  static const _max = 450;
  static const _gravity = 900.0; // px/s²

  late final Ticker _ticker;
  final List<_Particle> _ps = [];
  final _rng = math.Random();
  Duration _last = Duration.zero;

  List<_Particle> get _alive => _ps;

  /// Radial burst of square sparks (tile pops, line clears).
  void burst(
    Offset at,
    Color color, {
    int count = 10,
    double speed = 260,
    double size = 7,
  }) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * math.pi * 2;
      final v = speed * (0.45 + _rng.nextDouble() * 0.75);
      _add(
        _Particle(
          pos: at,
          vel: Offset(math.cos(a) * v, math.sin(a) * v - speed * 0.35),
          color: color,
          size: size * (0.6 + _rng.nextDouble() * 0.6),
          life: 0.45 + _rng.nextDouble() * 0.3,
          confetti: false,
          spin: 0,
        ),
      );
    }
  }

  /// Confetti rain across [area] (new best).
  void confetti(Rect area, List<Color> colors, {int count = 120}) {
    for (var i = 0; i < count; i++) {
      _add(
        _Particle(
          pos: Offset(
            area.left + _rng.nextDouble() * area.width,
            area.top - _rng.nextDouble() * 60,
          ),
          vel: Offset(
            (_rng.nextDouble() - 0.5) * 220,
            -120 - _rng.nextDouble() * 380,
          ),
          color: colors[_rng.nextInt(colors.length)],
          size: 7 + _rng.nextDouble() * 6,
          life: 1.6 + _rng.nextDouble() * 0.9,
          confetti: true,
          spin: (_rng.nextDouble() - 0.5) * 14,
        ),
      );
    }
  }

  void _add(_Particle p) {
    if (_ps.length >= _max) _ps.removeAt(0);
    _ps.add(p);
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    for (final p in _ps) {
      p.age += dt;
      final drag = p.confetti ? 0.985 : 0.96;
      p.vel = Offset(
        p.vel.dx * drag,
        p.vel.dy * drag + _gravity * (p.confetti ? 0.35 : 1) * dt,
      );
      p.pos += p.vel * dt;
      p.angle += p.spin * dt;
    }
    _ps.removeWhere((p) => p.age >= p.life);
    if (_ps.isEmpty) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Full-screen, non-interactive layer that draws a [ParticleController].
class ParticleLayer extends StatelessWidget {
  const ParticleLayer({super.key, required this.controller});

  final ParticleController controller;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _ParticlePainter(controller),
        size: Size.infinite,
      ),
    ),
  );
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.c) : super(repaint: c);

  final ParticleController c;
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in c._alive) {
      final t = p.age / p.life;
      final fade = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
      _paint.color = p.color.withValues(alpha: fade.clamp(0.0, 1.0));
      if (p.confetti) {
        canvas.save();
        canvas.translate(p.pos.dx, p.pos.dy);
        canvas.rotate(p.angle);
        // Squash horizontally as it "flips".
        final w = p.size * (0.35 + 0.65 * math.cos(p.angle * 1.7).abs());
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: w, height: p.size * 0.6),
          _paint,
        );
        canvas.restore();
      } else {
        final s = p.size * (1 - 0.5 * t);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p.pos, width: s, height: s),
            Radius.circular(s * 0.3),
          ),
          _paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => false;
}

/// Decaying shake offset for big combos.
class ShakeController extends ChangeNotifier {
  ShakeController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  double _amp = 0;
  double _t = 0;
  static const _dur = 0.35;

  Offset offset = Offset.zero;

  void shake(double amplitude) {
    _amp = math.max(_amp * (1 - _t / _dur), amplitude);
    _t = 0;
    if (_ticker.isActive) _ticker.stop();
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    _t = elapsed.inMicroseconds / 1e6;
    if (_t >= _dur) {
      _ticker.stop();
      offset = Offset.zero;
      _amp = 0;
    } else {
      final k = _amp * (1 - _t / _dur);
      offset = Offset(math.sin(_t * 62) * k, math.cos(_t * 47) * k * 0.6);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
