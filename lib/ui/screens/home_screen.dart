import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';

import '../../state/game_controller.dart';
import '../../state/profile_controller.dart';
import '../../state/providers.dart';
import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';
import '../widgets/mode_text.dart';
import 'game_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'themes_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _play(BuildContext context, WidgetRef ref) {
    ref.read(gameControllerProvider.notifier).enterGame();
    Navigator.of(context).push(fadeRoute(const GameScreen()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final palette = ref.watch(paletteProvider);
    final resuming = ref.watch(
      gameControllerProvider.select(
        (v) => !v.runFinished && v.state.placements > 0,
      ),
    );

    return ScreenFrame(
      builder: (context, d) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CoinPill(coins: profile.coins, d: d),
              IconSquareButton(
                icon: Icons.settings_rounded,
                tooltip: 'Settings',
                onPressed: () => Navigator.of(
                  context,
                ).push(fadeRoute(const SettingsScreen())),
                d: d,
              ),
            ],
          ),
          SizedBox(height: d(24)),
          Expanded(
            child: _Logo(palette: palette, d: d),
          ),
          SizedBox(height: d(24)),
          _BestCard(
            mode: profile.selectedMode,
            best: profile.best(profile.selectedMode),
            topTile: profile.bestTile,
            palette: palette,
            d: d,
          ),
          SizedBox(height: d(16)),
          _ModePicker(
            selected: profile.selectedMode,
            onSelect: (m) =>
                ref.read(gameControllerProvider.notifier).selectMode(m),
            d: d,
          ),
          SizedBox(height: d(16)),
          PrimaryButton(
            label: resuming ? 'CONTINUE' : 'PLAY',
            icon: Icons.play_arrow_rounded,
            onPressed: () => _play(context, ref),
            d: d,
          ),
          SizedBox(height: d(24)),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Themes',
                  icon: Icons.grid_view_rounded,
                  onPressed: () => Navigator.of(
                    context,
                  ).push(fadeRoute(const ThemesScreen())),
                  d: d,
                ),
              ),
              SizedBox(width: d(12)),
              Expanded(
                child: SecondaryButton(
                  label: 'Stats',
                  icon: Icons.bar_chart_rounded,
                  onPressed: () => Navigator.of(
                    context,
                  ).push(fadeRoute(const StatsScreen())),
                  d: d,
                ),
              ),
            ],
          ),
          // Keep the banner well away from tappable controls.
          SizedBox(height: d(24)),
          const BannerSlot(),
        ],
      ),
    );
  }
}

/// 3×2 grid of tilted tiles + "MERGE BLAST", gently bobbing.
class _Logo extends StatefulWidget {
  const _Logo({required this.palette, required this.d});

  final TilePalette palette;
  final Dims d;

  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  static const _values = [2, 4, 8, 16, 32, 64];
  static const _rot = [-6.0, 3.0, -2.0, 4.0, -3.0, 6.0];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: d(216),
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Wrap(
                spacing: d(8),
                runSpacing: d(8),
                children: [
                  for (var i = 0; i < 6; i++)
                    Transform.rotate(
                      angle:
                          (_rot[i] +
                              (i.isEven ? 1.5 : -1.5) *
                                  Curves.easeInOut.transform(_c.value)) *
                          3.14159 /
                          180,
                      child: Container(
                        width: (d(216) - 2 * d(8)) / 3,
                        height: d(66),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: widget.palette.forValue(_values[i]),
                          borderRadius: BorderRadius.circular(d(16)),
                        ),
                        child: Text(
                          '${_values[i]}',
                          style: fredoka(
                            d(28),
                            weight: FontWeight.w700,
                            color: AppColors.tileText,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: d(20)),
          Semantics(
            header: true,
            label: 'Merge Blast',
            excludeSemantics: true,
            child: Text(
              'MERGE\nBLAST',
              textAlign: TextAlign.center,
              style: fredoka(
                d(48),
                weight: FontWeight.w700,
                letterSpacing: 1,
                height: 1,
              ),
            ),
          ),
          SizedBox(height: d(10)),
          Text(
            'Place. Merge. Clear.',
            style: fredoka(
              d(17),
              weight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _BestCard extends StatelessWidget {
  const _BestCard({
    required this.mode,
    required this.best,
    required this.topTile,
    required this.palette,
    required this.d,
  });

  final GameMode mode;
  final int best;
  final int topTile;
  final TilePalette palette;
  final Dims d;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: d(20), vertical: d(16)),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(d(20)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CapsLabel('BEST SCORE', d: d),
              SizedBox(height: d(2)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatScore(best),
                  style: fredoka(d(28), weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: d(12)),
        if (mode == GameMode.classic)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CapsLabel('TOP TILE', d: d),
              SizedBox(height: d(6)),
              TileChip(value: topTile, palette: palette, d: d),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              CapsLabel('MODE', d: d),
              SizedBox(height: d(6)),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: d(12),
                  vertical: d(4),
                ),
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(d(10)),
                ),
                child: Text(
                  '${mode.op!.symbol}  ${modeTitle(mode)}',
                  style: fredoka(
                    d(17),
                    weight: FontWeight.w700,
                    color: AppColors.tileText,
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Classic + the four maths modes. The tagline below explains the rule.
class _ModePicker extends StatelessWidget {
  const _ModePicker({
    required this.selected,
    required this.onSelect,
    required this.d,
  });

  final GameMode selected;
  final ValueChanged<GameMode> onSelect;
  final Dims d;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: EdgeInsets.all(d(4)),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(d(18)),
          ),
          child: Row(
            children: [
              for (final m in GameMode.values)
                Expanded(
                  child: Semantics(
                    selected: m == selected,
                    button: true,
                    label: '${modeTitle(m)} mode',
                    excludeSemantics: true,
                    child: Material(
                      color: m == selected
                          ? AppColors.accent
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(d(14)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onSelect(m),
                        child: SizedBox(
                          height: d.touch(52),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: d(4),
                                vertical: d(4),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    modeSymbol(m),
                                    style: fredoka(
                                      d(m == GameMode.classic ? 15 : 22),
                                      weight: FontWeight.w700,
                                      height: 1,
                                      color: m == selected
                                          ? AppColors.tileText
                                          : AppColors.text,
                                    ),
                                  ),
                                  SizedBox(height: d(2)),
                                  Text(
                                    modeTitle(m),
                                    style: fredoka(
                                      d(11),
                                      weight: FontWeight.w600,
                                      color: m == selected
                                          ? AppColors.tileText
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: d(8)),
        Text(
          modeTagline(selected),
          textAlign: TextAlign.center,
          style: fredoka(
            d(13),
            weight: FontWeight.w500,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
