import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:merge_blast_engine/engine.dart';

import '../services/storage/prefs_repository.dart';
import '../ui/theme/colors.dart';
import 'providers.dart';

class Profile {
  const Profile({
    required this.coins,
    required this.bests,
    required this.selectedMode,
    required this.bestTile,
    required this.stats,
    required this.unlockedThemes,
    required this.selectedTheme,
  });

  final int coins;

  /// Best score per mode.
  final Map<GameMode, int> bests;
  final GameMode selectedMode;

  int best(GameMode m) => bests[m] ?? 0;

  /// Classic best (shorthand).
  int get bestScore => best(GameMode.classic);
  final int bestTile;
  final LifetimeStats stats;
  final Set<String> unlockedThemes;
  final String selectedTheme;

  bool owns(String themeId) =>
      themeId == TilePalettes.classic.id || unlockedThemes.contains(themeId);

  Profile copyWith({
    int? coins,
    Map<GameMode, int>? bests,
    GameMode? selectedMode,
    int? bestTile,
    LifetimeStats? stats,
    Set<String>? unlockedThemes,
    String? selectedTheme,
  }) => Profile(
    coins: coins ?? this.coins,
    bests: bests ?? this.bests,
    selectedMode: selectedMode ?? this.selectedMode,
    bestTile: bestTile ?? this.bestTile,
    stats: stats ?? this.stats,
    unlockedThemes: unlockedThemes ?? this.unlockedThemes,
    selectedTheme: selectedTheme ?? this.selectedTheme,
  );
}

final profileProvider = NotifierProvider<ProfileController, Profile>(
  ProfileController.new,
);

/// Single writer for records, coins, stats and themes.
class ProfileController extends Notifier<Profile> {
  late PrefsRepository _repo;

  @override
  Profile build() {
    _repo = ref.watch(prefsRepositoryProvider);
    return Profile(
      coins: _repo.coins,
      bests: {for (final m in GameMode.values) m: _repo.bestScoreFor(m)},
      selectedMode: _repo.selectedMode,
      bestTile: _repo.bestTile,
      stats: _repo.stats,
      unlockedThemes: _repo.unlockedThemes,
      selectedTheme: TilePalettes.byId(_repo.selectedTheme).id,
    );
  }

  /// Called live during a run so records are never lost. Top tile is a
  /// Classic record only.
  void updateRecords({
    required GameMode mode,
    required int score,
    required int topTile,
  }) {
    var p = state;
    if (score > p.best(mode)) {
      p = p.copyWith(bests: {...p.bests, mode: score});
      unawaited(_repo.setBestScoreFor(mode, score));
    }
    if (mode == GameMode.classic && topTile > p.bestTile) {
      p = p.copyWith(bestTile: topTile);
      unawaited(_repo.setBestTile(topTile));
    }
    if (!identical(p, state)) state = p;
  }

  void selectMode(GameMode m) {
    if (m == state.selectedMode) return;
    state = state.copyWith(selectedMode: m);
    unawaited(_repo.setSelectedMode(m));
  }

  void addCoins(int amount) {
    if (amount <= 0) return;
    state = state.copyWith(coins: state.coins + amount);
    unawaited(_repo.setCoins(state.coins));
  }

  void recordRun({
    required int score,
    required int lines,
    required int merges,
    required int maxCombo,
    required int playTimeMs,
  }) {
    final s = state.stats;
    final next = LifetimeStats(
      gamesPlayed: s.gamesPlayed + 1,
      totalScore: s.totalScore + score,
      totalLines: s.totalLines + lines,
      totalMerges: s.totalMerges + merges,
      bestCombo: math.max(s.bestCombo, maxCombo),
      playTimeMs: s.playTimeMs + playTimeMs,
    );
    state = state.copyWith(stats: next);
    unawaited(_repo.setStats(next));
  }

  /// Buys [themeId] if affordable. Returns true on success.
  bool buyTheme(String themeId) {
    final palette = TilePalettes.byId(themeId);
    if (palette.id != themeId ||
        state.owns(themeId) ||
        state.coins < palette.price) {
      return false;
    }
    final unlocked = {...state.unlockedThemes, themeId};
    state = state.copyWith(
      coins: state.coins - palette.price,
      unlockedThemes: unlocked,
    );
    unawaited(_repo.setCoins(state.coins));
    unawaited(_repo.setUnlockedThemes(unlocked));
    selectTheme(themeId);
    return true;
  }

  void selectTheme(String themeId) {
    if (!state.owns(themeId)) return;
    state = state.copyWith(selectedTheme: themeId);
    unawaited(_repo.setSelectedTheme(themeId));
  }
}

class Settings {
  const Settings({
    required this.sound,
    required this.music,
    required this.haptics,
  });

  final bool sound;
  final bool music;
  final bool haptics;
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);

class SettingsController extends Notifier<Settings> {
  late PrefsRepository _repo;

  @override
  Settings build() {
    _repo = ref.watch(prefsRepositoryProvider);
    return Settings(
      sound: _repo.sound,
      music: _repo.music,
      haptics: _repo.haptics,
    );
  }

  void setSound(bool v) {
    ref.read(gameAudioProvider).setSoundEnabled(v);
    state = Settings(sound: v, music: state.music, haptics: state.haptics);
    unawaited(_repo.setSound(v));
  }

  void setMusic(bool v) {
    ref.read(gameAudioProvider).setMusicEnabled(v);
    state = Settings(sound: state.sound, music: v, haptics: state.haptics);
    unawaited(_repo.setMusic(v));
  }

  void setHaptics(bool v) {
    ref.read(gameAudioProvider).setHapticsEnabled(v);
    state = Settings(sound: state.sound, music: state.music, haptics: v);
    unawaited(_repo.setHaptics(v));
  }
}
