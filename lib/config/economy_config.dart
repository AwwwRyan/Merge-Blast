/// Coin economy. Tune here.
abstract final class EconomyConfig {
  /// Score points per coin earned at the end of a run.
  static const int scorePerCoin = 100;

  /// Extra coins for beating your best.
  static const int newBestBonus = 10;

  static int coinsForRun({required int score, required bool newBest}) =>
      score ~/ scorePerCoin + (newBest && score > 0 ? newBestBonus : 0);
}
