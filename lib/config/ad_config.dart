/// All AdMob identifiers and ad pacing rules live here.
///
/// RELEASE: replace every TEST id below with your real ids from the AdMob
/// console, AND set the real AdMob *app* id in
/// android/app/build.gradle.kts (`admobAppId` manifest placeholder). The app
/// id can't live in Dart because Android reads it from the manifest.
abstract final class AdConfig {
  // --- Google's official Android TEST ids (safe to click in development).
  // https://developers.google.com/admob/android/test-ads
  static const String testAppId = 'ca-app-pub-3940256099942544~3347511713';

  static const String bannerUnitId = 'ca-app-pub-3940256099942544/6300978111';
  static const String interstitialUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String rewardedUnitId = 'ca-app-pub-3940256099942544/5224354917';

  // --- Interstitial pacing (between runs only).
  /// Show at most one interstitial every this many finished games.
  static const int interstitialEveryGames = 2;

  /// Minimum time between interstitials (also counted from app launch, so an
  /// interstitial can never appear right after opening the app).
  static const Duration interstitialMinGap = Duration(seconds: 60);

  // --- Ad content. The app targets 13+ (not designed for children).
  /// 'T' = teen. Keeps mature ads out.
  static const String maxAdContentRating = 'T';

  // --- Consent testing. Leave false/empty for release builds.
  /// Pretend the test device is in the EEA so the GDPR form shows.
  static const bool debugConsentInEea = false;

  /// Hashed device ids printed in logcat by the UMP SDK ("Use new
  /// ConsentDebugSettings.Builder().addTestDeviceHashedId(...)").
  static const List<String> consentTestDeviceIds = [];

  /// Retry delay after an ad fails to load (e.g. offline).
  static const Duration retryDelay = Duration(seconds: 30);
}
