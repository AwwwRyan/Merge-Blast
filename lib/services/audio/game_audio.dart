import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Short sound effects (Kenney CC0, see CREDITS.md).
enum Sfx {
  place('sfx/place.ogg', 0.7),
  merge('sfx/merge.ogg', 0.8),
  pop('sfx/pop.ogg', 0.8),
  clear('sfx/clear.ogg', 0.75),
  combo('sfx/combo.ogg', 0.7),
  gameOver('sfx/game_over.ogg', 0.7),
  newBest('sfx/new_best.ogg', 0.8),
  revive('sfx/revive.ogg', 0.8),
  tap('sfx/tap.ogg', 0.5),
  toggle('sfx/toggle.ogg', 0.6);

  const Sfx(this.asset, this.volume);
  final String asset;
  final double volume;
}

enum Haptic { light, medium, heavy, selection }

/// Sound, music and haptics behind one interface so tests can stub it.
abstract class GameAudio {
  Future<void> init();
  void play(Sfx sfx);
  void haptic(Haptic h);
  void setSoundEnabled(bool on);
  void setMusicEnabled(bool on);
  void setHapticsEnabled(bool on);

  /// Music pauses while the app is in the background.
  void onAppPaused();
  void onAppResumed();
}

class SilentGameAudio implements GameAudio {
  @override
  Future<void> init() async {}
  @override
  void play(Sfx sfx) {}
  @override
  void haptic(Haptic h) {}
  @override
  void setSoundEnabled(bool on) {}
  @override
  void setMusicEnabled(bool on) {}
  @override
  void setHapticsEnabled(bool on) {}
  @override
  void onAppPaused() {}
  @override
  void onAppResumed() {}
}

/// audioplayers implementation.
///
/// Effects: a small, fixed ring of low-latency players per sound, created
/// once at start-up and reused forever. (audioplayers' AudioPool never
/// recycles low-latency players, so it would create a new native player for
/// every sound and slow the app down over time.) Effects mix with other
/// audio and never take audio focus.
///
/// Music: one looping player. Its on/off state is tracked here, not read
/// back from the player, so quick toggles never get out of sync.
class AudioplayersGameAudio implements GameAudio {
  AudioplayersGameAudio({
    required this._sound,
    required this._music,
    required this._haptics,
  });

  static const _musicAsset = 'music/dance_field_loop.ogg';
  static const _musicVolume = 0.3;

  static final _sfxContext = AudioContext(
    android: AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  bool _sound;
  bool _music;
  bool _haptics;
  bool _inBackground = false;
  final Map<Sfx, List<AudioPlayer>> _rings = {};
  final Map<Sfx, int> _next = {};
  bool _musicPlaying = false;
  Future<void> _musicOp = Future.value();
  AudioPlayer? _musicPlayer;
  bool _ready = false;

  @override
  Future<void> init() async {
    try {
      for (final s in Sfx.values) {
        final count = s == Sfx.place || s == Sfx.merge || s == Sfx.pop ? 3 : 2;
        _rings[s] = [for (var i = 0; i < count; i++) await _newSfxPlayer(s)];
        _next[s] = 0;
      }
      final m = AudioPlayer(playerId: 'music');
      await m.setReleaseMode(ReleaseMode.loop);
      await m.setVolume(_musicVolume);
      await m.setSource(AssetSource(_musicAsset));
      _musicPlayer = m;
      _ready = true;
      _syncMusic();
    } catch (e) {
      // Audio must never break the game.
      debugPrint('Audio init failed: $e');
    }
  }

  Future<AudioPlayer> _newSfxPlayer(Sfx s) async {
    final p = AudioPlayer();
    await p.setPlayerMode(PlayerMode.lowLatency);
    await p.setAudioContext(_sfxContext);
    await p.setReleaseMode(ReleaseMode.stop);
    await p.setVolume(s.volume);
    await p.setSource(AssetSource(s.asset));
    return p;
  }

  @override
  void play(Sfx sfx) {
    if (!_sound || !_ready || _inBackground) return;
    final ring = _rings[sfx];
    if (ring == null || ring.isEmpty) return;
    final i = _next[sfx]!;
    _next[sfx] = (i + 1) % ring.length;
    final p = ring[i];
    // A low-latency player only restarts after stop().
    unawaited(() async {
      try {
        await p.stop();
        await p.resume();
      } catch (_) {
        // Never let a sound error reach the game.
      }
    }());
  }

  @override
  void haptic(Haptic h) {
    if (!_haptics) return;
    switch (h) {
      case Haptic.light:
        HapticFeedback.lightImpact();
      case Haptic.medium:
        HapticFeedback.mediumImpact();
      case Haptic.heavy:
        HapticFeedback.heavyImpact();
      case Haptic.selection:
        HapticFeedback.selectionClick();
    }
  }

  @override
  void setSoundEnabled(bool on) => _sound = on;

  @override
  void setMusicEnabled(bool on) {
    _music = on;
    _syncMusic();
  }

  @override
  void setHapticsEnabled(bool on) => _haptics = on;

  @override
  void onAppPaused() {
    _inBackground = true;
    _syncMusic();
  }

  @override
  void onAppResumed() {
    _inBackground = false;
    _syncMusic();
  }

  void _syncMusic() {
    final m = _musicPlayer;
    if (m == null) return;
    final want = _music && !_inBackground;
    if (want == _musicPlaying) return;
    _musicPlaying = want;
    // Serialize platform calls so rapid toggles apply in order.
    _musicOp = _musicOp.then((_) async {
      try {
        if (want) {
          await m.resume();
        } else {
          await m.pause();
        }
      } catch (e) {
        debugPrint('Music: $e');
      }
    });
  }
}
