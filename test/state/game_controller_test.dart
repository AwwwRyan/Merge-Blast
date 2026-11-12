import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_blast/state/game_controller.dart';
import 'package:merge_blast/state/profile_controller.dart';
import 'package:merge_blast/state/providers.dart';
import 'package:merge_blast_engine/engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container([
  Map<String, Object> prefs = const {},
]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(p)],
  );
  addTearDown(c.dispose);
  return c;
}

/// Plays random legal moves until the run ends.
void _playToGameOver(GameController ctrl, ProviderContainer c) {
  var guard = 0;
  while (!c.read(gameControllerProvider).state.isGameOver && guard++ < 3000) {
    final s = c.read(gameControllerProvider).state;
    outer:
    for (var t = 0; t < 3; t++) {
      final p = s.tray[t];
      if (p == null) continue;
      for (final (r, col) in s.grid.validPositions(p.shape)) {
        ctrl.place(t, r, col);
        break outer;
      }
    }
  }
}

void main() {
  test('finishing a run awards coins once and records stats', () async {
    final c = await _container();
    final ctrl = c.read(gameControllerProvider.notifier)..enterGame();
    _playToGameOver(ctrl, c);
    final score = c.read(gameControllerProvider).state.score;

    final sum = ctrl.finishRun();
    expect(sum.score, score);
    expect(ctrl.finishRun(), same(sum), reason: 'idempotent');
    final profile = c.read(profileProvider);
    expect(profile.coins, sum.coins);
    expect(profile.stats.gamesPlayed, 1);
    expect(profile.bestScore, score);
    expect(
      c.read(prefsRepositoryProvider).hasSavedRun(GameMode.classic),
      isFalse,
    );

    ctrl.doubleCoins();
    ctrl.doubleCoins();
    expect(
      c.read(profileProvider).coins,
      sum.coins * 2,
      reason: 'doubling happens once',
    );
  });

  test('revive is offered once and continues the run', () async {
    final c = await _container({'best_score': 100});
    final ctrl = c.read(gameControllerProvider.notifier)..enterGame();
    _playToGameOver(ctrl, c);
    final before = c.read(gameControllerProvider).state;
    expect(ctrl.reviveOffer.eligible, before.score > 0);
    if (!ctrl.reviveOffer.eligible) return;

    final r = ctrl.revive(viaAd: false)!;
    expect(r.state.isGameOver, isFalse);
    expect(r.state.score, before.score);
    expect(ctrl.revive(viaAd: false), isNull);
  });

  test(
    'new run after a finished one starts fresh with the updated best',
    () async {
      final c = await _container();
      final ctrl = c.read(gameControllerProvider.notifier)..enterGame();
      _playToGameOver(ctrl, c);
      final score = ctrl.finishRun().score;
      ctrl.enterGame();
      final v = c.read(gameControllerProvider);
      expect(v.runFinished, isFalse);
      expect(v.state.placements, 0);
      expect(v.bestAtStart, score);
    },
  );

  test('themes: buy only when affordable, then select', () async {
    final c = await _container({'coins': 350});
    final p = c.read(profileProvider.notifier);
    expect(p.buyTheme('neon'), isFalse);
    expect(p.buyTheme('ocean'), isTrue);
    final prof = c.read(profileProvider);
    expect(prof.coins, 50);
    expect(prof.selectedTheme, 'ocean');
    expect(c.read(paletteProvider).id, 'ocean');
    expect(p.buyTheme('ocean'), isFalse, reason: 'already owned');
  });

  test('saved run survives a restart of the app', () async {
    final c = await _container();
    final ctrl = c.read(gameControllerProvider.notifier)..enterGame();
    final s = c.read(gameControllerProvider).state;
    final p = s.tray[0]!;
    final (r, col) = s.grid.validPositions(p.shape).first;
    ctrl.place(0, r, col);
    final saved = c.read(gameControllerProvider).state;

    final prefs = c.read(sharedPrefsProvider);
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    final resumed = c2.read(gameControllerProvider).state;
    expect(resumed.grid.cells, saved.grid.cells);
    expect(resumed.tray, saved.tray);
    expect(resumed.score, saved.score);
    expect(c2.read(gameControllerProvider.notifier).hasRunInProgress, isTrue);
    expect(saved.grid, isA<Grid>());
  });
}
