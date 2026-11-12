import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_blast/app.dart';
import 'package:merge_blast/state/game_controller.dart';
import 'package:merge_blast/state/profile_controller.dart';
import 'package:merge_blast/state/providers.dart';
import 'package:merge_blast/ui/widgets/game_hud.dart';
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

void _placeOne(ProviderContainer c) {
  final s = c.read(gameControllerProvider).state;
  for (var t = 0; t < 3; t++) {
    final p = s.tray[t];
    if (p == null) continue;
    final pos = s.grid.validPositions(p.shape).first;
    c.read(gameControllerProvider.notifier).place(t, pos.$1, pos.$2);
    return;
  }
}

Future<void> _settle(WidgetTester tester, [int frames = 10]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('each mode keeps its own saved run and best score', () async {
    final c = await _container();
    final ctrl = c.read(gameControllerProvider.notifier)..enterGame();
    _placeOne(c);
    final classicRun = c.read(gameControllerProvider).state;
    expect(classicRun.mode, GameMode.classic);

    ctrl.selectMode(GameMode.multiply);
    final mult = c.read(gameControllerProvider).state;
    expect(mult.mode, GameMode.multiply);
    expect(mult.placements, 0);
    expect(mult.target, isPositive);
    expect(c.read(profileProvider).selectedMode, GameMode.multiply);
    _placeOne(c);

    ctrl.selectMode(GameMode.classic);
    final back = c.read(gameControllerProvider).state;
    expect(
      back.grid.cells,
      classicRun.grid.cells,
      reason: 'classic run restored',
    );
    expect(back.placements, 1);

    ctrl.selectMode(GameMode.multiply);
    expect(
      c.read(gameControllerProvider).state.placements,
      1,
      reason: 'multiply run restored',
    );

    c
        .read(profileProvider.notifier)
        .updateRecords(mode: GameMode.multiply, score: 500, topTile: 9);
    expect(c.read(profileProvider).best(GameMode.multiply), 500);
    expect(
      c.read(profileProvider).best(GameMode.classic),
      classicRun.score,
      reason: 'multiply scores never touch the Classic best',
    );
    final tileBefore = c.read(profileProvider).bestTile;
    c
        .read(profileProvider.notifier)
        .updateRecords(mode: GameMode.multiply, score: 600, topTile: 4096);
    expect(
      c.read(profileProvider).bestTile,
      tileBefore,
      reason: 'top tile is a Classic record',
    );
  });

  test('selected mode persists across app restarts', () async {
    final c = await _container();
    c.read(gameControllerProvider.notifier).selectMode(GameMode.add);
    final prefs = c.read(sharedPrefsProvider);
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    expect(c2.read(gameControllerProvider).state.mode, GameMode.add);
  });

  testWidgets(
    'picking a maths mode on Home shows the tip, then the target pill',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final c = await _container();
      await tester.pumpWidget(
        UncontrolledProviderScope(container: c, child: const MergeBlastApp()),
      );
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Add mode'));
      await _settle(tester);
      expect(
        find.text('Neighbours that add up to the target pop'),
        findsOneWidget,
      );

      await tester.tap(find.text('PLAY'));
      await _settle(tester);
      expect(
        find.text("LET'S GO"),
        findsOneWidget,
        reason: 'first time in Add: explain the rule',
      );
      expect(find.textContaining('add up to'), findsWidgets);
      await tester.tap(find.text("LET'S GO"));
      await _settle(tester);

      expect(find.byType(TargetPill), findsOneWidget);
      final target = c.read(gameControllerProvider).state.target;
      expect(find.text('MAKE $target'), findsOneWidget);
      expect(c.read(prefsRepositoryProvider).tipSeen(GameMode.add), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
