import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_blast/app.dart';
import 'package:merge_blast/services/ads/ad_service.dart';
import 'package:merge_blast/state/game_controller.dart';
import 'package:merge_blast/state/providers.dart';
import 'package:merge_blast/ui/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ad_service.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester,
  AdService ads, {
  Map<String, Object> prefs = const {},
  void Function(ProviderContainer c)? before,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      adServiceProvider.overrideWithValue(ads),
    ],
  );
  addTearDown(c.dispose);
  before?.call(c);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const MergeBlastApp()),
  );
  await tester.pump();
  return c;
}

Future<void> _settle(WidgetTester tester, [int frames = 10]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openGame(WidgetTester tester) async {
  final play = find.text('PLAY');
  await tester.tap(play.evaluate().isNotEmpty ? play : find.text('CONTINUE'));
  await _settle(tester);
}

void _placeFirstFit(ProviderContainer c) {
  final ctrl = c.read(gameControllerProvider.notifier);
  final s = c.read(gameControllerProvider).state;
  for (var t = 0; t < 3; t++) {
    final p = s.tray[t];
    if (p == null) continue;
    final pos = s.grid.validPositions(p.shape);
    if (pos.isEmpty) continue;
    ctrl.place(t, pos.first.$1, pos.first.$2);
    return;
  }
}

void _playToGameOver(ProviderContainer c) {
  var guard = 0;
  while (!c.read(gameControllerProvider).state.isGameOver && guard++ < 3000) {
    _placeFirstFit(c);
  }
}

void main() {
  testWidgets('banner on Home; no banner on the gameplay screen', (
    tester,
  ) async {
    await _pump(tester, FakeAdService());
    expect(find.byKey(const ValueKey('fake-banner')), findsOneWidget);
    await _openGame(tester);
    expect(find.byType(BannerSlot), findsNothing);
    expect(find.byKey(const ValueKey('fake-banner')), findsNothing);
  });

  testWidgets('rewarded buttons are disabled when no ad is loaded', (
    tester,
  ) async {
    final ads = FakeAdService(ready: false);
    final c = await _pump(tester, ads);
    await _openGame(tester);
    _placeFirstFit(c);
    await _settle(tester);
    await tester.tap(find.text('Undo'));
    await tester.tap(find.text('New pieces'));
    await _settle(tester);
    expect(ads.shown, isEmpty);
    expect(c.read(gameControllerProvider).state.placements, 1);
  });

  testWidgets('Undo is granted only after the ad is watched', (tester) async {
    final ads = FakeAdService(result: RewardResult.dismissed);
    final c = await _pump(tester, ads);
    await _openGame(tester);
    _placeFirstFit(c);
    await _settle(tester);

    await tester.tap(find.text('Undo'));
    await _settle(tester);
    expect(ads.shown, [RewardPlacement.undo]);
    expect(
      c.read(gameControllerProvider).state.placements,
      1,
      reason: 'closed early: no reward',
    );

    ads.result = RewardResult.earned;
    await tester.tap(find.text('Undo'));
    await _settle(tester);
    expect(c.read(gameControllerProvider).state.placements, 0);
  });

  testWidgets('New pieces replaces the tray after a watched ad', (
    tester,
  ) async {
    final ads = FakeAdService();
    final c = await _pump(tester, ads);
    await _openGame(tester);
    final before = c.read(gameControllerProvider).state.rngState;
    await tester.tap(find.text('New pieces'));
    await _settle(tester);
    expect(ads.shown, [RewardPlacement.newPieces]);
    expect(c.read(gameControllerProvider).state.rngState, isNot(before));
  });

  testWidgets('revive is free when no ad is available, and continues the run', (
    tester,
  ) async {
    final ads = FakeAdService(ready: false);
    final c = await _pump(
      tester,
      ads,
      prefs: {'best_score': 100},
      before: (c) {
        c.read(gameControllerProvider.notifier).enterGame();
        _playToGameOver(c);
      },
    );
    await _openGame(tester);
    await _settle(tester, 15);
    expect(find.text('No space left'), findsOneWidget);
    expect(find.text('REVIVE (FREE)'), findsOneWidget);
    await tester.tap(find.text('REVIVE (FREE)'));
    await _settle(tester);
    final s = c.read(gameControllerProvider).state;
    expect(s.isGameOver, isFalse);
    expect(s.reviveUsed, isTrue);
    expect(ads.shown, isEmpty, reason: 'no ad shown when none is loaded');
  });

  testWidgets('leaving game over asks for an interstitial; coins double once', (
    tester,
  ) async {
    final ads = FakeAdService();
    final c = await _pump(
      tester,
      ads,
      prefs: {'best_score': 999999},
      before: (c) {
        c.read(gameControllerProvider.notifier).enterGame();
        _playToGameOver(c);
      },
    );
    await _openGame(tester);
    await _settle(tester, 15);
    // Far from best and below 30% of it: no revive, but the "No moves left"
    // offer of 3 new pieces appears. Decline it to reach the results.
    expect(find.text('Keep going?'), findsNothing);
    expect(find.text('No moves left'), findsOneWidget);
    await tester.tap(find.text('No thanks'));
    await _settle(tester);
    expect(ads.runsFinished, 1);
    final coins = c.read(gameControllerProvider).summary!.coins;
    if (coins > 0) {
      await tester.tap(find.textContaining('2× coins'));
      await _settle(tester);
      expect(ads.shown, [RewardPlacement.doubleCoins]);
      expect(find.text('Coins doubled!'), findsOneWidget);
    }
    expect(ads.interstitialRequests, 0, reason: 'not while viewing results');
    await tester.tap(find.text('Play again'));
    await _settle(tester);
    expect(ads.interstitialRequests, 1);
    expect(c.read(gameControllerProvider).state.placements, 0);
  });

  testWidgets('no moves left: New pieces (watch ad) continues the run', (tester) async {
    final ads = FakeAdService();
    final c = await _pump(tester, ads, prefs: {'best_score': 999999}, before: (c) {
      c.read(gameControllerProvider.notifier).enterGame();
      _playToGameOver(c);
    });
    await _openGame(tester);
    await _settle(tester, 15);
    expect(find.text('NEW PIECES'), findsOneWidget);
    await tester.tap(find.text('NEW PIECES'));
    await _settle(tester);
    expect(ads.shown, [RewardPlacement.rescue]);
    final s = c.read(gameControllerProvider).state;
    expect(s.isGameOver, isFalse);
    expect(s.rescueUsed, isTrue);
    expect(ads.runsFinished, 0, reason: 'the run goes on');
  });
}

