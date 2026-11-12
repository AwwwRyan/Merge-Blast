import 'package:merge_blast_engine/engine.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  final engine = GameEngine();

  GameState withRows(List<List<int>> rows, List<Piece?> tray, {int combo = 0}) =>
      stateWith(Grid.fromValues(rows), tray, combo: combo);

  group('merges', () {
    test('two equal neighbours merge into the placed cell', () {
      final rows = emptyRows()..[0][0] = 2;
      final s = withRows(rows, [dot(2), null, dot(8)]);
      final r = engine.place(s, 0, 0, 1);

      expect(r.state.grid.at(0, 1)?.value, 4);
      expect(r.state.grid.at(0, 0), isNull);
      expect(r.points, 4);
      expect(r.state.score, 4);
      final m = r.events.single as MergeEvent;
      expect(m.from, Grid.index(0, 0));
      expect(m.into, Grid.index(0, 1));
    });

    test('chain merge 2+2→4 then 4+4→8, all at the placed position', () {
      // [4][ ][2]  → place 2 in the gap.
      final rows = emptyRows()
        ..[0][0] = 4
        ..[0][2] = 2;
      final s = withRows(rows, [dot(2), dot(8), null]);
      final r = engine.place(s, 0, 0, 1);

      expect(r.state.grid.toValues()[0].take(3), [0, 8, 0]);
      final merges = r.events.whereType<MergeEvent>().toList();
      expect(merges.map((m) => m.value), [4, 8]);
      expect(merges.map((m) => m.chainIndex), [0, 1]);
      expect(merges.every((m) => m.into == Grid.index(0, 1)), isTrue);
      expect(r.points, 4 + 8);
      expect(r.state.topTile, 8);
      expect(r.newTopTile, 8);
    });

    test('long chain across the board 2→4→8→16→32', () {
      //   [ ][2][ ]
      //   [8][X][4]     X = placed 2
      //   [ ][16][ ]
      final rows = emptyRows()
        ..[0][1] = 2
        ..[1][0] = 8
        ..[1][2] = 4
        ..[2][1] = 16;
      final s = withRows(rows, [dot(2), dot(2), null]);
      final r = engine.place(s, 0, 1, 1);

      expect(r.state.grid.at(1, 1)?.value, 32);
      expect(r.state.grid.filledCount, 1);
      expect(r.points, 4 + 8 + 16 + 32);
      expect(r.state.merges, 4);
    });

    test('equal cells inside a piece merge; result goes to the later cell', () {
      final s = withRows(emptyRows(), [piece('dom_h', [2, 2]), null, dot(8)]);
      final r = engine.place(s, 0, 3, 3);
      expect(r.state.grid.at(3, 3), isNull);
      expect(r.state.grid.at(3, 4)?.value, 4);
    });

    test('a piece cell keeps merging after its sibling merged into it', () {
      // Piece [2,2] lands next to an existing 4: 2+2→4 at the later cell,
      // then 4+4→8 with the existing tile.
      final rows = emptyRows()..[0][2] = 4;
      final s = withRows(rows, [piece('dom_h', [2, 2]), null, dot(8)]);
      final r = engine.place(s, 0, 0, 0);
      expect(r.state.grid.toValues()[0].take(3), [0, 8, 0]);
    });

    test('several equal neighbours: one merge, direction order up/right/down/left', () {
      // 2 above and 2 to the right of the drop.
      final rows = emptyRows()
        ..[0][1] = 2
        ..[1][2] = 2;
      final s = withRows(rows, [dot(2), dot(8), null]);
      final r = engine.place(s, 0, 1, 1);

      final m = r.events.whereType<MergeEvent>().single;
      expect(m.from, Grid.index(0, 1), reason: 'up is checked first');
      expect(r.state.grid.at(1, 1)?.value, 4);
      expect(r.state.grid.at(1, 2)?.value, 2, reason: 'right 2 no longer matches');
    });

    test('a merge can break a line that looked complete', () {
      // Row 0: 7 cells, hole at col 7, (0,6) is 2. Dropping a 2 fills the
      // row but merges away (0,6) first, so nothing clears.
      final rows = emptyRows();
      for (var c = 0; c < 7; c++) {
        rows[0][c] = checker(0, c);
      }
      expect(rows[0][6], 2);
      final s = withRows(rows, [dot(2), dot(8), null]);

      final preview = engine.preview(s, 0, 0, 7);
      expect(preview.rows, isEmpty);

      final r = engine.place(s, 0, 0, 7);
      expect(r.linesCleared, 0);
      expect(r.state.grid.at(0, 7)?.value, 4);
      expect(r.state.grid.at(0, 6), isNull);
      expect(r.state.combo, 0);
    });

    test('no adjacent equal cells remain after a merge resolution', () {
      final rows = emptyRows()
        ..[3][3] = 2
        ..[3][5] = 2
        ..[2][4] = 4;
      final s = withRows(rows, [dot(2), dot(8), null]);
      final r = engine.place(s, 0, 3, 4);
      expect(hasAdjacentEqual(r.state.grid), isFalse);
    });
  });

  group('line clears', () {
    test('a single full row clears for 100 × combo multiplier', () {
      final rows = emptyRows();
      for (var c = 0; c < 7; c++) {
        rows[5][c] = checker(5, c);
      }
      // (5,6) = 4 → drop an 8 so nothing merges.
      final s = withRows(rows, [dot(8), dot(8), null]);
      final r = engine.place(s, 0, 5, 7);
      expect(r.linesCleared, 1);
      expect(r.points, 100);
      expect(r.state.grid.filledCount, 0);
      final clear = r.events.whereType<ClearEvent>().single;
      expect(clear.rows, [5]);
      expect(clear.cols, isEmpty);
      expect(clear.clearedCells.length, 8);
    });

    test('row and column clear simultaneously; shared cell counted once', () {
      final s = stateWith(
        gridWhere((r, c) => (r == 3 || c == 3) && !(r == 3 && c == 3)),
        [dot(checker(3, 3)), dot(8), null],
      );
      final preview = engine.preview(s, 0, 3, 3);
      expect(preview.rows, [3]);
      expect(preview.cols, [3]);
      expect(preview.points, 200);

      final r = engine.place(s, 0, 3, 3);
      expect(r.linesCleared, 2);
      expect(r.points, 200);
      final clear = r.events.whereType<ClearEvent>().single;
      expect(clear.lineCount, 2);
      expect(clear.clearedCells.length, 15);
      expect(r.state.grid.filledCount, 0);
    });

    test('multiplier applies to every line of a multi-line clear', () {
      final s = stateWith(
        gridWhere((r, c) => (r == 3 || c == 3) && !(r == 3 && c == 3)),
        [dot(checker(3, 3)), dot(8), null],
        combo: 2,
      );
      final r = engine.place(s, 0, 3, 3);
      expect(r.comboMultiplier, 3);
      expect(r.points, 100 * 2 * 3);
    });

    test('two rows completed by one piece', () {
      final s = stateWith(
        gridWhere((r, c) => (r == 6 || r == 7) && c != 0),
        // checker(6,1)=4 and checker(7,1)=2 are neighbours; use 8s.
        [piece('dom_v', [8, 8]), dot(8), null],
      );
      // dom_v [8,8] would merge with itself → 16 at (7,0), row 6 breaks.
      final merged = engine.place(s, 0, 6, 0);
      expect(merged.linesCleared, 1, reason: 'self-merge leaves only row 7 full');

      final s2 = stateWith(
        gridWhere((r, c) => (r == 6 || r == 7) && c != 0),
        [piece('dom_v', [8, 16]), dot(8), null],
      );
      final r = engine.place(s2, 0, 6, 0);
      expect(r.linesCleared, 2);
      expect(r.points, 200);
    });

    test('merge score and clear score add up', () {
      // Row 0 needs one more cell; a 4 dropped next to a 4 below it
      // merges vertically (4+4→8) at the drop and the row then clears.
      final rows = emptyRows();
      for (var c = 0; c < 7; c++) {
        rows[0][c] = c.isEven ? 16 : 32;
      }
      rows[1][7] = 4;
      final s = withRows(rows, [dot(4), dot(2), null]);
      final r = engine.place(s, 0, 0, 7);
      expect(r.state.grid.at(1, 7), isNull);
      expect(r.linesCleared, 1);
      expect(r.points, 8 + 100);
      expect(r.state.topTile, 32);
    });
  });
}
