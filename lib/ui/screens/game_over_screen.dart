import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';

import '../../services/ads/ad_service.dart';
import '../../state/game_controller.dart';
import '../../state/profile_controller.dart';
import '../../state/providers.dart';
import '../fx/particles.dart';
import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';

enum GameOverAction {
  reviveWithAd,
  reviveFree,
  rescueWithAd,
  rescueFree,
  home,
  playAgain,
}

/// Game over: score, best, top tile, then either the revive offer (once per
/// run, only when worth it, 5-second countdown) or the results with coins.
class GameOverScreen extends ConsumerStatefulWidget {
  const GameOverScreen({super.key});

  @override
  ConsumerState<GameOverScreen> createState() => _GameOverScreenState();
}

class _GameOverScreenState extends ConsumerState<GameOverScreen>
    with TickerProviderStateMixin {
  static const _reviveSeconds = 5;

  late final GameController _ctrl = ref.read(gameControllerProvider.notifier);
  late final ReviveOffer _offer = _ctrl.reviveOffer;
  late final AnimationController _countdown;
  late final ParticleController _confetti = ParticleController(this);

  /// When a revive isn't on offer (run not worth it, or already used), the
  /// player can still get 3 new pieces that fit, once per run.
  late final bool _isRescue = !_offer.eligible && _ctrl.canRescue;

  late bool _offering =
      (_offer.eligible || _isRescue) &&
      !ref.read(gameControllerProvider).runFinished;

  @override
  void initState() {
    super.initState();
    // Created eagerly: a lazy controller first touched in dispose() crashes.
    _countdown = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _reviveSeconds),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final v = ref.read(gameControllerProvider);
      if (v.state.score > v.bestAtStart && v.state.score > 0) {
        final size = MediaQuery.sizeOf(context);
        _confetti.confetti(
          Rect.fromLTWH(0, 0, size.width, size.height * 0.35),
          ref.read(paletteProvider).colors,
          count: 150,
        );
      }
      if (_offering) {
        _ctrl.logReviveOffered();
        _countdown
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed) _decline();
          })
          ..forward();
      } else {
        _ctrl.finishRun();
      }
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    _countdown.dispose();
    super.dispose();
  }

  void _decline() {
    if (!_offering || !mounted) return;
    _countdown.stop();
    setState(() => _offering = false);
    _ctrl.finishRun();
  }

  bool _busy = false;
  AdService get _ads => ref.read(adServiceProvider);

  /// Revive: watch an ad, or free when no ad is available (e.g. offline).
  /// Closing the ad early counts as "No thanks".
  Future<void> _revive() async {
    if (_busy) return;
    _busy = true;
    _countdown.stop();
    final result = _ads.rewardedReady.value
        ? await _ads.showRewarded(
            _isRescue ? RewardPlacement.rescue : RewardPlacement.revive,
          )
        : RewardResult.unavailable;
    _busy = false;
    if (!mounted) return;
    switch (result) {
      case RewardResult.earned:
        Navigator.of(context).pop(
          _isRescue ? GameOverAction.rescueWithAd : GameOverAction.reviveWithAd,
        );
      case RewardResult.unavailable:
        Navigator.of(context).pop(
          _isRescue ? GameOverAction.rescueFree : GameOverAction.reviveFree,
        );
      case RewardResult.dismissed:
        _decline();
    }
  }

  Future<void> _doubleCoins() async {
    if (_busy) return;
    _busy = true;
    final result = await _ads.showRewarded(RewardPlacement.doubleCoins);
    _busy = false;
    if (result == RewardResult.earned) _ctrl.doubleCoins();
  }

  /// Leaving towards Home or the next game is the only moment an
  /// interstitial may appear (pacing decides; never over the revive offer).
  Future<void> _leave(GameOverAction action) async {
    if (_busy) return;
    _busy = true;
    _ctrl.finishRun();
    await _ads.maybeShowInterstitialBetweenRuns();
    _busy = false;
    if (mounted) Navigator.of(context).pop(action);
  }

  String get _gapText {
    if (_isRescue) return 'Get 3 new pieces that fit and keep playing';
    if (_offer.isNewBest) return "You're on a new best. Keep it going!";
    final best = ref.read(gameControllerProvider).bestAtStart;
    if (best <= 0) return 'Clear 3 rows and keep this run going';
    final gap = formatScore(_offer.gapToBest);
    return _offer.gapToBest <= best * 0.3
        ? 'Only $gap points from your best!'
        : '$gap points from your best';
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(gameControllerProvider);
    final palette = ref.watch(paletteProvider);
    final coins = ref.watch(profileProvider.select((p) => p.coins));
    final s = view.state;
    final newBest =
        view.summary?.isNewBest ?? (s.score > view.bestAtStart && s.score > 0);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _offering ? _decline() : _leave(GameOverAction.home);
      },
      child: Stack(
        children: [
          ScreenFrame(
            padding: (d) => EdgeInsets.all(d(24)),
            builder: (context, d) => Column(
              children: [
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No space left',
                            style: fredoka(d(34), weight: FontWeight.w700),
                          ),
                          SizedBox(height: d(8)),
                          if (newBest)
                            _NewBestChip(d: d)
                          else
                            CapsLabel('SCORE', d: d, size: 15),
                          SizedBox(height: d(8)),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: s.score.toDouble()),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => Text(
                              formatScore(v.round()),
                              style: fredoka(
                                d(64),
                                weight: FontWeight.w700,
                                height: 1,
                              ),
                            ),
                          ),
                          SizedBox(height: d(20)),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _MiniCard(
                                d: d,
                                label: 'BEST',
                                child: Text(
                                  formatScore(
                                    math.max(view.bestScore, s.score),
                                  ),
                                  style: fredoka(
                                    d(20),
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              SizedBox(width: d(12)),
                              if (s.mode.isTarget)
                                _MiniCard(
                                  d: d,
                                  label: 'PAIRS',
                                  center: true,
                                  child: Text(
                                    formatScore(s.merges),
                                    style: fredoka(
                                      d(20),
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              else
                                _MiniCard(
                                  d: d,
                                  label: 'TOP TILE',
                                  center: true,
                                  child: TileChip(
                                    value: s.topTile,
                                    palette: palette,
                                    d: d,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: d(20)),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SizeTransition(sizeFactor: a, child: c),
                  ),
                  child: ValueListenableBuilder<bool>(
                    key: ValueKey(_offering),
                    valueListenable: ref.watch(adServiceProvider).rewardedReady,
                    builder: (context, adReady, _) => _offering
                        ? _ReviveCard(
                            d: d,
                            countdown: _countdown,
                            seconds: _reviveSeconds,
                            gapText: _gapText,
                            rescue: _isRescue,
                            adAvailable: adReady,
                            onRevive: _revive,
                            onDecline: _decline,
                          )
                        : _CoinsCard(
                            d: d,
                            summary: view.summary,
                            balance: coins,
                            adAvailable: adReady,
                            onDouble: _doubleCoins,
                          ),
                  ),
                ),
                SizedBox(height: d(20)),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Home',
                        icon: Icons.home_rounded,
                        onPressed: () => _leave(GameOverAction.home),
                        d: d,
                      ),
                    ),
                    SizedBox(width: d(12)),
                    Expanded(
                      child: SecondaryButton(
                        label: 'Play again',
                        icon: Icons.replay_rounded,
                        onPressed: () => _leave(GameOverAction.playAgain),
                        d: d,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned.fill(child: ParticleLayer(controller: _confetti)),
        ],
      ),
    );
  }
}

class _NewBestChip extends StatelessWidget {
  const _NewBestChip({required this.d});
  final Dims d;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 600),
    curve: Curves.elasticOut,
    builder: (context, t, child) => Transform.scale(scale: t, child: child),
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: d(14), vertical: d(4)),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'NEW BEST!',
        style: fredoka(
          d(15),
          weight: FontWeight.w700,
          color: AppColors.tileText,
          letterSpacing: 1,
        ),
      ),
    ),
  );
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.d,
    required this.label,
    required this.child,
    this.center = false,
  });

  final Dims d;
  final String label;
  final Widget child;
  final bool center;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: d(16), vertical: d(10)),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(d(14)),
    ),
    child: Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        CapsLabel(label, d: d, size: 12),
        SizedBox(height: d(center ? 4 : 2)),
        child,
      ],
    ),
  );
}

class _ReviveCard extends StatelessWidget {
  const _ReviveCard({
    required this.d,
    required this.countdown,
    required this.seconds,
    required this.gapText,
    required this.rescue,
    required this.adAvailable,
    required this.onRevive,
    required this.onDecline,
  });

  final Dims d;
  final Animation<double> countdown;
  final int seconds;
  final String gapText;
  final bool rescue;
  final bool adAvailable;
  final VoidCallback onRevive;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.fromLTRB(d(20), d(24), d(20), d(20)),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(d(24)),
    ),
    child: Column(
      children: [
        AnimatedBuilder(
          animation: countdown,
          builder: (context, _) {
            final left = (seconds * (1 - countdown.value)).ceil().clamp(
              0,
              seconds,
            );
            return Semantics(
              label: '$left seconds left to revive',
              child: SizedBox.square(
                dimension: d(84),
                child: CustomPaint(
                  painter: _RingPainter(1 - countdown.value, d(8)),
                  child: Center(
                    child: Text(
                      '$left',
                      style: fredoka(d(34), weight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        SizedBox(height: d(16)),
        Text(
          rescue ? 'No moves left' : 'Keep going?',
          style: fredoka(d(24), weight: FontWeight.w700),
        ),
        SizedBox(height: d(6)),
        Text(
          gapText,
          textAlign: TextAlign.center,
          style: fredoka(
            d(16),
            weight: FontWeight.w600,
            color: AppColors.accent,
          ),
        ),
        SizedBox(height: d(4)),
        Text(
          adAvailable
              ? (rescue
                    ? 'Watch a short ad to get 3 new pieces'
                    : 'Watch a short ad to clear 3 rows and continue')
              : "No ad available right now. This one's free!",
          textAlign: TextAlign.center,
          style: fredoka(
            d(15),
            weight: FontWeight.w500,
            color: AppColors.textMuted,
          ),
        ),
        SizedBox(height: d(16)),
        PrimaryButton(
          label: rescue
              ? (adAvailable ? 'NEW PIECES' : 'NEW PIECES (FREE)')
              : (adAvailable ? 'REVIVE (WATCH AD)' : 'REVIVE (FREE)'),
          icon: rescue ? Icons.shuffle_rounded : Icons.smart_display_rounded,
          trailing: rescue && adAvailable ? _DarkAdBadge(d: d) : null,
          onPressed: onRevive,
          d: d,
          height: 64,
          fontSize: 20,
          radius: 20,
        ),
        SizedBox(height: d(8)),
        SizedBox(
          height: d.touch(44),
          child: TextButton(
            onPressed: onDecline,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textMuted,
              padding: EdgeInsets.symmetric(horizontal: d(16)),
            ),
            child: Text(
              'No thanks',
              style: fredoka(
                d(16),
                weight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.stroke);

  final double fraction;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = AppColors.surface2
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}

class _CoinsCard extends StatelessWidget {
  const _CoinsCard({
    required this.d,
    required this.summary,
    required this.balance,
    required this.adAvailable,
    required this.onDouble,
  });

  final Dims d;
  final RunSummary? summary;
  final int balance;
  final bool adAvailable;
  final VoidCallback onDouble;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final earned = s?.totalCoins ?? 0;
    final canDouble = s != null && !s.coinsDoubled && s.coins > 0;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(d(20)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(d(24)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CoinIcon(size: d(30)),
              SizedBox(width: d(10)),
              TweenAnimationBuilder<double>(
                tween: Tween(end: earned.toDouble()),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Text(
                  '+${v.round()} coins',
                  style: fredoka(d(26), weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          SizedBox(height: d(4)),
          Text(
            'Balance ${formatScore(balance)}',
            style: fredoka(
              d(14),
              weight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
          SizedBox(height: d(16)),
          if (s != null && s.coinsDoubled)
            SecondaryButton(
              label: 'Coins doubled!',
              icon: Icons.check_rounded,
              onPressed: null,
              d: d,
            )
          else
            RewardedButton(
              label: canDouble ? '2× coins (+${s.coins})' : '2× coins',
              icon: Icons.smart_display_rounded,
              onPressed: canDouble && adAvailable ? onDouble : null,
              d: d,
            ),
        ],
      ),
    );
  }
}

/// AD badge for use on the yellow primary button (dark on yellow).
class _DarkAdBadge extends StatelessWidget {
  const _DarkAdBadge({required this.d});
  final Dims d;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: d(7), vertical: d(2)),
    decoration: BoxDecoration(
      color: AppColors.tileText,
      borderRadius: BorderRadius.circular(d(6)),
    ),
    child: Text(
      'AD',
      style: fredoka(d(12), weight: FontWeight.w700, color: AppColors.accent),
    ),
  );
}
