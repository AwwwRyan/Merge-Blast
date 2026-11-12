import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';

import '../config/economy_config.dart';
import '../services/analytics/analytics_service.dart';
import '../services/storage/prefs_repository.dart';
import 'profile_controller.dart';
import 'providers.dart';

/// Outcome of a finished run (Game over screen).
class RunSummary {
  const RunSummary({
    required this.score,
    required this.topTile,
    required this.isNewBest,
    required this.coins,
    this.coinsDoubled = false,
  });

  final int score;
  final int topTile;
  final bool isNewBest;

  /// Coins earned by the run (before doubling).
  final int coins;
  final bool coinsDoubled;

  int get totalCoins => coinsDoubled ? coins * 2 : coins;

  RunSummary doubled() => RunSummary(
    score: score,
    topTile: topTile,
    isNewBest: isNewBest,
    coins: coins,
    coinsDoubled: true,
  );
}

/// What the gameplay UI renders.
class GameView {
  const GameView({
    required this.state,
    required this.bestAtStart,
    required this.bestScore,
    this.lastPlacement,
    this.lastPlacementSlot = -1,
    this.placementSeq = 0,
    this.boardSeq = 0,
    this.summary,
  });

  final GameState state;

  /// Set once the run is over for good (revive declined or not offered).
  final RunSummary? summary;
  bool get runFinished => summary != null;

  /// Best score before this run started.
  final int bestAtStart;

  /// Best score including this run (updated live, always truthful).
  final int bestScore;

  final PlacementResult? lastPlacement;
  final int lastPlacementSlot;

  /// Bumps on every placement; drives placement animations.
  final int placementSeq;

  /// Bumps when the board changes without a placement (undo, new pieces,
  /// revive, new run); the board snaps instead of animating.
  final int boardSeq;

  /// Fraction of the best score reached, shown once past 70% of it.
  double? get bestProgress {
    if (bestAtStart <= 0 || state.score < bestAtStart * 0.7) return null;
    return (state.score / bestAtStart).clamp(0.0, 1.0);
  }

  bool get beatBest => bestAtStart > 0 && state.score > bestAtStart;

  int get gapToBest => math.max(0, bestAtStart - state.score);

  GameView copyWith({
    GameState? state,
    int? bestAtStart,
    int? bestScore,
    PlacementResult? lastPlacement,
    int? lastPlacementSlot,
    int? placementSeq,
    int? boardSeq,
    RunSummary? summary,
  }) => GameView(
    state: state ?? this.state,
    bestAtStart: bestAtStart ?? this.bestAtStart,
    bestScore: bestScore ?? this.bestScore,
    lastPlacement: lastPlacement ?? this.lastPlacement,
    lastPlacementSlot: lastPlacementSlot ?? this.lastPlacementSlot,
    placementSeq: placementSeq ?? this.placementSeq,
    boardSeq: boardSeq ?? this.boardSeq,
    summary: summary ?? this.summary,
  );
}

final gameControllerProvider = NotifierProvider<GameController, GameView>(
  GameController.new,
);

/// Owns the current run: applies engine rules, tracks play time, persists the
/// run after every change so closing the app resumes it.
class GameController extends Notifier<GameView> {
  late GameEngine _engine;
  late PrefsRepository _repo;
  late AnalyticsService _analytics;
  final Stopwatch _clock = Stopwatch();

  ProfileController get _profile => ref.read(profileProvider.notifier);

  @override
  GameView build() {
    _engine = ref.watch(engineProvider);
    _repo = ref.watch(prefsRepositoryProvider);
    _analytics = ref.watch(analyticsProvider);
    final mode = ref.read(profileProvider).selectedMode;
    final best = ref.read(profileProvider).best(mode);
    final saved = _repo.loadRun(mode);
    if (saved != null) {
      return GameView(
        state: saved.state,
        bestAtStart: saved.bestAtStart,
        bestScore: best,
      );
    }
    return GameView(
      state: _engine.newGame(seed: _newSeed(), mode: mode),
      bestAtStart: best,
      bestScore: best,
    );
  }

  GameMode get mode => state.state.mode;

  /// Switches to [m]: the current run stays saved under its own mode, and
  /// [m]'s saved run (or a fresh one) is loaded.
  void selectMode(GameMode m) {
    _profile.selectMode(m);
    if (m == mode) return;
    _clock.stop();
    _flushClock();
    _save();
    _clock.reset();
    final best = ref.read(profileProvider).best(m);
    final saved = _repo.loadRun(m);
    state = GameView(
      state: saved?.state ?? _engine.newGame(seed: _newSeed(), mode: m),
      bestAtStart: saved?.bestAtStart ?? best,
      bestScore: best,
      placementSeq: state.placementSeq,
      boardSeq: state.boardSeq + 1,
    );
  }

  /// Whether Home should offer to continue an unfinished run.
  bool get hasRunInProgress => !state.runFinished && state.state.placements > 0;

  /// Called when the game screen opens: resumes the current run, or starts a
  /// new one if the last run is finished.
  void enterGame() {
    if (state.runFinished) {
      newRun();
    } else {
      _analytics.runStart(mode: mode.name, resumed: state.state.placements > 0);
      _save();
    }
  }

  GameEngine get engine => _engine;

  // --- Play clock (only runs while the game screen is visible and unpaused).

  void resumeClock() {
    if (!state.state.isGameOver) _clock.start();
  }

  void pauseClock() {
    _clock.stop();
    if (!ref.mounted) return;
    _flushClock();
    _save();
  }

  void _flushClock() {
    final ms = _clock.elapsedMilliseconds;
    if (ms <= 0) return;
    _clock.reset(); // keeps running if it was running
    state = state.copyWith(state: _engine.addPlayTime(state.state, ms));
  }

  // --- Queries.

  bool canPlace(int slot, int row, int col) =>
      _engine.canPlace(state.state, slot, row, col);

  PlacementPreview preview(int slot, int row, int col) =>
      _engine.preview(state.state, slot, row, col);

  bool pieceFits(int slot) => _engine.pieceFits(state.state, slot);

  bool get canUndo => _engine.canUndo(state.state);

  bool get canRedeal => !state.state.isGameOver;

  /// True when at least one remaining tray piece doesn't fit anywhere.
  bool get trayPartlyStuck {
    final s = state.state;
    if (s.isGameOver) return false;
    for (var i = 0; i < s.tray.length; i++) {
      if (s.tray[i] != null && !_engine.pieceFits(s, i)) return true;
    }
    return false;
  }

  ReviveOffer get reviveOffer =>
      _engine.reviveOffer(state.state, bestScore: state.bestAtStart);

  // --- Actions.

  PlacementResult? place(int slot, int row, int col) {
    if (!canPlace(slot, row, col)) return null;
    _flushClock();
    final result = _engine.place(state.state, slot, row, col);
    final s = result.state;
    _profile.updateRecords(mode: s.mode, score: s.score, topTile: s.topTile);
    final best = math.max(state.bestScore, s.score);
    if (s.isGameOver) _clock.stop();
    state = state.copyWith(
      state: s,
      bestScore: best,
      lastPlacement: result,
      lastPlacementSlot: slot,
      placementSeq: state.placementSeq + 1,
    );
    _save();
    return result;
  }

  void undo() {
    if (!canUndo) return;
    _flushClock();
    _setBoard(_engine.undo(state.state));
  }

  /// Rewarded "New pieces" (the ad gate is added in the ads step).
  void redeal() {
    if (!canRedeal) return;
    _flushClock();
    _setBoard(_engine.redealTray(state.state));
  }

  /// Revive. [viaAd] is false when no ad was available and it was free.
  ReviveResult? revive({required bool viaAd}) {
    final s = state.state;
    if (!s.isGameOver || s.reviveUsed || state.runFinished) return null;
    final r = _engine.revive(s);
    _analytics.reviveAccepted(viaAd: viaAd);
    _setBoard(r.state);
    _clock.start();
    return r;
  }

  /// Game over with no moves: offer 3 new pieces that fit (once per run).
  bool get canRescue => !state.runFinished && _engine.canRescue(state.state);

  bool rescue({required bool viaAd}) {
    if (!canRescue) return false;
    _analytics.reviveAccepted(viaAd: viaAd);
    _setBoard(_engine.rescue(state.state));
    _clock.start();
    return true;
  }

  void logReviveOffered() =>
      _analytics.reviveOffered(gapToBest: state.gapToBest);

  /// Ends the run for good: awards coins, records stats, clears the save.
  /// Idempotent.
  RunSummary finishRun() {
    final existing = state.summary;
    if (existing != null) return existing;
    _clock.stop();
    _flushClock();
    final s = state.state;
    final newBest = s.score > state.bestAtStart && s.score > 0;
    final summary = RunSummary(
      score: s.score,
      topTile: s.topTile,
      isNewBest: newBest,
      coins: EconomyConfig.coinsForRun(score: s.score, newBest: newBest),
    );
    _profile
      ..updateRecords(mode: s.mode, score: s.score, topTile: s.topTile)
      ..addCoins(summary.coins)
      ..recordRun(
        score: s.score,
        lines: s.linesCleared,
        merges: s.merges,
        maxCombo: s.maxCombo,
        playTimeMs: s.playTimeMs,
      );
    _analytics.runEnd(
      mode: s.mode.name,
      score: s.score,
      topTile: s.topTile,
      durationSeconds: s.playTimeMs ~/ 1000,
      placements: s.placements,
      revived: s.reviveUsed,
    );
    unawaited(_repo.clearRun(s.mode));
    ref.read(adServiceProvider).onRunFinished();
    state = state.copyWith(summary: summary);
    return summary;
  }

  /// Rewarded "2× coins": adds the run's coins a second time, once.
  void doubleCoins() {
    final sum = state.summary;
    if (sum == null || sum.coinsDoubled) return;
    _profile.addCoins(sum.coins);
    state = state.copyWith(summary: sum.doubled());
  }

  /// Ends the current run (if any) and starts a fresh one.
  void newRun() {
    if (!state.runFinished && state.state.placements > 0) finishRun();
    _clock
      ..stop()
      ..reset();
    final m = mode;
    final best = ref.read(profileProvider).best(m);
    final fresh = _engine.newGame(seed: _newSeed(), mode: m);
    state = GameView(
      state: fresh,
      bestAtStart: best,
      bestScore: best,
      placementSeq: state.placementSeq,
      boardSeq: state.boardSeq + 1,
    );
    _analytics.runStart(mode: m.name, resumed: false);
    _save();
  }

  void _setBoard(GameState s) {
    state = state.copyWith(state: s, boardSeq: state.boardSeq + 1);
    _save();
  }

  void _save() {
    if (state.runFinished) return;
    unawaited(_repo.saveRun(state.state, state.bestAtStart));
  }

  static int _newSeed() =>
      DateTime.now().microsecondsSinceEpoch ^ math.Random().nextInt(1 << 31);
}
