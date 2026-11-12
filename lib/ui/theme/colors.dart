import 'package:flutter/painting.dart';

/// App-wide colours, taken from the design mockups.
abstract final class AppColors {
  static const bg = Color(0xFF14162B);
  static const surface = Color(0xFF1F2240);
  static const surface2 = Color(0xFF2A2E55);
  static const outline = Color(0xFF4A4E7A);
  static const text = Color(0xFFF4F1FF);
  static const textMuted = Color(0xFFA9A6C9);
  static const tileText = Color(0xFF10122A);
  static const accent = Color(0xFFFFC857);
  static const accentShadow = Color(0xFFB8871F);
  static const scrim = Color(0xCC0B0C1A);
}

/// A tile colour palette. Themes (unlocked with coins) are palettes.
class TilePalette {
  const TilePalette({
    required this.id,
    required this.name,
    required this.price,
    required this.colors,
    this.linear = false,
  });

  final String id;
  final String name;
  final int price;

  /// Colours for 2, 4, 8, 16, 32, 64, 128 and 256+ (8 entries).
  final List<Color> colors;

  /// Maths modes: tiles 1–9 map straight onto the palette (1 → first colour)
  /// instead of by powers of two.
  final bool linear;

  TilePalette asLinear() => linear
      ? this
      : TilePalette(
          id: id,
          name: name,
          price: price,
          colors: colors,
          linear: true,
        );

  Color forValue(int value) {
    if (linear) return colors[(value - 1).clamp(0, 1 << 20) % colors.length];
    if (value <= 1) return colors.first;
    // log2(value) - 1 → 2:0, 4:1, ... 256+: 7
    final i = value.bitLength - 2;
    return colors[i.clamp(0, colors.length - 1)];
  }
}

abstract final class TilePalettes {
  static const classic = TilePalette(
    id: 'classic',
    name: 'Classic',
    price: 0,
    colors: [
      Color(0xFF7FA8FF), // 2
      Color(0xFF4FD1C5), // 4
      Color(0xFF6BD68A), // 8
      Color(0xFFFFC857), // 16
      Color(0xFFFF9F5A), // 32
      Color(0xFFFF7A9A), // 64
      Color(0xFFB59BFF), // 128
      Color(0xFFF4F1FF), // 256+
    ],
  );

  // All palettes stay bright so the dark #10122A numbers stay readable.
  static const List<TilePalette> all = [
    classic,
    TilePalette(
      id: 'ocean',
      name: 'Ocean',
      price: 300,
      colors: [
        Color(0xFFA0E7FF),
        Color(0xFF6FD3F2),
        Color(0xFF4FD1C5),
        Color(0xFF7FE3B8),
        Color(0xFF9FB8FF),
        Color(0xFFB9A6FF),
        Color(0xFFFFD580),
        Color(0xFFEAF8FF),
      ],
    ),
    TilePalette(
      id: 'sunset',
      name: 'Sunset',
      price: 300,
      colors: [
        Color(0xFFFFD6A5),
        Color(0xFFFFB385),
        Color(0xFFFF9A76),
        Color(0xFFFF8F8F),
        Color(0xFFFF7FA8),
        Color(0xFFE88BD8),
        Color(0xFFC9A0FF),
        Color(0xFFFFF4E0),
      ],
    ),
    TilePalette(
      id: 'forest',
      name: 'Forest',
      price: 600,
      colors: [
        Color(0xFFB8E07A),
        Color(0xFF8FD694),
        Color(0xFF6CCB9C),
        Color(0xFFE3C770),
        Color(0xFFE8A46A),
        Color(0xFFD99A7F),
        Color(0xFFB7C98A),
        Color(0xFFF2F0E1),
      ],
    ),
    TilePalette(
      id: 'candy',
      name: 'Candy',
      price: 600,
      colors: [
        Color(0xFFFFC2E2),
        Color(0xFFFFB3C6),
        Color(0xFFFFD59E),
        Color(0xFFC1F0B5),
        Color(0xFFA8E6FF),
        Color(0xFFC9B6FF),
        Color(0xFFFF9FD2),
        Color(0xFFFFF3FA),
      ],
    ),
    TilePalette(
      id: 'neon',
      name: 'Neon',
      price: 900,
      colors: [
        Color(0xFF5CF2FF),
        Color(0xFF7CFF8A),
        Color(0xFFF7FF5C),
        Color(0xFFFFB65C),
        Color(0xFFFF6FD8),
        Color(0xFFB98CFF),
        Color(0xFF62A8FF),
        Color(0xFFFFFFFF),
      ],
    ),
  ];

  static TilePalette byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => classic);
}
