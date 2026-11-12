import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';

import '../../state/profile_controller.dart';
import '../../state/providers.dart';
import '../theme/colors.dart';
import '../theme/text.dart';
import '../widgets/common.dart';
import '../widgets/mode_text.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  static String _duration(int ms) {
    final m = ms ~/ 60000;
    if (m < 60) return '${m}m';
    return '${m ~/ 60}h ${m % 60}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider);
    final palette = ref.watch(paletteProvider);
    final st = p.stats;

    return ScreenFrame(
      builder: (context, d) {
        Widget value(String v) =>
            Text(v, style: fredoka(d(24), weight: FontWeight.w700));
        final cards = [
          StatCard(
            label: 'GAMES PLAYED',
            value: value(formatScore(st.gamesPlayed)),
            d: d,
          ),
          StatCard(
            label: 'AVERAGE SCORE',
            value: value(formatScore(st.averageScore)),
            d: d,
          ),
          StatCard(
            label: 'LINES CLEARED',
            value: value(formatScore(st.totalLines)),
            d: d,
          ),
          StatCard(
            label: 'MERGES',
            value: value(formatScore(st.totalMerges)),
            d: d,
          ),
          StatCard(
            label: 'BEST COMBO',
            value: value(st.bestCombo == 0 ? '—' : '×${st.bestCombo}'),
            d: d,
          ),
          StatCard(
            label: 'TIME PLAYED',
            value: value(_duration(st.playTimeMs)),
            d: d,
          ),
        ];
        return Column(
          children: [
            ScreenHeader(title: 'Stats', d: d),
            SizedBox(height: d(24)),
            Expanded(
              child: ListView(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: d(20),
                      vertical: d(16),
                    ),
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
                                  formatScore(p.bestScore),
                                  style: fredoka(
                                    d(28),
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: d(12)),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            CapsLabel('TOP TILE', d: d),
                            SizedBox(height: d(6)),
                            TileChip(value: p.bestTile, palette: palette, d: d),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: d(12)),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: d(20),
                      vertical: d(14),
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(d(20)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CapsLabel('BEST BY MODE', d: d),
                        SizedBox(height: d(8)),
                        for (final m in GameMode.values)
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: d(4)),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: d(44),
                                  child: Text(
                                    modeSymbol(m),
                                    style: fredoka(
                                      d(16),
                                      weight: FontWeight.w700,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    modeTitle(m),
                                    style: fredoka(
                                      d(17),
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  p.best(m) == 0 ? '—' : formatScore(p.best(m)),
                                  style: fredoka(
                                    d(17),
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: d(12)),
                  for (var i = 0; i < cards.length; i += 2) ...[
                    Row(
                      children: [
                        Expanded(child: cards[i]),
                        SizedBox(width: d(12)),
                        Expanded(child: cards[i + 1]),
                      ],
                    ),
                    SizedBox(height: d(12)),
                  ],
                ],
              ),
            ),
            SizedBox(height: d(24)),
            const BannerSlot(),
          ],
        );
      },
    );
  }
}
