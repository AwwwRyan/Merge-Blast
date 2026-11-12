import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/ads/ad_service.dart';
import '../services/ads/consent_service.dart';
import '../services/analytics/analytics_service.dart';
import '../services/audio/game_audio.dart';
import '../services/storage/prefs_repository.dart';
import '../ui/theme/colors.dart';
import 'profile_controller.dart';

/// Overridden in main() with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'),
);

final prefsRepositoryProvider = Provider<PrefsRepository>(
  (ref) => PrefsRepository(ref.watch(sharedPrefsProvider)),
);

/// Later: build from Firebase Remote Config via DifficultyConfig.fromJson.
final difficultyConfigProvider = Provider<DifficultyConfig>(
  (ref) => const DifficultyConfig(),
);

final engineProvider = Provider<GameEngine>(
  (ref) => GameEngine(config: ref.watch(difficultyConfigProvider)),
);

/// Swap for a Firebase-backed implementation later.
final analyticsProvider = Provider<AnalyticsService>(
  (ref) => DebugAnalyticsService(),
);

/// Active tile palette (Themes screen).
final paletteProvider = Provider<TilePalette>(
  (ref) => TilePalettes.byId(
    ref.watch(profileProvider.select((p) => p.selectedTheme)),
  ),
);

/// Overridden in main() with the AdMob implementation. Tests use NoAdService.
final adServiceProvider = Provider<AdService>((ref) => NoAdService());

/// Consent (UMP) is handled by the ad service.
final consentServiceProvider = Provider<ConsentService>(
  (ref) => ref.watch(adServiceProvider),
);

/// Sound, music and haptics. Overridden in main(); silent in tests.
final gameAudioProvider = Provider<GameAudio>((ref) => SilentGameAudio());
