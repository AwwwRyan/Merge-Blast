import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:merge_blast/services/ads/ad_service.dart';

/// Test double: configurable readiness and outcome, records every call.
class FakeAdService implements AdService {
  FakeAdService({bool ready = true, this.result = RewardResult.earned}) {
    _ready.value = ready;
  }

  final _ready = ValueNotifier(false);
  RewardResult result;
  final List<RewardPlacement> shown = [];
  int interstitialRequests = 0;
  int runsFinished = 0;

  @override
  Future<void> initialize() async {}

  @override
  ValueListenable<bool> get adsReady => _ready;

  @override
  ValueListenable<bool> get rewardedReady => _ready;

  @override
  Future<RewardResult> showRewarded(RewardPlacement placement) async {
    if (!_ready.value) return RewardResult.unavailable;
    shown.add(placement);
    return result;
  }

  @override
  void onRunFinished() => runsFinished++;

  @override
  Future<void> maybeShowInterstitialBetweenRuns() async =>
      interstitialRequests++;

  @override
  Widget? buildBanner() => const SizedBox(key: ValueKey('fake-banner'));

  @override
  ValueListenable<bool> get privacyOptionsRequired => ValueNotifier(true);

  @override
  Future<void> showPrivacyOptionsForm() async {}
}
