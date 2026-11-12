import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services/audio/game_audio.dart';
import 'state/providers.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme/colors.dart';
import 'ui/widgets/buttons.dart';

class MergeBlastApp extends ConsumerStatefulWidget {
  const MergeBlastApp({super.key});

  @override
  ConsumerState<MergeBlastApp> createState() => _MergeBlastAppState();
}

class _MergeBlastAppState extends ConsumerState<MergeBlastApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final audio = ref.read(gameAudioProvider);
    UiFeedback.onTap = () {
      audio.play(Sfx.tap);
      audio.haptic(Haptic.selection);
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    UiFeedback.onTap = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final audio = ref.read(gameAudioProvider);
    if (state == AppLifecycleState.resumed) {
      audio.onAppResumed();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      audio.onAppPaused();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Merge Blast',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        fontFamily: 'Fredoka',
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.accent,
          onPrimary: AppColors.tileText,
          surface: AppColors.surface,
          onSurface: AppColors.text,
        ),
        splashFactory: InkRipple.splashFactory,
      ),
      home: const HomeScreen(),
    );
  }
}
