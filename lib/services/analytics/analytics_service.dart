import 'package:flutter/foundation.dart';

/// Gameplay analytics hooks. Wire to Firebase Analytics later by implementing
/// this interface. Events carry only game data: no personal, device or
/// location profiling.
abstract class AnalyticsService {
  void runStart({required String mode, required bool resumed});

  void runEnd({
    required String mode,
    required int score,
    required int topTile,
    required int durationSeconds,
    required int placements,
    required bool revived,
  });

  void reviveOffered({required int gapToBest});

  void reviveAccepted({required bool viaAd});

  /// [placement]: 'revive' | 'undo' | 'new_pieces' | 'double_coins'.
  void rewardedShown(String placement);

  void rewardedEarned(String placement);

  void interstitialShown();
}

/// Logs to the console in debug builds; does nothing in release.
class DebugAnalyticsService implements AnalyticsService {
  void _log(String name, [Map<String, Object?> params = const {}]) {
    if (kDebugMode) debugPrint('[analytics] $name $params');
  }

  @override
  void runStart({required String mode, required bool resumed}) =>
      _log('run_start', {'mode': mode, 'resumed': resumed});

  @override
  void runEnd({
    required String mode,
    required int score,
    required int topTile,
    required int durationSeconds,
    required int placements,
    required bool revived,
  }) => _log('run_end', {
    'mode': mode,
    'score': score,
    'top_tile': topTile,
    'duration_s': durationSeconds,
    'placements': placements,
    'revived': revived,
  });

  @override
  void reviveOffered({required int gapToBest}) =>
      _log('revive_offered', {'gap_to_best': gapToBest});

  @override
  void reviveAccepted({required bool viaAd}) =>
      _log('revive_accepted', {'via_ad': viaAd});

  @override
  void rewardedShown(String placement) =>
      _log('rewarded_shown', {'placement': placement});

  @override
  void rewardedEarned(String placement) =>
      _log('rewarded_earned', {'placement': placement});

  @override
  void interstitialShown() => _log('interstitial_shown');
}
