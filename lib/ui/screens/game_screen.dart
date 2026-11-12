import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';

import '../../state/game_controller.dart';
import '../../services/ads/ad_service.dart';
import '../../state/providers.dart';
import '../../services/audio/game_audio.dart';
import '../fx/floating_text.dart';
import '../fx/particles.dart';
import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';
import '../widgets/board/board_animator.dart';
import '../widgets/board/board_painter.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/game_hud.dart';
import '../widgets/piece_view.dart';
import '../widgets/mode_text.dart';
import '../widgets/tray.dart';
import 'game_over_screen.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final GameController _ctrl = ref.read(gameControllerProvider.notifier);
  late final BoardAnimator _anim = BoardAnimator(this)..onBeat = _onBeat;
  late final ParticleController _particles = ParticleController(this);
  late final ShakeController _shake = ShakeController(this);
  GameAudio get _audio => ref.read(gameAudioProvider);
  TilePalette _palette = TilePalettes.classic;

  final _stackKey = GlobalKey();
  final _boardKey = GlobalKey();

  Dims _d = const Dims(1);
  double _boardWidth = 350;

  // Drag state.
  int? _dragSlot;
  int? _dragPointer;
  // Finger position and ghost are notifiers so a drag only repaints the
  // dragged piece and the board, never the whole screen.
  final ValueNotifier<Offset> _dragPosN = ValueNotifier(
    Offset.zero,
  ); // stack-local
  Offset get _dragPos => _dragPosN.value;
  (int, int)? _snap;
  final ValueNotifier<GhostInfo> _ghostN = ValueNotifier(GhostInfo.none);

  bool _paused = false;

  /// First visit to a maths mode: explain the rule before playing.
  bool _showTip = false;
  bool _gameOverOpen = false;
  Timer? _gameOverTimer;

  final _floatLayer = GlobalKey<FloatLayerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final view = ref.read(gameControllerProvider);
    _anim.snapTo(view.state.grid);
    final mode = view.state.mode;
    _showTip =
        mode.isTarget &&
        !ref.read(prefsRepositoryProvider).tipSeen(mode) &&
        !view.state.isGameOver;
    if (!_showTip) _ctrl.resumeClock();
    if (view.state.isGameOver) {
      // Resumed a run that had already ended: show its game over screen.
      WidgetsBinding.instance.addPostFrameCallback((_) => _openGameOver());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gameOverTimer?.cancel();
    final ctrl = _ctrl;
    // Don't modify providers while the tree is being torn down.
    Future.microtask(ctrl.pauseClock);
    _anim.dispose();
    _particles.dispose();
    _shake.dispose();
    _dragPosN.dispose();
    _ghostN.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_paused && !_showTip) _ctrl.resumeClock();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _cancelDrag();
        _ctrl.pauseClock();
    }
  }

  // ---------------------------------------------------------------- geometry

  BoardGeometry get _geo => BoardGeometry(
    _boardWidth - 2 * BoardPanel.paddingFor(_d.s),
    BoardPanel.gapFor(_d.s),
  );

  RenderBox? get _stackBox =>
      _stackKey.currentContext?.findRenderObject() as RenderBox?;
  RenderBox? get _boardBox =>
      _boardKey.currentContext?.findRenderObject() as RenderBox?;

  /// Top-left of the grid area (inside the panel padding), stack-local.
  Offset? get _gridOrigin {
    final s = _stackBox, b = _boardBox;
    if (s == null || b == null) return null;
    final pad = BoardPanel.paddingFor(_d.s);
    return s.globalToLocal(b.localToGlobal(Offset(pad, pad)));
  }

  Offset _toStack(Offset global) => _stackBox?.globalToLocal(global) ?? global;

  Offset? _cellCentre(int index) {
    final o = _gridOrigin;
    return o == null ? null : o + _geo.cellCentre(index);
  }

  /// Where the dragged piece's top-left sits: lifted above the finger so it
  /// stays visible.
  Offset _dragTopLeft(PieceShape shape) {
    final g = _geo;
    final size = PieceView.sizeFor(shape, g.cell, g.gap);
    return _dragPos - Offset(size.width / 2, size.height + g.cell * 0.9);
  }

  // -------------------------------------------------------------------- drag

  bool get _inputBlocked {
    final s = ref.read(gameControllerProvider).state;
    return _paused || _showTip || s.isGameOver;
  }

  void _onPointerDown(int slot, PointerDownEvent e) {
    if (_dragPointer != null || _inputBlocked) return;
    final piece = ref.read(gameControllerProvider).state.tray[slot];
    if (piece == null) return;
    _dragPosN.value = _toStack(e.position);
    setState(() {
      _dragSlot = slot;
      _dragPointer = e.pointer;
    });
    _audio.haptic(Haptic.selection);
    _updateSnap();
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (e.pointer != _dragPointer) return;
    _dragPosN.value = _toStack(e.position);
    _updateSnap();
  }

  void _onPointerUp(PointerUpEvent e) {
    if (e.pointer != _dragPointer) return;
    final slot = _dragSlot!, snap = _snap;
    _cancelDrag();
    if (snap != null) _ctrl.place(slot, snap.$1, snap.$2);
  }

  void _onPointerCancel(PointerCancelEvent e) {
    if (e.pointer == _dragPointer) _cancelDrag();
  }

  void _cancelDrag() {
    if (_dragPointer == null) return;
    _snap = null;
    _ghostN.value = GhostInfo.none;
    setState(() {
      _dragSlot = null;
      _dragPointer = null;
    });
  }

  void _updateSnap() {
    final slot = _dragSlot;
    final origin = _gridOrigin;
    if (slot == null || origin == null) return;
    final piece = ref.read(gameControllerProvider).state.tray[slot];
    if (piece == null) return;
    final local = _dragTopLeft(piece.shape) - origin;
    final pitch = _geo.pitch;
    final row = (local.dy / pitch).round();
    final col = (local.dx / pitch).round();
    final cand = _ctrl.canPlace(slot, row, col) ? (row, col) : null;
    if (cand == _snap) return;
    if (cand == null) {
      _snap = null;
      _ghostN.value = GhostInfo.none;
      return;
    }
    final p = _ctrl.preview(slot, row, col);
    _snap = cand;
    _audio.haptic(Haptic.selection);
    _ghostN.value = GhostInfo(
      cells: {
        for (var k = 0; k < p.cells.length; k++) p.cells[k]: piece.values[k],
      },
      rows: p.rows.toSet(),
      cols: p.cols.toSet(),
      combining: p.combining,
    );
  }

  // --------------------------------------------------------- animation beats

  void _onBeat(BoardBeat beat) {
    if (!mounted) return;
    final d = _d;
    switch (beat) {
      case LandBeat():
        _audio
          ..play(Sfx.place)
          ..haptic(Haptic.light);
      case MergeBeat(:final event):
        _audio
          ..play(Sfx.merge)
          ..haptic(Haptic.light);
        final at = _cellCentre(event.into);
        if (at != null) {
          _particles.burst(
            at,
            _palette.forValue(event.value),
            count: 8,
            speed: d(200),
            size: d(7),
          );
          _spawnFloat(
            at,
            '+${event.points}',
            fredoka(d(16), weight: FontWeight.w700),
            d(36),
          );
        }
      case PopBeat(:final event):
        final a = _cellCentre(event.a), b = _cellCentre(event.b);
        final op = ref.read(gameControllerProvider).state.mode.op;
        _audio
          ..play(Sfx.pop)
          ..haptic(Haptic.medium);
        if (a != null && b != null && op != null) {
          final mid = (a + b) / 2;
          _particles
            ..burst(
              a,
              _palette.forValue(event.valueA),
              count: 10,
              speed: d(240),
              size: d(7),
            )
            ..burst(
              b,
              _palette.forValue(event.valueB),
              count: 10,
              speed: d(240),
              size: d(7),
            );
          _spawnFloat(
            mid,
            equationText(op, event.valueA, event.valueB),
            fredoka(d(22), weight: FontWeight.w700, color: AppColors.accent),
            d(48),
          );
          _spawnFloat(
            mid + Offset(0, d(26)),
            '+${event.points}',
            fredoka(d(15), weight: FontWeight.w700),
            d(40),
          );
        }
      case ClearBeat(:final event):
        final big = event.multiplier >= 2 || event.lineCount >= 2;
        _audio
          ..play(big ? Sfx.combo : Sfx.clear)
          ..haptic(big ? Haptic.heavy : Haptic.medium);
        if (big) {
          _shake.shake(
            d(4.0 + 2.0 * (event.multiplier + event.lineCount - 2).clamp(0, 4)),
          );
        }
        final o = _gridOrigin;
        if (o != null) {
          // Sweep sparks along every cleared cell, coloured like the tile.
          for (final e in event.clearedCells.entries) {
            _particles.burst(
              o + _geo.cellCentre(e.key),
              _palette.forValue(e.value),
              count: big ? 5 : 3,
              speed: d(big ? 300 : 220),
              size: d(6),
            );
          }
        }
        final at = _clearCentre(event);
        if (at != null) {
          final text = event.multiplier > 1
              ? '+${formatScore(event.points)}  ×${event.multiplier}'
              : '+${formatScore(event.points)}';
          _spawnFloat(
            at,
            text,
            fredoka(d(28), weight: FontWeight.w700, color: AppColors.accent),
            d(56),
          );
        }
    }
  }

  Offset? _clearCentre(ClearEvent e) {
    final o = _gridOrigin;
    if (o == null) return null;
    var sum = Offset.zero;
    for (final i in e.clearedCells.keys) {
      sum += _geo.cellCentre(i);
    }
    return o + sum / e.clearedCells.length.toDouble();
  }

  void _spawnFloat(Offset at, String text, TextStyle style, double rise) {
    _floatLayer.currentState?.spawn(at, text, style, rise);
  }

  void _celebrateBest() {
    final o = _gridOrigin;
    if (o == null) return;
    _audio
      ..play(Sfx.newBest)
      ..haptic(Haptic.heavy);
    final size = MediaQuery.sizeOf(context);
    _particles.confetti(
      Rect.fromLTWH(0, 0, size.width, size.height * 0.4),
      _palette.colors,
    );
    final c = o + Offset(_geo.size / 2, _geo.size / 2);
    _spawnFloat(
      c,
      'NEW BEST!',
      fredoka(
        _d(40),
        weight: FontWeight.w700,
        color: AppColors.accent,
        letterSpacing: 2,
      ),
      _d(80),
    );
  }

  // ----------------------------------------------------------------- actions

  void _pause() {
    _cancelDrag();
    _ctrl.pauseClock();
    setState(() => _paused = true);
  }

  void _resume() {
    setState(() => _paused = false);
    _ctrl.resumeClock();
  }

  void _restart() {
    setState(() => _paused = false);
    _ctrl.newRun();
    _ctrl.resumeClock();
  }

  bool _adBusy = false;

  /// Shows a rewarded ad during play (clock paused), then grants [reward]
  /// only if it was earned. If no ad is available nothing happens: the
  /// buttons are disabled in that case anyway.
  Future<void> _rewarded(RewardPlacement placement, VoidCallback reward) async {
    if (_adBusy) return;
    _adBusy = true;
    _cancelDrag();
    _ctrl.pauseClock();
    final result = await ref.read(adServiceProvider).showRewarded(placement);
    _adBusy = false;
    if (!mounted) return;
    if (!_paused) _ctrl.resumeClock();
    if (result == RewardResult.earned) reward();
  }

  /// After the ad closes, wait a beat so the player sees the tray, then swap
  /// the pieces with the staggered tray animation.
  Future<void> _dealNewPieces() async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    _audio
      ..play(Sfx.toggle)
      ..haptic(Haptic.medium);
    _ctrl.redeal();
  }

  void _noAdYet() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'No ad available right now. Check your connection and try again in a moment.',
            style: fredoka(_d(14), weight: FontWeight.w500),
          ),
          backgroundColor: AppColors.surface2,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _goHome() {
    _ctrl.pauseClock();
    Navigator.of(context).pop();
  }

  Future<void> _openGameOver() async {
    if (_gameOverOpen || !mounted) return;
    _gameOverOpen = true;
    _audio
      ..play(Sfx.gameOver)
      ..haptic(Haptic.heavy);
    final action = await Navigator.of(
      context,
    ).push<GameOverAction>(fadeRoute(const GameOverScreen()));
    _gameOverOpen = false;
    if (!mounted) return;
    switch (action) {
      case GameOverAction.reviveWithAd:
      case GameOverAction.reviveFree:
        final r = _ctrl.revive(viaAd: action == GameOverAction.reviveWithAd);
        if (r != null) {
          _audio
            ..play(Sfx.revive)
            ..haptic(Haptic.medium);
          final o0 = _gridOrigin;
          if (o0 != null) {
            for (final e in r.clearedCells.entries) {
              _particles.burst(
                o0 + _geo.cellCentre(e.key),
                _palette.forValue(e.value),
                count: 3,
                speed: _d(240),
                size: _d(6),
              );
            }
          }
          final o = _gridOrigin;
          if (o != null) {
            _spawnFloat(
              o + Offset(_geo.size / 2, _geo.size / 2),
              'REVIVED!',
              fredoka(
                _d(36),
                weight: FontWeight.w700,
                color: AppColors.accent,
                letterSpacing: 2,
              ),
              _d(60),
            );
          }
        }
      case GameOverAction.rescueWithAd:
      case GameOverAction.rescueFree:
        if (_ctrl.rescue(viaAd: action == GameOverAction.rescueWithAd)) {
          _audio
            ..play(Sfx.revive)
            ..haptic(Haptic.medium);
        }
      case GameOverAction.playAgain:
        _ctrl.newRun();
        _ctrl.resumeClock();
      case GameOverAction.home:
      case null:
        Navigator.of(context).pop();
    }
  }

  void _onViewChanged(GameView? prev, GameView next) {
    if (prev == null) return;
    if (next.placementSeq != prev.placementSeq && next.lastPlacement != null) {
      final r = next.lastPlacement!;
      final before = r.state.undo!;
      _anim.play(
        before.grid,
        r.placedIndices,
        before.tray[next.lastPlacementSlot]!.values,
        r,
      );
    } else if (next.boardSeq != prev.boardSeq) {
      _anim.snapTo(next.state.grid);
    }
    if (!prev.beatBest && next.beatBest) _celebrateBest();
    final placed = next.lastPlacement;
    if (next.placementSeq != prev.placementSeq &&
        placed != null &&
        placed.newTarget) {
      final o = _gridOrigin;
      if (o != null) {
        _spawnFloat(
          o + Offset(_geo.size / 2, _geo.size * 0.35),
          'NEW TARGET: ${next.state.target}',
          fredoka(
            _d(26),
            weight: FontWeight.w700,
            color: AppColors.accent,
            letterSpacing: 1,
          ),
          _d(40),
        );
      }
    }
    if (!prev.state.isGameOver && next.state.isGameOver) {
      _cancelDrag();
      _gameOverTimer?.cancel();
      // Let the last animation finish before covering the board.
      _gameOverTimer = Timer(const Duration(milliseconds: 900), _openGameOver);
    }
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    ref.listen<GameView>(gameControllerProvider, _onViewChanged);
    final view = ref.watch(gameControllerProvider);
    final s = view.state;
    final basePalette = ref.watch(paletteProvider);
    final palette = s.mode.isTarget ? basePalette.asLinear() : basePalette;
    _palette = palette;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _paused ? _resume() : _pause();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, cons) {
              final d = _d = Dims.fromSize(cons.biggest);
              _boardWidth = math.min(d(350), cons.maxWidth - 32);
              final fits = [
                for (var i = 0; i < 3; i++)
                  s.tray[i] != null && _ctrl.pieceFits(i),
              ];
              final dragPiece = _dragSlot == null ? null : s.tray[_dragSlot!];

              return Stack(
                key: _stackKey,
                children: [
                  AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(
                      offset: _shake.offset,
                      child: child,
                    ),
                    child: Center(
                      child: SizedBox(
                        width: _boardWidth,
                        child: Column(
                          children: [
                            SizedBox(height: d(20)),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                IconSquareButton(
                                  icon: Icons.pause_rounded,
                                  tooltip: 'Pause',
                                  onPressed: s.isGameOver ? null : _pause,
                                  d: d,
                                ),
                                Expanded(
                                  child: ScoreHeader(
                                    score: s.score,
                                    best: math.max(view.bestScore, s.score),
                                    progress: view.bestProgress,
                                    gapToBest: view.gapToBest,
                                    beatBest: view.beatBest,
                                    d: d,
                                  ),
                                ),
                                SizedBox(width: d.touch(44)),
                              ],
                            ),
                            SizedBox(height: d(10)),
                            if (s.mode.isTarget)
                              SizedBox(
                                height: d(30),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    TargetPill(
                                      op: s.mode.op!,
                                      target: s.target,
                                      d: d,
                                    ),
                                    if (s.combo >= 1) ...[
                                      SizedBox(width: d(8)),
                                      ComboPill(multiplier: s.combo + 1, d: d),
                                    ],
                                  ],
                                ),
                              )
                            else
                              ComboPill(multiplier: s.combo + 1, d: d),
                            SizedBox(height: d(12)),
                            KeyedSubtree(
                              key: _boardKey,
                              child: ValueListenableBuilder<GhostInfo>(
                                valueListenable: _ghostN,
                                builder: (context, ghost, _) => BoardPanel(
                                  width: _boardWidth,
                                  scale: d.s,
                                  animator: _anim,
                                  palette: palette,
                                  ghost: ghost,
                                ),
                              ),
                            ),
                            SizedBox(height: d(16)),
                            Expanded(
                              child: Center(
                                child: Tray(
                                  tray: s.tray,
                                  fits: fits,
                                  draggingSlot: _dragSlot,
                                  palette: palette,
                                  d: d,
                                  onPointerDown: _onPointerDown,
                                  onPointerMove: _onPointerMove,
                                  onPointerUp: _onPointerUp,
                                  onPointerCancel: _onPointerCancel,
                                ),
                              ),
                            ),
                            SizedBox(height: d(16)),
                            ValueListenableBuilder<bool>(
                              valueListenable: ref
                                  .watch(adServiceProvider)
                                  .rewardedReady,
                              builder: (context, adReady, _) {
                                final can = adReady && !_paused && !_adBusy;
                                return Row(
                                  children: [
                                    Expanded(
                                      child: RewardedButton(
                                        label: 'Undo',
                                        icon: Icons.undo_rounded,
                                        onPressed: can && _ctrl.canUndo
                                            ? () => _rewarded(
                                                RewardPlacement.undo,
                                                _ctrl.undo,
                                              )
                                            : null,
                                        onUnavailable: adReady
                                            ? null
                                            : _noAdYet,
                                        d: d,
                                      ),
                                    ),
                                    SizedBox(width: d(12)),
                                    Expanded(
                                      child: RewardedButton(
                                        label: 'New pieces',
                                        icon: Icons.shuffle_rounded,
                                        onPressed: can && _ctrl.canRedeal
                                            ? () => _rewarded(
                                                RewardPlacement.newPieces,
                                                _dealNewPieces,
                                              )
                                            : null,
                                        pulse: _ctrl.trayPartlyStuck,
                                        onUnavailable: adReady
                                            ? null
                                            : _noAdYet,
                                        d: d,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            SizedBox(height: d(24)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(child: ParticleLayer(controller: _particles)),

                  Positioned.fill(child: FloatLayer(key: _floatLayer)),

                  if (dragPiece != null)
                    ListenableBuilder(
                      listenable: Listenable.merge([_dragPosN, _ghostN]),
                      builder: (context, _) {
                        final tl = _dragTopLeft(dragPiece.shape);
                        return Positioned(
                          left: tl.dx,
                          top: tl.dy,
                          child: IgnorePointer(
                            child: PieceView(
                              piece: dragPiece,
                              cell: _geo.cell,
                              gap: _geo.gap,
                              palette: palette,
                              opacity: _snap == null ? 0.95 : 0.8,
                            ),
                          ),
                        );
                      },
                    ),

                  if (_showTip)
                    _ModeTipOverlay(
                      d: d,
                      mode: s.mode,
                      target: s.target,
                      palette: palette,
                      onDone: () {
                        ref.read(prefsRepositoryProvider).setTipSeen(s.mode);
                        setState(() => _showTip = false);
                        _ctrl.resumeClock();
                      },
                    ),
                  if (_paused)
                    _PauseOverlay(
                      d: d,
                      onResume: _resume,
                      onRestart: _restart,
                      onHome: _goHome,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Scrim extends StatelessWidget {
  const _Scrim({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      builder: (context, t, c) => Opacity(opacity: t, child: c),
      child: ColoredBox(
        color: AppColors.scrim,
        child: Center(child: child),
      ),
    ),
  );
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.d,
    required this.onResume,
    required this.onRestart,
    required this.onHome,
  });

  final Dims d;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => _Scrim(
    child: Container(
      width: d(320),
      padding: EdgeInsets.all(d(24)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(d(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Paused',
            textAlign: TextAlign.center,
            style: fredoka(d(34), weight: FontWeight.w700),
          ),
          SizedBox(height: d(20)),
          PrimaryButton(
            label: 'RESUME',
            icon: Icons.play_arrow_rounded,
            onPressed: onResume,
            d: d,
            height: 64,
            fontSize: 22,
            radius: 20,
          ),
          SizedBox(height: d(12)),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Home',
                  icon: Icons.home_rounded,
                  onPressed: onHome,
                  d: d,
                ),
              ),
              SizedBox(width: d(12)),
              Expanded(
                child: SecondaryButton(
                  label: 'Restart',
                  icon: Icons.replay_rounded,
                  onPressed: onRestart,
                  d: d,
                ),
              ),
            ],
          ),
          SizedBox(height: d(12)),
          Text(
            'Your game is saved when you go Home.',
            textAlign: TextAlign.center,
            style: fredoka(
              d(13),
              weight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Explains a maths mode the first time it's played.
class _ModeTipOverlay extends StatelessWidget {
  const _ModeTipOverlay({
    required this.d,
    required this.mode,
    required this.target,
    required this.palette,
    required this.onDone,
  });

  final Dims d;
  final GameMode mode;
  final int target;
  final TilePalette palette;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final op = mode.op!;
    final (a, b) = examplePair(op, target, mode.tileValues);
    Widget tile(int v) => Container(
      width: d(48),
      height: d(48),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.forValue(v),
        borderRadius: BorderRadius.circular(d(11)),
        border: Border.all(color: AppColors.accent, width: 2),
      ),
      child: Text(
        '$v',
        style: fredoka(
          d(22),
          weight: FontWeight.w700,
          color: AppColors.tileText,
        ),
      ),
    );
    return _Scrim(
      child: Container(
        width: d(330),
        padding: EdgeInsets.all(d(24)),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(d(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              modeTitle(mode),
              style: fredoka(d(30), weight: FontWeight.w700),
            ),
            SizedBox(height: d(8)),
            Text(
              ruleText(op, target),
              textAlign: TextAlign.center,
              style: fredoka(
                d(17),
                weight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
            SizedBox(height: d(20)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tile(a),
                  SizedBox(width: d(6)),
                  tile(b),
                  SizedBox(width: d(14)),
                  Text(
                    equationText(op, a, b),
                    style: fredoka(
                      d(20),
                      weight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: d(20)),
            Text(
              'The target changes with every new set of pieces. Full rows and columns still clear!',
              textAlign: TextAlign.center,
              style: fredoka(
                d(14),
                weight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
            SizedBox(height: d(20)),
            PrimaryButton(
              label: "LET'S GO",
              onPressed: onDone,
              d: d,
              height: 60,
              fontSize: 20,
              radius: 20,
            ),
          ],
        ),
      ),
    );
  }
}
