import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:merge_blast_engine/engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SavedRun {
  const SavedRun(this.state, this.bestAtStart);

  final GameState state;

  /// Best score when this run started (for the "beat your best" bar).
  final int bestAtStart;
}

/// Lifetime stats shown on the Stats screen. Local only.
class LifetimeStats {
  const LifetimeStats({
    this.gamesPlayed = 0,
    this.totalScore = 0,
    this.totalLines = 0,
    this.totalMerges = 0,
    this.bestCombo = 0,
    this.playTimeMs = 0,
  });

  final int gamesPlayed;
  final int totalScore;
  final int totalLines;
  final int totalMerges;
  final int bestCombo;
  final int playTimeMs;

  int get averageScore => gamesPlayed == 0 ? 0 : totalScore ~/ gamesPlayed;
}

/// Everything stored on the device. Nothing here ever leaves the phone.
class PrefsRepository {
  PrefsRepository(this._p);

  final SharedPreferences _p;

  static const _kBest = 'best_score';
  static const _kTopTile = 'best_tile';
  static const _kRun = 'saved_run';
  static const _kRunBest = 'saved_run_best_at_start';
  static const _kMode = 'mode_selected';
  static const _kCoins = 'coins';
  static const _kUnlocked = 'themes_unlocked';
  static const _kTheme = 'theme_selected';
  static const _kSound = 'set_sound';
  static const _kMusic = 'set_music';
  static const _kHaptics = 'set_haptics';
  static const _kGames = 'st_games';
  static const _kTotalScore = 'st_total_score';
  static const _kLines = 'st_lines';
  static const _kMerges = 'st_merges';
  static const _kBestCombo = 'st_best_combo';
  static const _kPlayTime = 'st_play_ms';

  // --- Records (best score per mode; classic keeps the original key).
  static String _bestKey(GameMode m) =>
      m == GameMode.classic ? _kBest : '${_kBest}_${m.name}';

  int bestScoreFor(GameMode m) => _p.getInt(_bestKey(m)) ?? 0;
  Future<void> setBestScoreFor(GameMode m, int v) => _p.setInt(_bestKey(m), v);

  int get bestTile => _p.getInt(_kTopTile) ?? 0;
  Future<void> setBestTile(int v) => _p.setInt(_kTopTile, v);

  // --- Mode.
  GameMode get selectedMode => GameMode.byName(_p.getString(_kMode));
  Future<void> setSelectedMode(GameMode m) => _p.setString(_kMode, m.name);

  bool tipSeen(GameMode m) => _p.getBool('tip_seen_${m.name}') ?? false;
  Future<void> setTipSeen(GameMode m) => _p.setBool('tip_seen_${m.name}', true);

  // --- Economy.
  int get coins => _p.getInt(_kCoins) ?? 0;
  Future<void> setCoins(int v) => _p.setInt(_kCoins, v);

  Set<String> get unlockedThemes => {...?_p.getStringList(_kUnlocked)};
  Future<void> setUnlockedThemes(Set<String> ids) =>
      _p.setStringList(_kUnlocked, ids.toList());

  String? get selectedTheme => _p.getString(_kTheme);
  Future<void> setSelectedTheme(String id) => _p.setString(_kTheme, id);

  // --- Settings.
  bool get sound => _p.getBool(_kSound) ?? true;
  Future<void> setSound(bool v) => _p.setBool(_kSound, v);
  bool get music => _p.getBool(_kMusic) ?? true;
  Future<void> setMusic(bool v) => _p.setBool(_kMusic, v);
  bool get haptics => _p.getBool(_kHaptics) ?? true;
  Future<void> setHaptics(bool v) => _p.setBool(_kHaptics, v);

  // --- Stats.
  LifetimeStats get stats => LifetimeStats(
    gamesPlayed: _p.getInt(_kGames) ?? 0,
    totalScore: _p.getInt(_kTotalScore) ?? 0,
    totalLines: _p.getInt(_kLines) ?? 0,
    totalMerges: _p.getInt(_kMerges) ?? 0,
    bestCombo: _p.getInt(_kBestCombo) ?? 0,
    playTimeMs: _p.getInt(_kPlayTime) ?? 0,
  );

  Future<void> setStats(LifetimeStats s) async {
    await _p.setInt(_kGames, s.gamesPlayed);
    await _p.setInt(_kTotalScore, s.totalScore);
    await _p.setInt(_kLines, s.totalLines);
    await _p.setInt(_kMerges, s.totalMerges);
    await _p.setInt(_kBestCombo, s.bestCombo);
    await _p.setInt(_kPlayTime, s.playTimeMs);
  }

  // --- Saved run (one per mode).
  static String _runKey(GameMode m) =>
      m == GameMode.classic ? _kRun : '${_kRun}_${m.name}';
  static String _runBestKey(GameMode m) =>
      m == GameMode.classic ? _kRunBest : '${_kRunBest}_${m.name}';

  SavedRun? loadRun(GameMode mode) {
    final raw = _p.getString(_runKey(mode));
    if (raw == null) return null;
    try {
      final json = (jsonDecode(raw) as Map).cast<String, Object?>();
      final state = GameState.fromJson(json);
      if (state.mode != mode) {
        throw FormatException('Saved run has mode ${state.mode}');
      }
      return SavedRun(
        state,
        _p.getInt(_runBestKey(mode)) ?? bestScoreFor(mode),
      );
    } catch (e) {
      // A corrupt or outdated save must never block the game.
      debugPrint('Discarding saved run: $e');
      _p.remove(_runKey(mode));
      return null;
    }
  }

  bool hasSavedRun(GameMode mode) => _p.containsKey(_runKey(mode));

  Future<void> saveRun(GameState s, int bestAtStart) async {
    await _p.setString(_runKey(s.mode), jsonEncode(s.toJson()));
    await _p.setInt(_runBestKey(s.mode), bestAtStart);
  }

  Future<void> clearRun(GameMode mode) async {
    await _p.remove(_runKey(mode));
    await _p.remove(_runBestKey(mode));
  }
}
