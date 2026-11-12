import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/profile_controller.dart';
import '../theme/colors.dart';
import '../theme/dims.dart';
import '../theme/text.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';

/// Tile colour palettes, unlocked with coins earned by playing.
class ThemesScreen extends ConsumerWidget {
  const ThemesScreen({super.key});

  Future<void> _buy(
    BuildContext context,
    WidgetRef ref,
    TilePalette p,
    Dims d,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(d(24)),
        ),
        title: Text(
          'Unlock ${p.name}?',
          style: fredoka(d(22), weight: FontWeight.w700),
        ),
        content: Text(
          'This costs ${formatScore(p.price)} coins.',
          style: fredoka(
            d(16),
            weight: FontWeight.w500,
            color: AppColors.textMuted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: fredoka(d(16), color: AppColors.textMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Unlock',
              style: fredoka(
                d(16),
                weight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true) ref.read(profileProvider.notifier).buyTheme(p.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);

    return ScreenFrame(
      builder: (context, d) => Column(
        children: [
          ScreenHeader(
            title: 'Themes',
            d: d,
            trailing: CoinPill(coins: profile.coins, d: d),
          ),
          SizedBox(height: d(24)),
          Expanded(
            child: ListView.separated(
              itemCount: TilePalettes.all.length,
              separatorBuilder: (_, _) => SizedBox(height: d(12)),
              itemBuilder: (context, i) {
                final p = TilePalettes.all[i];
                return _ThemeCard(
                  palette: p,
                  owned: profile.owns(p.id),
                  selected: profile.selectedTheme == p.id,
                  coins: profile.coins,
                  d: d,
                  onSelect: () =>
                      ref.read(profileProvider.notifier).selectTheme(p.id),
                  onBuy: () => _buy(context, ref, p, d),
                );
              },
            ),
          ),
          SizedBox(height: d(24)),
          const BannerSlot(),
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.palette,
    required this.owned,
    required this.selected,
    required this.coins,
    required this.d,
    required this.onSelect,
    required this.onBuy,
  });

  final TilePalette palette;
  final bool owned;
  final bool selected;
  final int coins;
  final Dims d;
  final VoidCallback onSelect;
  final VoidCallback onBuy;

  static const _values = [2, 4, 8, 16, 32, 64, 128, 256];

  @override
  Widget build(BuildContext context) {
    final affordable = coins >= palette.price;
    final Widget action;
    if (selected) {
      action = Container(
        padding: EdgeInsets.symmetric(horizontal: d(14), vertical: d(8)),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.accent, width: 2),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'Selected',
          style: fredoka(
            d(15),
            weight: FontWeight.w700,
            color: AppColors.accent,
          ),
        ),
      );
    } else if (owned) {
      action = SizedBox(
        width: d(96),
        child: SecondaryButton(
          label: 'Use',
          onPressed: onSelect,
          d: d,
          height: 44,
        ),
      );
    } else {
      action = SizedBox(
        width: d(112),
        child: SecondaryButton(
          label: formatScore(palette.price),
          trailing: CoinIcon(size: d(18)),
          onPressed: affordable ? onBuy : null,
          d: d,
          height: 44,
        ),
      );
    }

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(d(20)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: owned ? onSelect : (affordable ? onBuy : null),
        child: Container(
          padding: EdgeInsets.all(d(16)),
          decoration: selected
              ? BoxDecoration(
                  border: Border.all(color: AppColors.accent, width: 2),
                  borderRadius: BorderRadius.circular(d(20)),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          palette.name,
                          style: fredoka(d(20), weight: FontWeight.w700),
                        ),
                        if (!owned)
                          Row(
                            children: [
                              CoinIcon(size: d(14)),
                              SizedBox(width: d(4)),
                              Text(
                                affordable
                                    ? 'Tap to unlock'
                                    : 'Need ${formatScore(palette.price - coins)} more',
                                style: fredoka(
                                  d(13),
                                  weight: FontWeight.w500,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  action,
                ],
              ),
              SizedBox(height: d(12)),
              Row(
                children: [
                  for (var i = 0; i < _values.length; i++) ...[
                    if (i > 0) SizedBox(width: d(4)),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: palette.forValue(_values[i]),
                            borderRadius: BorderRadius.circular(d(7)),
                          ),
                          child: FittedBox(
                            child: Padding(
                              padding: EdgeInsets.all(d(3)),
                              child: Text(
                                '${_values[i]}',
                                style: fredoka(
                                  d(13),
                                  weight: FontWeight.w700,
                                  color: AppColors.tileText,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
