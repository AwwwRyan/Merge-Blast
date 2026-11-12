import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:merge_blast_engine/engine.dart';

/// Visual effects the painter draws on top of the cell values.
class SlideFx {
  SlideFx(this.from, this.into, this.value, this.start);
  final int from, into, value;
  final double start;
}

class ClearFx {
  ClearFx(this.index, this.value, this.start);
  final int index, value;
  final double start;
}

/// Things that happen at a moment of the timeline, for sounds, haptics,
/// floating text and screen shake.
sealed class BoardBeat {
  const BoardBeat();
}

class LandBeat extends BoardBeat {
  const LandBeat(this.indices);
  final List<int> indices;
}

class MergeBeat extends BoardBeat {
  const MergeBeat(this.event);
  final MergeEvent event;
}

class PopBeat extends BoardBeat {
  const PopBeat(this.event);
  final PopEvent event;
}

class ClearBeat extends BoardBeat {
  const ClearBeat(this.event, this.origin);
  final ClearEvent event;

  /// Grid index the sweep starts from (the placed piece's centre cell).
  final int origin;
}

class _Action {
  _Action(this.at, this.run);
  final double at;
  final VoidCallback run;
}

/// Replays a placement's engine events as a short timeline. The engine state
/// is already final; this only drives what the board *shows*. A new
/// placement fast-forwards any animation still running.
class BoardAnimator extends ChangeNotifier {
  BoardAnimator(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  static const landDur = 0.16;
  static const popDur = 0.28;
  static const slideDur = 0.12;
  static const clearDur = 0.30;
  static const _mergeGap = 0.14;
  static const _sweepStep = 0.025;

  late final Ticker _ticker;

  /// Values currently shown (null = empty).
  final List<int?> values = List<int?>.filled(Grid.cellCount, null);
  final Map<int, double> landAt = {};
  final Map<int, double> popAt = {};
  final List<SlideFx> slides = [];
  final List<ClearFx> clears = [];

  /// Seconds since the current timeline started.
  double now = 0;

  final List<_Action> _pending = [];
  double _end = 0;
  Grid? _final;

  void Function(BoardBeat beat)? onBeat;

  bool get isAnimating => _ticker.isActive;

  /// Show [grid] immediately with no animation.
  void snapTo(Grid grid) {
    _finish(runPending: false);
    _copy(grid);
    notifyListeners();
  }

  /// Animate a placement from [before] (board before the drop).
  void play(
    Grid before,
    List<int> placed,
    List<int> pieceValues,
    PlacementResult result,
  ) {
    _finish(runPending: true);
    _copy(before);
    now = 0;
    _final = result.state.grid;

    var t = 0.0;
    _pending.add(
      _Action(t, () {
        for (var k = 0; k < placed.length; k++) {
          values[placed[k]] = pieceValues[k];
          landAt[placed[k]] = 0;
        }
        onBeat?.call(LandBeat(placed));
      }),
    );

    final origin = _centreCell(placed);
    t = landDur * 0.8;
    for (final e in result.events) {
      switch (e) {
        case MergeEvent():
          final at = t;
          _pending.add(
            _Action(at, () {
              values[e.from] = null;
              values[e.into] = e.value;
              slides.add(SlideFx(e.from, e.into, e.value ~/ 2, at));
              popAt[e.into] = at + slideDur * 0.6;
              onBeat?.call(MergeBeat(e));
            }),
          );
          t += _mergeGap;
        case PopEvent():
          final at = t;
          _pending.add(
            _Action(at, () {
              values[e.a] = null;
              values[e.b] = null;
              clears
                ..add(ClearFx(e.a, e.valueA, at))
                ..add(ClearFx(e.b, e.valueB, at + _sweepStep));
              onBeat?.call(PopBeat(e));
            }),
          );
          t += _mergeGap + 0.06;
        case ClearEvent():
          final at = t + 0.04;
          final oRow = Grid.rowOf(origin), oCol = Grid.colOf(origin);
          _pending.add(
            _Action(at, () {
              for (final entry in e.clearedCells.entries) {
                final i = entry.key;
                final r = Grid.rowOf(i), c = Grid.colOf(i);
                final inRow = e.rows.contains(r), inCol = e.cols.contains(c);
                var dist = 99;
                if (inRow) dist = (c - oCol).abs();
                if (inCol && (r - oRow).abs() < dist) dist = (r - oRow).abs();
                values[i] = null;
                clears.add(ClearFx(i, entry.value, at + dist * _sweepStep));
              }
              onBeat?.call(ClearBeat(e, origin));
            }),
          );
          t = at + 8 * _sweepStep + clearDur * 0.6;
      }
    }
    _end = t + popDur + 0.1;
    _pending.sort((a, b) => a.at.compareTo(b.at));
    _ticker.start();
    _runDue();
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    now = elapsed.inMicroseconds / 1e6;
    _runDue();
    if (now >= _end) {
      _finish(runPending: true);
    }
    notifyListeners();
  }

  void _runDue() {
    while (_pending.isNotEmpty && _pending.first.at <= now) {
      _pending.removeAt(0).run();
    }
  }

  void _finish({required bool runPending}) {
    if (runPending) {
      while (_pending.isNotEmpty) {
        _pending.removeAt(0).run();
      }
    }
    _pending.clear();
    if (_ticker.isActive) _ticker.stop();
    landAt.clear();
    popAt.clear();
    slides.clear();
    clears.clear();
    final f = _final;
    _final = null;
    if (f != null) _copy(f);
    now = 0;
  }

  void _copy(Grid g) {
    for (var i = 0; i < Grid.cellCount; i++) {
      values[i] = g.cells[i]?.value;
    }
  }

  static int _centreCell(List<int> cells) {
    var r = 0.0, c = 0.0;
    for (final i in cells) {
      r += Grid.rowOf(i);
      c += Grid.colOf(i);
    }
    return Grid.index((r / cells.length).round(), (c / cells.length).round());
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
