/// Interstitial frequency rules, kept pure so they're unit-tested.
///
/// Interstitials only ever appear between runs (after game over, before the
/// next game). This class decides whether *that* moment is allowed:
/// at most once every [everyGames] finished games and at least [minGap]
/// apart, with the clock starting at app launch.
class InterstitialPacer {
  InterstitialPacer({
    required this.everyGames,
    required this.minGap,
    required DateTime appStart,
  }) : _lastShownAt = appStart;

  final int everyGames;
  final Duration minGap;

  int _gamesSinceLast = 0;
  DateTime _lastShownAt;

  int get gamesSinceLast => _gamesSinceLast;

  void onGameFinished() => _gamesSinceLast++;

  bool canShow(DateTime now) =>
      _gamesSinceLast >= everyGames && now.difference(_lastShownAt) >= minGap;

  void onShown(DateTime now) {
    _gamesSinceLast = 0;
    _lastShownAt = now;
  }
}
