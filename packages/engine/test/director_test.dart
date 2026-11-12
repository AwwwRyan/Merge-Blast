import 'dart:convert';

import 'package:merge_blast_engine/engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const _late = (score: 40000, timeMs: 15 * 60 * 1000);

void main() {
  const config = DifficultyConfig();
  const director = DifficultyDirector(config);

  List<Piece> dealMany(
    DifficultyDirector d, {
    required Grid grid,
    required int score,
    required int timeMs,
    int sets = 4000,
    int seed = 1,
    DealMode mode = DealMode.normal,
  }) {
    final rng = Rng(seed);
    return [
      for (var i = 0; i < sets; i++)
        ...d.deal(grid: grid, score: score, playTimeMs: timeMs, rng: rng, mode: mode),
    ];
  }

  Map<int, double> valueShares(List<Piece> pieces) {
    final counts = <int, int>{};
    var total = 0;
    for (final p in pieces) {
      for (final v in p.values) {
        counts[v] = (counts[v] ?? 0) + 1;
        total++;
      }
    }
    return {for (final e in counts.entries) e.key: e.value / total};
  }

  double avgSize(List<Piece> pieces) =>
      pieces.fold<int>(0, (a, p) => a + p.shape.size) / pieces.length;

  group('phases', () {
    test('early while under 2 minutes, even with a high score', () {
      final ctx = director.context(grid: Grid.empty(), score: 9000, playTimeMs: 60000);
      expect(ctx.phase, GamePhase.early);
      expect(ctx.rampLevel, 0);
    });

    test('early while below the score threshold, even after 2 minutes', () {
      final ctx = director.context(grid: Grid.empty(), score: 900, playTimeMs: 600000);
      expect(ctx.phase, GamePhase.early);
    });

    test('ramp level grows linearly with score and caps at 1', () {
      double ramp(int score) =>
          director.context(grid: Grid.empty(), score: score, playTimeMs: 600000).rampLevel;
      expect(ramp(config.rampStartScore), 0);
      expect(ramp((config.rampStartScore + config.rampEndScore) ~/ 2), closeTo(0.5, 0.001));
      expect(ramp(config.rampEndScore), 1);
      expect(ramp(config.rampEndScore * 3), 1);
    });
  });

  group('number weights', () {
    test('start around 60/30/10 for 2/4/8', () {
      final s = valueShares(dealMany(director, grid: Grid.empty(), score: 0, timeMs: 0));
      expect(s[2], closeTo(0.60, 0.02));
      expect(s[4], closeTo(0.30, 0.02));
      expect(s[8], closeTo(0.10, 0.02));
    });

    test('shift toward higher numbers late in the run', () {
      final s = valueShares(dealMany(director, grid: Grid.empty(), score: _late.score, timeMs: _late.timeMs));
      expect(s[2], closeTo(0.45, 0.02));
      expect(s[4], closeTo(0.35, 0.02));
      expect(s[8], closeTo(0.20, 0.02));
    });

    test('values are only ever 2, 4 or 8', () {
      final pieces = dealMany(director, grid: Grid.empty(), score: _late.score, timeMs: _late.timeMs, sets: 500);
      expect(pieces.expand((p) => p.values).toSet(), {2, 4, 8});
    });
  });

  group('shapes', () {
    test('early game deals smaller pieces than late game', () {
      final early = avgSize(dealMany(director, grid: Grid.empty(), score: 0, timeMs: 0));
      final mid = avgSize(dealMany(director, grid: Grid.empty(), score: config.rampStartScore + 500, timeMs: 600000));
      final late = avgSize(dealMany(director, grid: Grid.empty(), score: _late.score, timeMs: _late.timeMs));
      expect(early, lessThan(mid));
      expect(mid, lessThan(late));
      expect(late - early, greaterThan(0.4));
    });

    test('awkward shapes (T, L, S/Z) are rare early and common late', () {
      double awkward(List<Piece> ps) =>
          ps.where((p) => const {ShapeFamily.tee, ShapeFamily.ell, ShapeFamily.skew}
              .contains(p.shape.family)).length /
          ps.length;
      final early = awkward(dealMany(director, grid: Grid.empty(), score: 0, timeMs: 0));
      final late = awkward(dealMany(director, grid: Grid.empty(), score: _late.score, timeMs: _late.timeMs));
      expect(early, lessThan(0.15));
      expect(late, greaterThan(0.35));
    });

    test('every shape in the catalogue can be dealt', () {
      final ids = dealMany(director, grid: Grid.empty(), score: _late.score, timeMs: _late.timeMs)
          .map((p) => p.shape.id)
          .toSet();
      expect(ids, Shapes.all.map((s) => s.id).toSet());
    });
  });

  group('fit bias', () {
    double fitRate(List<Piece> ps, Grid g) =>
        ps.where((p) => g.fitsAnywhere(p.shape)).length / ps.length;

    test('early game favours pieces that fit', () {
      final g = sparseHolesGrid();
      // Early vs late, both with the mercy rule switched off.
      const noMercy = DifficultyDirector(DifficultyConfig(mercyFillThreshold: 1.0));
      final early = fitRate(dealMany(noMercy, grid: g, score: 0, timeMs: 0, sets: 1500), g);
      final late = fitRate(dealMany(noMercy, grid: g, score: _late.score, timeMs: _late.timeMs, sets: 1500), g);
      expect(early, greaterThan(late + 0.3));
    });

    test('never alters a piece that already fits', () {
      // On an empty board every piece fits, so a deal must be exactly three
      // plain random draws from the same RNG.
      const d = DifficultyDirector(DifficultyConfig(earlyFitChance: 1.0));
      for (var seed = 0; seed < 200; seed++) {
        final a = Rng(seed), b = Rng(seed);
        final dealt = d.deal(grid: Grid.empty(), score: 0, playTimeMs: 0, rng: a);
        final ctx = d.context(grid: Grid.empty(), score: 0, playTimeMs: 0);
        final plain = [for (var i = 0; i < 3; i++) d.randomPiece(ctx, b)];
        expect(dealt, plain);
      }
    });

    test('with all bias off, deals are pure weighted random draws', () {
      const d = DifficultyDirector(DifficultyConfig(
        earlyFitChance: 0,
        midFitChance: 0,
        lateFitChance: 0,
        mercyFillThreshold: 1.0,
      ));
      final g = sparseHolesGrid();
      for (var seed = 0; seed < 200; seed++) {
        final a = Rng(seed), b = Rng(seed);
        final dealt = d.deal(grid: g, score: _late.score, playTimeMs: _late.timeMs, rng: a);
        final ctx = d.context(grid: g, score: _late.score, playTimeMs: _late.timeMs);
        expect(dealt, [for (var i = 0; i < 3; i++) d.randomPiece(ctx, b)]);
      }
    });
  });

  group('mercy rule', () {
    test('activates above 65% fill', () {
      final crowded = director.context(grid: sparseHolesGrid(), score: _late.score, playTimeMs: _late.timeMs);
      expect(sparseHolesGrid().fillRatio, greaterThan(0.65));
      expect(crowded.mercyActive, isTrue);
      expect(crowded.fitChance, greaterThanOrEqualTo(config.mercyFitChance));
      expect(crowded.lineChance, config.mercyLineChance);

      final roomy = director.context(grid: Grid.empty(), score: _late.score, playTimeMs: _late.timeMs);
      expect(roomy.mercyActive, isFalse);
      expect(roomy.lineChance, 0);
    });

    test('raises the share of pieces that fit on a crowded board', () {
      final g = sparseHolesGrid();
      const noMercy = DifficultyDirector(DifficultyConfig(mercyFillThreshold: 1.0));
      double rate(DifficultyDirector d) {
        final ps = dealMany(d, grid: g, score: _late.score, timeMs: _late.timeMs, sets: 2000);
        return ps.where((p) => g.fitsAnywhere(p.shape)).length / ps.length;
      }

      final withMercy = rate(director), without = rate(noMercy);
      expect(withMercy, greaterThan(without + 0.15),
          reason: 'mercy $withMercy vs none $without');
    });

    // Row 0 misses only (0,0); a 2 or 8 there completes it, a 4 merges with
    // its 4-neighbours and breaks the row.
    Grid oneHoleRow() => gridWhere((r, c) => r == 0 ? c != 0 : !(c == r || c == (r + 4) % 8));

    test('canCompleteLine simulates merges', () {
      final g = oneHoleRow();
      expect(director.canCompleteLine(g, dot(2)), isTrue);
      expect(director.canCompleteLine(g, dot(8)), isTrue);
      expect(director.canCompleteLine(g, dot(4)), isFalse);
      expect(director.canCompleteLine(g, piece('dom_h', [2, 8])), isFalse);
    });

    test('raises the chance that a set can complete a line', () {
      final g = oneHoleRow();
      expect(g.fillRatio, greaterThan(0.65));
      const noMercy = DifficultyDirector(DifficultyConfig(mercyFillThreshold: 1.0));
      double rate(DifficultyDirector d) {
        final rng = Rng(3);
        var hits = 0;
        const sets = 2000;
        for (var i = 0; i < sets; i++) {
          final set = d.deal(grid: g, score: _late.score, playTimeMs: _late.timeMs, rng: rng);
          if (set.any((p) => d.canCompleteLine(g, p))) hits++;
        }
        return hits / sets;
      }

      final withMercy = rate(director), without = rate(noMercy);
      expect(withMercy, greaterThan(without + 0.1), reason: 'mercy $withMercy vs none $without');
    });
  });

  group('guaranteed modes', () {
    test('reward and revive deals always fit when anything can', () {
      final g = sparseHolesGrid();
      for (final mode in [DealMode.reward, DealMode.revive]) {
        final ps = dealMany(director, grid: g, score: _late.score, timeMs: _late.timeMs, sets: 500, mode: mode);
        expect(ps.every((p) => g.fitsAnywhere(p.shape)), isTrue, reason: '$mode');
      }
    });
  });

  test('deterministic for a given seed and state', () {
    final g = sparseHolesGrid();
    final a = director.deal(grid: g, score: 5000, playTimeMs: 300000, rng: Rng(77));
    final b = director.deal(grid: g, score: 5000, playTimeMs: 300000, rng: Rng(77));
    expect(a, b);
  });

  group('config', () {
    test('partial JSON overrides only the given keys', () {
      final c = DifficultyConfig.fromJson({
        'mercyFillThreshold': 0.7,
        'startNumberWeights': [50, 35, 15],
        'lateFamilyWeights': {'skew': 20},
        'unknownKey': true,
        'maxRerolls': 'oops',
      });
      expect(c.mercyFillThreshold, 0.7);
      expect(c.startNumberWeights, [50, 35, 15]);
      expect(c.lateFamilyWeights[ShapeFamily.skew], 20);
      expect(c.lateFamilyWeights[ShapeFamily.dot], config.lateFamilyWeights[ShapeFamily.dot]);
      expect(c.maxRerolls, config.maxRerolls);
      expect(c.pointsPerLine, 100);
    });

    test('round trips through JSON', () {
      final json = jsonEncode(config.toJson());
      final back = DifficultyConfig.fromJson((jsonDecode(json) as Map).cast<String, Object?>());
      expect(jsonEncode(back.toJson()), json);
    });

    test('engine uses pointsPerLine from config', () {
      final engine = GameEngine(config: const DifficultyConfig(pointsPerLine: 50));
      final s = stateWith(gridWhere((r, c) => r == 0 && c != 7), [dot(4), null, dot(2)]);
      expect(engine.place(s, 0, 0, 7).points, 50);
    });
  });
}
