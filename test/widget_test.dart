import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_blast/app.dart';
import 'package:merge_blast_engine/engine.dart';
import 'package:merge_blast/state/game_controller.dart';
import 'package:merge_blast/state/providers.dart';
import 'package:merge_blast/ui/widgets/board/board_painter.dart';
import 'package:merge_blast/ui/widgets/tray.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1170, 2532); // 390×844 @3x
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MergeBlastApp(),
    ),
  );
  await tester.pump();
  return container;
}

/// Opens the game from Home.
Future<ProviderContainer> _pumpGame(WidgetTester tester) async {
  final c = await _pumpApp(tester);
  await tester.tap(find.text('PLAY'));
  await _settle(tester);
  return c;
}

void main() {
  testWidgets('gameplay screen shows HUD, board, tray and rewarded buttons', (
    tester,
  ) async {
    await _pumpGame(tester);
    expect(
      find.text('0'),
      findsNWidgets(2),
      reason: 'score and best are both 0',
    );
    expect(find.byType(BoardPanel), findsOneWidget);
    expect(find.byType(Tray), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text('New pieces'), findsOneWidget);
    expect(find.text('AD'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging a tray piece onto the board places it', (tester) async {
    final container = await _pumpGame(tester);
    final tray = tester.getRect(find.byType(Tray));
    final board = tester.getRect(find.byType(BoardPanel));
    final pitch = board.width / 8;

    final start = Offset(tray.left + tray.width / 6, tray.center.dy);
    final target = board.center + Offset(0, pitch * 3.5);
    final g = await tester.startGesture(start);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(start, target, i / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await _settle(tester);

    final s = container.read(gameControllerProvider).state;
    expect(s.placements, 1);
    expect(s.tray[0], isNull);
    expect(s.grid.filledCount, greaterThan(0));
    expect(
      container
          .read(prefsRepositoryProvider)
          .loadRun(GameMode.classic)
          ?.state
          .placements,
      1,
      reason: 'run is saved after each placement',
    );
  });

  testWidgets('home shows records, PLAY, Themes, Stats and Settings', (
    tester,
  ) async {
    await _pumpApp(tester);
    expect(find.text('BEST SCORE'), findsOneWidget);
    expect(find.text('TOP TILE'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('Themes'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);

    await tester.tap(find.text('Stats'));
    await _settle(tester);
    expect(find.text('GAMES PLAYED'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);

    await tester.tap(find.text('Themes'));
    await _settle(tester);
    expect(find.text('Classic'), findsOneWidget);
    expect(find.text('Selected'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await _settle(tester);

    await tester.tap(find.byTooltip('Settings'));
    await _settle(tester);
    expect(find.text('Sound effects'), findsOneWidget);
    expect(find.text('Privacy options'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pause overlay pauses and resumes', (tester) async {
    await _pumpGame(tester);
    await tester.tap(find.byTooltip('Pause'));
    await _settle(tester);
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('RESUME'));
    await _settle(tester);
    expect(find.text('Paused'), findsNothing);
  });
}

/// Home's logo animates forever, so pump a fixed time instead of settling.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
