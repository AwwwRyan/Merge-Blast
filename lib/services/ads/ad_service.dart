import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'consent_service.dart';

/// Where a rewarded ad is shown. Each one states its reward in the UI.
enum RewardPlacement {
  revive('revive'),
  undo('undo'),
  newPieces('new_pieces'),
  rescue('rescue'),
  doubleCoins('double_coins');

  const RewardPlacement(this.analyticsName);
  final String analyticsName;
}

enum RewardResult {
  /// The user watched the ad and earned the reward.
  earned,

  /// The ad was shown but closed before the reward was earned.
  dismissed,

  /// No ad was available (offline, no fill, consent not given...).
  unavailable,
}

/// Everything gameplay and UI code may know about ads. Gameplay code never
/// touches the SDK directly.
abstract class AdService implements ConsentService {
  /// Gathers consent (UMP) and starts the SDK. Safe to call once at launch.
  Future<void> initialize();

  /// True once consent allows ads and the SDK has started.
  ValueListenable<bool> get adsReady;

  /// Whether a rewarded ad is loaded and ready right now.
  ValueListenable<bool> get rewardedReady;

  /// Shows a rewarded ad for [placement]. Never throws.
  Future<RewardResult> showRewarded(RewardPlacement placement);

  /// Call when a run ends for good (counts towards interstitial pacing).
  void onRunFinished();

  /// Between runs only: shows an interstitial if pacing allows and one is
  /// loaded; otherwise returns immediately. Completes when it's dismissed.
  Future<void> maybeShowInterstitialBetweenRuns();

  /// A 320×50 banner for menu screens (Home, Stats, Themes), or null when
  /// ads aren't available. Never used on the gameplay screen.
  Widget? buildBanner();
}

/// No ads at all (tests, or before the SDK is ready). Rewarded placements
/// report [RewardResult.unavailable].
class NoAdService implements AdService {
  final _ready = ValueNotifier(false);

  @override
  Future<void> initialize() async {}

  @override
  ValueListenable<bool> get rewardedReady => _ready;

  @override
  ValueListenable<bool> get adsReady => _ready;

  @override
  Future<RewardResult> showRewarded(RewardPlacement placement) async =>
      RewardResult.unavailable;

  @override
  void onRunFinished() {}

  @override
  Future<void> maybeShowInterstitialBetweenRuns() async {}

  @override
  Widget? buildBanner() => null;

  @override
  ValueListenable<bool> get privacyOptionsRequired => ValueNotifier(false);

  @override
  Future<void> showPrivacyOptionsForm() async {}
}
