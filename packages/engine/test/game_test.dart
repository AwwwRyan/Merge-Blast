import 'dart:convert';

import 'package:merge_blast_engine/engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  final engine = GameEngine();

  group('new game', () {
    test('starts empty with 3 pieces of 1–4 cells and values 2/4/8', () {
      final s = engine.newGame(seed: 42);
      expect(s.grid.filledCount, 0);
      expect(s.tray, hasLength(3));
      for (final p in s.tray) {
        expect(p, isNotNull);
        expect(p!.shape.size, inInclusiveRange(1, 4));
        expect(p.values.every((v) => const [2, 4, 8].contains(v)), isTrue);
      }
      expect(s.score, 0);
      expect(s.combo, 0);
      expect(s.isGameOver, isFalse);
      expect(engine.canUndo(s), isFalse);
    });

    test('same seed → same opening tray', () {
      expect(engine.newGame(seed: 7).tray, engine.newGame(seed: 7).tray);
    });
  });

  group('placement rules', () {
    test('rejects overlap, out of bounds and used slots', () {
      final rows = emptyRows()..[0][0] = 2;
      final s = stateWith(Grid.fromValues(rows), [dot(4), piece('i4_h', [2, 4, 2, 4]), null]);
      expect(engine.canPlace(s, 0, 0, 0), isFalse);
      expect(engine.canPlace(s, 1, 0, 5), isFalse);
      expect(engine.canPlace(s, 2, 3, 3), isFalse);
      expect(engine.preview(s, 0, 0, 0).valid, isFalse);
      expect(() => engine.place(s, 0, 0, 0), throwsArgumentError);
    });

    test('refills the tray only when all 3 pieces are used', () {
      var s = stateWith(Grid.empty(), [dot(2), dot(4), dot(8)]);
      var r = engine.place(s, 0, 0, 0);
      expect(r.dealtNewTray, isFalse);
      expect(r.state.tray.whereType<Piece>(), hasLength(2));
      r = engine.place(r.state, 1, 7, 7);
      expect(r.dealtNewTray, isFalse);
      r = engine.place(r.state, 2, 4, 4);
      expect(r.dealtNewTray, isTrue);
      expect(r.state.tray.every((p) => p != null), isTrue);
      s = r.state;
      expect(s.placements, 3);
    });
  });

  group('combo', () {
    // Rows 0–2 each miss only col 7; each dot completes one row.
    GameState comboSetup() => stateWith(
          gridWhere((r, c) => r <= 2 && c != 7),
          [dot(4), dot(2), dot(4)],
        );

    test('grows with consecutive clears and multiplies line points', () {
      var s = comboSetup();
      final r1 = engine.place(s, 0, 0, 7);
      expect((r1.points, r1.comboMultiplier, r1.state.combo), (100, 1, 1));
      final r2 = engine.place(r1.state, 1, 1, 7);
      expect((r2.points, r2.comboMultiplier, r2.state.combo), (200, 2, 2));
      final r3 = engine.place(r2.state, 2, 2, 7);
      expect((r3.points, r3.comboMultiplier, r3.state.combo), (300, 3, 3));
      expect(r3.state.score, 600);
      expect(r3.state.maxCombo, 3);
      expect(r3.state.linesCleared, 3);
      s = r3.state;

      // Board is now empty; a single piece can't fill a line → combo resets.
      final slot = s.tray.indexWhere((p) => p != null);
      final r4 = engine.place(s, slot, 0, 0);
      expect(r4.linesCleared, 0);
      expect(r4.comboMultiplier, 0);
      expect(r4.state.combo, 0);
      expect(r4.state.maxCombo, 3);
    });

    test('preview reports the multiplier that the drop would use', () {
      final s = stateWith(gridWhere((r, c) => r == 0 && c != 7), [dot(4), null, dot(2)], combo: 4);
      expect(engine.preview(s, 0, 0, 7).points, 500);
    });
  });

  group('game over', () {
    test('detected when no remaining piece fits anywhere', () {
      final g = sparseHolesGrid();
      expect(engine.anyPieceFits(stateWith(g, [piece('dom_h', [2, 4]), piece('o4', [2, 4, 4, 2]), null])), isFalse);
      expect(engine.anyPieceFits(stateWith(g, [piece('dom_h', [2, 4]), dot(8), null])), isTrue);
    });

    test('placement that leaves only unfit pieces ends the run', () {
      final g = sparseHolesGrid();
      // (0,0) neighbours are 4s, so a 2 doesn't merge; row 0 and col 0 still
      // have a second hole, so nothing clears.
      final s = stateWith(g, [dot(2), piece('dom_h', [2, 4]), piece('i3_v', [2, 4, 8])]);
      final r = engine.place(s, 0, 0, 0);
      expect(r.linesCleared, 0);
      expect(r.gameOver, isTrue);
      expect(engine.canUndo(r.state), isFalse, reason: 'no undo after game over');
    });
  });

  group('undo', () {
    test('restores grid, tray, score and combo, but keeps play time', () {
      var s = stateWith(gridWhere((r, c) => r == 0 && c != 7), [dot(4), dot(2), null]);
      s = engine.addPlayTime(s, 5000);
      final r = engine.place(s, 0, 0, 7);
      expect(engine.canUndo(r.state), isTrue);
      final later = engine.addPlayTime(r.state, 3000);
      final u = engine.undo(later);
      expect(u.grid.toValues(), s.grid.toValues());
      expect(u.tray, s.tray);
      expect(u.score, s.score);
      expect(u.combo, s.combo);
      expect(u.playTimeMs, 8000);
      expect(engine.canUndo(u), isFalse, reason: 'only one level');
    });
  });

  group('new pieces (rewarded redeal)', () {
    test('deals 3 pieces that fit and clears the undo snapshot', () {
      final s0 = stateWith(Grid.empty(), [dot(2), dot(4), dot(8)]);
      final s1 = engine.place(s0, 0, 4, 4).state;
      final g = gridWhere((r, c) => !(r < 2 && c < 3) && !(r == 7 && c == 0) && c != 5);
      final crowded = s1.copyWith(grid: g, tray: [piece('o4', [2, 4, 4, 2]), null, null]);
      for (var seed = 0; seed < 50; seed++) {
        final s = crowded.copyWith(rngState: Rng(seed).state);
        final r = engine.redealTray(s);
        expect(r.tray.every((p) => p != null && g.fitsAnywhere(p.shape)), isTrue);
        expect(r.undo, isNull);
      }
    });
  });

  group('revive', () {
    test('clears the 3 most-filled rows and deals 3 fitting pieces', () {
      // Row fills: r0 7, r1 6, r2 7, r3 2, r4 7, r5 7, r6 0, r7 3.
      final rows = emptyRows();
      void fill(int r, int n) {
        for (var c = 0; c < n; c++) {
          rows[r][c] = checker(r, c);
        }
      }

      fill(0, 7);
      fill(1, 6);
      fill(2, 7);
      fill(3, 2);
      fill(4, 7);
      fill(5, 7);
      fill(7, 3);
      final s = stateWith(Grid.fromValues(rows), [piece('i4_v', [2, 4, 2, 4]), null, null],
          isGameOver: true, score: 900, combo: 2);
      final res = engine.revive(s);
      // Ties among 7-filled rows (0, 2, 4, 5) go to the lowest on screen.
      expect(res.clearedRows, [2, 4, 5]);
      expect(res.clearedCells.length, 21);
      final g = res.state.grid;
      for (final r in [2, 4, 5]) {
        expect(g.rowFillCount(r), 0);
      }
      expect(g.rowFillCount(0), 7);
      expect(res.state.tray.every((p) => p != null && g.fitsAnywhere(p.shape)), isTrue);
      expect(res.state.isGameOver, isFalse);
      expect(res.state.reviveUsed, isTrue);
      expect(res.state.combo, 0);
      expect(res.state.score, 900, reason: 'score is never altered by revive');
      expect(() => engine.revive(res.state.copyWith(isGameOver: true)), throwsStateError);
    });

    test('revive pieces fit even on a board where only dots fit', () {
      for (var seed = 0; seed < 100; seed++) {
        final s = stateWith(sparseHolesGrid(), [piece('o4', [2, 2, 2, 2]), null, null],
            isGameOver: true, seed: seed);
        final res = engine.revive(s);
        for (final p in res.state.tray) {
          expect(res.state.grid.fitsAnywhere(p!.shape), isTrue);
        }
      }
    });

    group('offer', () {
      GameState over(int score, {bool used = false}) =>
          stateWith(sparseHolesGrid(), [null, null, piece('o4', [2, 2, 2, 2])],
              score: score, isGameOver: true, reviveUsed: used);

      test('offered above 30% of best, with the true gap', () {
        final o = engine.reviveOffer(over(4000), bestScore: 12480);
        expect(o.eligible, isTrue);
        expect(o.gapToBest, 8480);
        expect(o.isNewBest, isFalse);
      });

      test('not offered for a short run far from best', () {
        expect(engine.reviveOffer(over(3000), bestScore: 12480).eligible, isFalse);
      });

      test('offered when the best is within reach even below 30%', () {
        expect(engine.reviveOffer(over(140), bestScore: 600).eligible, isTrue);
        expect(engine.reviveOffer(over(140), bestScore: 600).gapToBest, 460);
      });

      test('offered on a new best', () {
        final o = engine.reviveOffer(over(13000), bestScore: 12480);
        expect(o.eligible, isTrue);
        expect(o.isNewBest, isTrue);
        expect(o.gapToBest, 0);
      });

      test('first run needs a minimum score', () {
        expect(engine.reviveOffer(over(150), bestScore: 0).eligible, isFalse);
        expect(engine.reviveOffer(over(250), bestScore: 0).eligible, isTrue);
      });

      test('only once per run, and only after game over', () {
        expect(engine.reviveOffer(over(9000, used: true), bestScore: 10000).eligible, isFalse);
        final alive = over(9000).copyWith(isGameOver: false);
        expect(engine.reviveOffer(alive, bestScore: 10000).eligible, isFalse);
      });
    });
  });

  group('rescue (New pieces at game over)', () {
    test('deals 3 fitting pieces without clearing anything, once per run', () {
      final g = sparseHolesGrid();
      final s = stateWith(g, [piece('o4', [2, 4, 4, 2]), null, null], isGameOver: true, score: 50);
      expect(engine.canRescue(s), isTrue);
      final r = engine.rescue(s);
      expect(r.grid.cells, g.cells, reason: 'board untouched');
      expect(r.isGameOver, isFalse);
      expect(r.rescueUsed, isTrue);
      expect(r.score, 50);
      expect(r.tray.every((p) => p != null && g.fitsAnywhere(p.shape)), isTrue);
      expect(engine.canRescue(r.copyWith(isGameOver: true)), isFalse);
    });

    test('not offered during play or on a completely full board', () {
      expect(engine.canRescue(stateWith(Grid.empty(), [dot(2), null, null])), isFalse);
      final full = gridWhere((r, c) => true);
      expect(engine.canRescue(stateWith(full, [dot(2), null, null], isGameOver: true)), isFalse);
    });

    test('rescueUsed survives a save', () {
      final s = engine.rescue(stateWith(sparseHolesGrid(), [piece('o4', [2, 4, 4, 2]), null, null], isGameOver: true));
      expect(GameState.fromJson(s.toJson()).rescueUsed, isTrue);
    });
  });

  group('saved runs', () {
    test('JSON round trip resumes with identical future deals', () {
      var a = engine.newGame(seed: 2026);
      final rng = Rng(99);
      a = _playRandom(engine, a, rng, 12);
      a = engine.addPlayTime(a, 12345);

      final json = jsonEncode(a.toJson());
      var b = GameState.fromJson((jsonDecode(json) as Map).cast<String, Object?>());

      expect(b.grid.cells, a.grid.cells);
      expect(b.tray, a.tray);
      expect((b.score, b.combo, b.topTile, b.playTimeMs, b.rngState, b.nextStamp),
          (a.score, a.combo, a.topTile, a.playTimeMs, a.rngState, a.nextStamp));
      expect(b.undo?.score, a.undo?.score);

      final ra = Rng(5), rb = Rng(5);
      for (var i = 0; i < 30 && !a.isGameOver; i++) {
        a = _playRandom(engine, a, ra, 1);
        b = _playRandom(engine, b, rb, 1);
        expect(b.grid.cells, a.grid.cells);
        expect(b.tray, a.tray);
        expect(b.score, a.score);
      }
    });

    test('corrupt or old saves are rejected with FormatException', () {
      expect(() => GameState.fromJson({'version': 999}), throwsFormatException);
      expect(() => GameState.fromJson({'version': 1, 'grid': 'nope'}), throwsFormatException);
    });
  });

  test('random playthroughs keep every invariant', () {
    for (var seed = 0; seed < 150; seed++) {
      var s = engine.newGame(seed: seed);
      final rng = Rng(seed * 31 + 7);
      var guard = 0;
      while (!s.isGameOver && guard++ < 2000) {
        final before = s.score;
        s = _playRandom(engine, s, rng, 1);
        expect(s.score, greaterThanOrEqualTo(before));
        expect(hasAdjacentEqual(s.grid), isFalse);
        expect(s.grid.fullRows(), isEmpty);
        expect(s.grid.fullCols(), isEmpty);
        expect(s.topTile, greaterThanOrEqualTo(s.grid.maxValue));
        expect(s.isGameOver, !engine.anyPieceFits(s));
        s = engine.addPlayTime(s, 3000);
      }
      expect(s.isGameOver, isTrue, reason: 'seed $seed should end');
    }
  });
}

/// Plays [n] random legal moves (stops early at game over).
GameState _playRandom(GameEngine engine, GameState s, Rng rng, int n) {
  for (var i = 0; i < n && !s.isGameOver; i++) {
    final moves = <(int, int, int)>[];
    for (var t = 0; t < 3; t++) {
      final p = s.tray[t];
      if (p == null) continue;
      for (final (r, c) in s.grid.validPositions(p.shape)) {
        moves.add((t, r, c));
      }
    }
    final (t, r, c) = moves[rng.nextInt(moves.length)];
    s = engine.place(s, t, r, c).state;
  }
  return s;
}
