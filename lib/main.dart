import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/ads/admob_ad_service.dart';
import 'services/analytics/analytics_service.dart';
import 'services/audio/game_audio.dart';
import 'services/storage/prefs_repository.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF14162B),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  final prefs = await SharedPreferences.getInstance();
  final analytics = DebugAnalyticsService();
  final ads = AdMobAdService(analytics);
  final repo = PrefsRepository(prefs);
  final audio = AudioplayersGameAudio(
    sound: repo.sound,
    music: repo.music,
    haptics: repo.haptics,
  );
  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        analyticsProvider.overrideWithValue(analytics),
        adServiceProvider.overrideWithValue(ads),
        gameAudioProvider.overrideWithValue(audio),
      ],
      child: const MergeBlastApp(),
    ),
  );
  // Consent form (if required) shows over the first screen; ads load after.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    ads.initialize();
    audio.init();
  });
}
