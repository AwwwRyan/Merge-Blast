import 'dart:convert';

import 'package:merge_blast_engine/engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

GameState targetState(GameMode mode, int target, List<List<int>> rows, List<Piece?> tray,
        {int combo = 0}) =>
    stateWith(Grid.fromValues(rows), tray, combo: combo).copyWith(mode: mode, target: target);

void main() {
  final engine = GameEngine();

  group('MathOp.matches', () {
    test('add', () {
      expect(MathOp.add.matches(3, 7, 10), isTrue);
      expect(MathOp.add.matches(7, 3, 10), isTrue);
      expect(MathOp.add.matches(5, 5, 10), isTrue);
      expect(MathOp.add.matches(4, 5, 10), isFalse);
    });

    test('subtract uses the larger value first', () {
      expect(MathOp.subtract.matches(9, 4, 5), isTrue);
      expect(MathOp.subtract.matches(4, 9, 5), isTrue);
      expect(MathOp.subtract.matches(4, 4, 0), isTrue);
      expect(MathOp.subtract.matches(6, 4, 5), isFalse);
    });

    test('multiply', () {
      expect(MathOp.multiply.matches(3, 4, 12), isTrue);
      expect(MathOp.multiply.matches(6, 2, 12), isTrue);
      expect(MathOp.multiply.matches(5, 2, 12), isFalse);
    });

    test('divide needs an exact whole result, either order', () {
      expect(MathOp.divide.matches(8, 2, 4), isTrue);
      expect(MathOp.divide.matches(2, 8, 4), isTrue);
      expect(MathOp.divide.matches(9, 2, 4), isFalse);
      expect(MathOp.divide.matches(7, 3, 2), isFalse);
      expect(MathOp.divide.matches(3, 3, 1), isTrue);
    });
  });

  group('target pops', () {
    test('Add: 3 dropped next to 7 with target 10 pops both', () {
      final rows = emptyRows()..[2][2] = 7;
      final s = targetState(GameMode.add, 10, rows, [dot(3), dot(1), null]);
      final r = engine.place(s, 0, 2, 3);
      expect(r.state.grid.filledCount, 0);
      final pop = r.events.single as PopEvent;
      expect((pop.a, pop.b), (Grid.index(2, 3), Grid.index(2, 2)));
      expect((pop.valueA, pop.valueB), (3, 7));
      expect(r.points, engine.config.pointsPerPop);
      expect(r.state.merges, 1);
    });

    test('equal neighbours do not double in a target mode', () {
      final rows = emptyRows()..[0][0] = 3;
      final s = targetState(GameMode.add, 10, rows, [dot(3), dot(1), null]);
      final r = engine.place(s, 0, 0, 1);
      expect(r.events, isEmpty);
      expect(r.state.grid.toValues()[0].take(2), [3, 3]);
    });

    test('each further pop in one placement scores more', () {
      // A [6,4] domino lands between a 4 (left) and a 6 (right): the newest
      // cell (4) pops with the 6, then the 6 pops with the old 4.
      final rows = emptyRows()
        ..[0][0] = 4
        ..[0][3] = 6;
      final s = targetState(GameMode.add, 10, rows, [piece('dom_h', [6, 4]), dot(1), null]);
      final r = engine.place(s, 0, 0, 1);
      final pops = r.events.whereType<PopEvent>().toList();
      expect(pops, hasLength(2));
      expect(pops.map((p) => p.points), [30, 60]);
      expect(r.state.grid.filledCount, 0);
    });

    test('Subtract, Multiply and Divide pop the right pairs', () {
      final cases = [
        (GameMode.subtract, 5, 9, 4),
        (GameMode.multiply, 12, 3, 4),
        (GameMode.multiply, 12, 2, 6),
        (GameMode.divide, 4, 8, 2),
        (GameMode.divide, 3, 3, 9),
      ];
      for (final (mode, target, existing, dropped) in cases) {
        final rows = emptyRows()..[4][4] = existing;
        final s = targetState(mode, target, rows, [dot(dropped), dot(dropped), null]);
        final r = engine.place(s, 0, 4, 5);
        expect(r.state.grid.filledCount, 0, reason: '$mode $existing,$dropped → $target');
      }
    });

    test('a pop can break a line that looked complete, and preview shows it', () {
      final rows = emptyRows();
      for (var c = 0; c < 7; c++) {
        rows[0][c] = 1; // 1+1 ≠ 10, nothing pops
      }
      rows[0][6] = 7;
      final s = targetState(GameMode.add, 10, rows, [dot(3), dot(1), null]);
      final p = engine.preview(s, 0, 0, 7);
      expect(p.rows, isEmpty);
      expect(p.combining, {Grid.index(0, 7), Grid.index(0, 6)});
      final r = engine.place(s, 0, 0, 7);
      expect(r.linesCleared, 0);
    });

    test('line clears still work and use the combo multiplier', () {
      final rows = emptyRows();
      for (var c = 0; c < 7; c++) {
        rows[0][c] = 1;
      }
      final s = targetState(GameMode.add, 10, rows, [dot(1), dot(1), null], combo: 1);
      final r = engine.place(s, 0, 0, 7);
      expect(r.linesCleared, 1);
      expect(r.points, 200);
    });
  });

  group('targets and dealing', () {
    test('new games start with an early target and in-range tile values', () {
      for (final mode in GameMode.values.where((m) => m.isTarget)) {
        for (var seed = 0; seed < 30; seed++) {
          final s = engine.newGame(seed: seed, mode: mode);
          expect(s.mode, mode);
          expect(engine.config.earlyTargets[mode.name], contains(s.target));
          for (final p in s.tray) {
            expect(p!.values.every(mode.tileValues.contains), isTrue);
          }
        }
      }
      expect(engine.newGame(seed: 1).target, 0, reason: 'classic has no target');
    });

    test('every target picked can be made from the tile values', () {
      final d = engine.director;
      for (final mode in GameMode.values.where((m) => m.isTarget)) {
        final rng = Rng(9);
        for (var i = 0; i < 300; i++) {
          final late = i.isOdd;
          final t = d.nextTarget(
            gameMode: mode,
            score: late ? 50000 : 0,
            playTimeMs: late ? 600000 : 0,
            rng: rng,
          );
          final ok = mode.tileValues.any((a) => mode.tileValues.any((b) => mode.op!.matches(a, b, t)));
          expect(ok, isTrue, reason: '$mode target $t');
        }
      }
    });

    test('numbers that can make the target are dealt more often', () {
      final d = engine.director;
      final rng = Rng(4);
      var useful = 0, total = 0;
      const usefulFor12 = {2, 3, 4, 6};
      for (var i = 0; i < 3000; i++) {
        for (final p in d.deal(
          grid: Grid.empty(),
          score: 0,
          playTimeMs: 0,
          rng: rng,
          gameMode: GameMode.multiply,
          target: 12,
        )) {
          for (final v in p.values) {
            total++;
            if (usefulFor12.contains(v)) useful++;
          }
        }
      }
      // 4 useful values at weight 4 vs 4 others at weight 1 → 80%.
      expect(useful / total, closeTo(0.8, 0.03));
    });

    test('the target only changes when a new tray is dealt', () {
      var s = engine.newGame(seed: 3, mode: GameMode.add);
      final t0 = s.target;
      var changedWithoutDeal = false;
      var sawDeal = false;
      final rng = Rng(1);
      for (var i = 0; i < 60 && !s.isGameOver; i++) {
        final moves = <(int, int, int)>[];
        for (var t = 0; t < 3; t++) {
          final p = s.tray[t];
          if (p == null) continue;
          for (final (r, c) in s.grid.validPositions(p.shape)) {
            moves.add((t, r, c));
          }
        }
        final (t, r, c) = moves[rng.nextInt(moves.length)];
        final res = engine.place(s, t, r, c);
        if (!res.dealtNewTray && res.state.target != s.target) changedWithoutDeal = true;
        if (res.dealtNewTray) sawDeal = true;
        s = res.state;
      }
      expect(changedWithoutDeal, isFalse);
      expect(sawDeal, isTrue);
      expect(t0, isPositive);
    });

    test('New pieces keeps the target; revive keeps mode and target', () {
      final s = engine.newGame(seed: 5, mode: GameMode.multiply);
      final r = engine.redealTray(s);
      expect(r.target, s.target);
      for (final p in r.tray) {
        expect(p!.values.every(GameMode.multiply.tileValues.contains), isTrue);
      }
      final over = r.copyWith(grid: sparseHolesGrid(), isGameOver: true);
      final rv = engine.revive(over).state;
      expect((rv.mode, rv.target), (GameMode.multiply, s.target));
    });
  });

  group('saves', () {
    test('mode and target round trip', () {
      final s = engine.newGame(seed: 8, mode: GameMode.divide);
      final back = GameState.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, Object?>());
      expect((back.mode, back.target), (GameMode.divide, s.target));
    });

    test('a v1 save (before modes existed) loads as classic', () {
      final json = engine.newGame(seed: 2).toJson()
        ..['version'] = 1
        ..remove('mode')
        ..remove('target');
      final back = GameState.fromJson(json);
      expect((back.mode, back.target), (GameMode.classic, 0));
    });
  });

  test('random playthroughs end correctly in every mode', () {
    for (final mode in GameMode.values) {
      for (var seed = 0; seed < 40; seed++) {
        var s = engine.newGame(seed: seed, mode: mode);
        final rng = Rng(seed + 100);
        var guard = 0;
        while (!s.isGameOver && guard++ < 2000) {
          final moves = <(int, int, int)>[];
          for (var t = 0; t < 3; t++) {
            final p = s.tray[t];
            if (p == null) continue;
            for (final (r, c) in s.grid.validPositions(p.shape)) {
              moves.add((t, r, c));
            }
          }
          final before = s.score;
          final (t, r, c) = moves[rng.nextInt(moves.length)];
          s = engine.place(s, t, r, c).state;
          s = engine.addPlayTime(s, 3000);
          expect(s.score, greaterThanOrEqualTo(before));
          expect(s.grid.fullRows(), isEmpty);
          expect(s.grid.fullCols(), isEmpty);
          expect(s.isGameOver, !engine.anyPieceFits(s));
          if (mode.isTarget) {
            for (final cell in s.grid.cells) {
              if (cell != null) expect(mode.tileValues, contains(cell.value));
            }
          }
        }
        expect(s.isGameOver, isTrue, reason: '$mode seed $seed should end');
      }
    }
  });
}
