import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../config/ad_config.dart';
import '../analytics/analytics_service.dart';
import 'ad_pacing.dart';
import 'ad_service.dart';

/// Google Mobile Ads + UMP consent. The only file that imports the SDK
/// (together with the banner widget below).
class AdMobAdService implements AdService {
  AdMobAdService(this._analytics);

  final AnalyticsService _analytics;

  final _rewardedReady = ValueNotifier(false);
  final _privacyRequired = ValueNotifier(false);
  final _sdkReady = ValueNotifier(false);

  final InterstitialPacer _pacer = InterstitialPacer(
    everyGames: AdConfig.interstitialEveryGames,
    minGap: AdConfig.interstitialMinGap,
    appStart: DateTime.now(),
  );

  RewardedAd? _rewarded;
  InterstitialAd? _interstitial;
  bool _loadingRewarded = false;
  bool _loadingInterstitial = false;
  bool _showingFullScreen = false;
  Timer? _rewardedRetry;
  Timer? _interstitialRetry;
  bool _initStarted = false;

  @override
  ValueListenable<bool> get rewardedReady => _rewardedReady;

  @override
  ValueListenable<bool> get privacyOptionsRequired => _privacyRequired;

  @override
  ValueListenable<bool> get adsReady => _sdkReady;

  // ------------------------------------------------------------- consent

  @override
  Future<void> initialize() async {
    if (_initStarted) return;
    _initStarted = true;
    try {
      // Consent from a previous session may already allow ads: start early.
      if (await ConsentInformation.instance.canRequestAds()) {
        unawaited(_startSdk());
      }

      final done = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        _consentParams(),
        () async {
          await ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (error != null) debugPrint('Consent form: ${error.message}');
          });
          if (!done.isCompleted) done.complete();
        },
        (error) {
          // Offline etc.: fall back to whatever consent state is cached.
          debugPrint('Consent info update failed: ${error.message}');
          if (!done.isCompleted) done.complete();
        },
      );
      await done.future;
      await _refreshPrivacyStatus();
      if (await ConsentInformation.instance.canRequestAds()) await _startSdk();
    } catch (e) {
      debugPrint('Ad init failed: $e');
    }
  }

  ConsentRequestParameters _consentParams() => ConsentRequestParameters(
    consentDebugSettings: AdConfig.debugConsentInEea
        ? ConsentDebugSettings(
            debugGeography: DebugGeography.debugGeographyEea,
            testIdentifiers: AdConfig.consentTestDeviceIds,
          )
        : null,
  );

  Future<void> _refreshPrivacyStatus() async {
    final status = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus();
    _privacyRequired.value = status == PrivacyOptionsRequirementStatus.required;
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) debugPrint('Privacy options: ${error.message}');
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    await _refreshPrivacyStatus();
    if (await ConsentInformation.instance.canRequestAds()) await _startSdk();
  }

  Future<void> _startSdk() async {
    if (_sdkReady.value) return;
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: AdConfig.maxAdContentRating),
    );
    await MobileAds.instance.initialize();
    _sdkReady.value = true;
    _loadRewarded();
    _loadInterstitial();
  }

  // ------------------------------------------------------------ rewarded

  void _loadRewarded() {
    if (!_sdkReady.value || _rewarded != null || _loadingRewarded) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: AdConfig.rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewarded = false;
          _rewarded = ad;
          _rewardedReady.value = true;
        },
        onAdFailedToLoad: (error) {
          _loadingRewarded = false;
          _rewardedReady.value = false;
          _rewardedRetry?.cancel();
          _rewardedRetry = Timer(AdConfig.retryDelay, _loadRewarded);
        },
      ),
    );
  }

  @override
  Future<RewardResult> showRewarded(RewardPlacement placement) async {
    final ad = _rewarded;
    if (ad == null || _showingFullScreen) return RewardResult.unavailable;
    _rewarded = null;
    _rewardedReady.value = false;
    _showingFullScreen = true;

    var earned = false;
    final result = Completer<RewardResult>();
    void finish(RewardResult r) {
      if (!result.isCompleted) result.complete(r);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) =>
          _analytics.rewardedShown(placement.analyticsName),
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        finish(earned ? RewardResult.earned : RewardResult.dismissed);
      },
      onAdFailedToShowFullScreenContent: (a, error) {
        a.dispose();
        finish(RewardResult.unavailable);
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (_, _) {
          earned = true;
          _analytics.rewardedEarned(placement.analyticsName);
        },
      );
    } catch (e) {
      finish(RewardResult.unavailable);
    }
    final r = await result.future;
    _showingFullScreen = false;
    _loadRewarded(); // preload the next one
    return r;
  }

  // -------------------------------------------------------- interstitial

  void _loadInterstitial() {
    if (!_sdkReady.value || _interstitial != null || _loadingInterstitial) {
      return;
    }
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (error) {
          _loadingInterstitial = false;
          _interstitialRetry?.cancel();
          _interstitialRetry = Timer(AdConfig.retryDelay, _loadInterstitial);
        },
      ),
    );
  }

  @override
  void onRunFinished() => _pacer.onGameFinished();

  @override
  Future<void> maybeShowInterstitialBetweenRuns() async {
    final ad = _interstitial;
    if (ad == null || _showingFullScreen || !_pacer.canShow(DateTime.now())) {
      return;
    }
    _interstitial = null;
    _showingFullScreen = true;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) {
        _pacer.onShown(DateTime.now());
        _analytics.interstitialShown();
      },
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        if (!done.isCompleted) done.complete();
      },
    );
    try {
      await ad.show();
      await done.future;
    } catch (_) {
      // Skip silently.
    }
    _showingFullScreen = false;
    _loadInterstitial();
  }

  // -------------------------------------------------------------- banner

  @override
  Widget? buildBanner() => _sdkReady.value ? const _BannerAdView() : null;
}

/// Standard 320×50 banner. Loads on mount, disposes on unmount; shows
/// nothing until (and unless) an ad loads.
class _BannerAdView extends StatefulWidget {
  const _BannerAdView();

  @override
  State<_BannerAdView> createState() => _BannerAdViewState();
}

class _BannerAdViewState extends State<_BannerAdView> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _ad = BannerAd(
      adUnitId: AdConfig.bannerUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _ad = null;
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return AdWidget(ad: ad);
  }
}
