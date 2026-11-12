import 'package:flutter_test/flutter_test.dart';
import 'package:merge_blast/services/ads/ad_pacing.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 12);
  InterstitialPacer pacer() => InterstitialPacer(
    everyGames: 2,
    minGap: const Duration(seconds: 60),
    appStart: t0,
  );

  test('never right after launch, even after 2 quick games', () {
    final p = pacer()
      ..onGameFinished()
      ..onGameFinished();
    expect(p.canShow(t0.add(const Duration(seconds: 59))), isFalse);
    expect(p.canShow(t0.add(const Duration(seconds: 60))), isTrue);
  });

  test('at most once every 2 games', () {
    final p = pacer()..onGameFinished();
    final later = t0.add(const Duration(minutes: 5));
    expect(p.canShow(later), isFalse, reason: 'only 1 game finished');
    p.onGameFinished();
    expect(p.canShow(later), isTrue);
    p.onShown(later);
    p.onGameFinished();
    expect(p.canShow(later.add(const Duration(minutes: 5))), isFalse);
    p.onGameFinished();
    expect(p.canShow(later.add(const Duration(minutes: 5))), isTrue);
  });

  test('at least 60 seconds apart', () {
    final p = pacer()
      ..onGameFinished()
      ..onGameFinished();
    final shown = t0.add(const Duration(minutes: 2));
    p.onShown(shown);
    p
      ..onGameFinished()
      ..onGameFinished();
    expect(p.canShow(shown.add(const Duration(seconds: 30))), isFalse);
    expect(p.canShow(shown.add(const Duration(seconds: 61))), isTrue);
  });
}
