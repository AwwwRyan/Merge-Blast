import 'grid.dart';
import 'mode.dart';
import 'piece.dart';

/// Complete, immutable state of one run. Serializable so a run survives the
/// app being closed.
class GameState {
  const GameState({
    required this.grid,
    required this.tray,
    required this.score,
    required this.combo,
    required this.maxCombo,
    required this.topTile,
    required this.placements,
    required this.linesCleared,
    required this.merges,
    required this.playTimeMs,
    required this.rngState,
    required this.nextStamp,
    required this.reviveUsed,
    required this.isGameOver,
    this.mode = GameMode.classic,
    this.target = 0,
    this.rescueUsed = false,
    this.undo,
  });

  /// v2 added [mode] and [target]; v1 saves load as classic.
  static const int schemaVersion = 2;

  final Grid grid;

  /// Always 3 slots; null = already used.
  final List<Piece?> tray;

  final int score;

  /// Consecutive placements that cleared at least one line. The multiplier
  /// for the next clearing placement is combo + 1.
  final int combo;
  final int maxCombo;

  /// Highest tile value reached this run.
  final int topTile;
  final int placements;
  final int linesCleared;
  final int merges;

  /// Active play time (paused time excluded); supplied by the app.
  final int playTimeMs;
  final int rngState;
  final int nextStamp;
  final bool reviveUsed;
  final bool isGameOver;

  final GameMode mode;

  /// Current target number in Target modes (0 in classic).
  final int target;

  /// "New pieces" was used at game over (once per run, like revive).
  final bool rescueUsed;

  /// The combine rule in effect right now.
  MergeRule get rule => mode.rule(target);

  /// State before the last placement (one level). Never nests.
  final GameState? undo;

  bool get trayEmpty => tray.every((p) => p == null);

  GameState copyWith({
    Grid? grid,
    List<Piece?>? tray,
    int? score,
    int? combo,
    int? maxCombo,
    int? topTile,
    int? placements,
    int? linesCleared,
    int? merges,
    int? playTimeMs,
    int? rngState,
    int? nextStamp,
    bool? reviveUsed,
    bool? isGameOver,
    GameMode? mode,
    int? target,
    bool? rescueUsed,
    GameState? undo,
    bool clearUndo = false,
  }) =>
      GameState(
        grid: grid ?? this.grid,
        tray: tray != null ? List<Piece?>.unmodifiable(tray) : this.tray,
        score: score ?? this.score,
        combo: combo ?? this.combo,
        maxCombo: maxCombo ?? this.maxCombo,
        topTile: topTile ?? this.topTile,
        placements: placements ?? this.placements,
        linesCleared: linesCleared ?? this.linesCleared,
        merges: merges ?? this.merges,
        playTimeMs: playTimeMs ?? this.playTimeMs,
        rngState: rngState ?? this.rngState,
        nextStamp: nextStamp ?? this.nextStamp,
        reviveUsed: reviveUsed ?? this.reviveUsed,
        isGameOver: isGameOver ?? this.isGameOver,
        mode: mode ?? this.mode,
        target: target ?? this.target,
    rescueUsed: rescueUsed ?? this.rescueUsed,
        undo: clearUndo ? null : (undo ?? this.undo),
      );

  Map<String, Object?> toJson() => {
        'version': schemaVersion,
        'grid': grid.toJson(),
        'tray': [for (final p in tray) p?.toJson()],
        'score': score,
        'combo': combo,
        'maxCombo': maxCombo,
        'topTile': topTile,
        'placements': placements,
        'linesCleared': linesCleared,
        'merges': merges,
        'playTimeMs': playTimeMs,
        'rngState': rngState,
        'nextStamp': nextStamp,
        'reviveUsed': reviveUsed,
        'isGameOver': isGameOver,
        'mode': mode.name,
        'target': target,
    'rescueUsed': rescueUsed,
        'undo': undo?.toJson(),
      };

  /// Throws [FormatException] on an unknown schema version or malformed data,
  /// so the app can discard a corrupt save instead of crashing.
  factory GameState.fromJson(Map<String, Object?> json) {
    try {
      final version = json['version'];
      if (version != 1 && version != schemaVersion) {
        throw FormatException('Unsupported save version $version');
      }
      final trayJson = json['tray']! as List<Object?>;
      if (trayJson.length != 3) throw const FormatException('Tray must have 3 slots');
      final undoJson = json['undo'];
      return GameState(
        grid: Grid.fromJson(json['grid']! as List<Object?>),
        tray: List<Piece?>.unmodifiable([
          for (final p in trayJson)
            p == null ? null : Piece.fromJson((p as Map).cast<String, Object?>()),
        ]),
        score: json['score']! as int,
        combo: json['combo']! as int,
        maxCombo: json['maxCombo']! as int,
        topTile: json['topTile']! as int,
        placements: json['placements']! as int,
        linesCleared: json['linesCleared']! as int,
        merges: json['merges']! as int,
        playTimeMs: json['playTimeMs']! as int,
        rngState: json['rngState']! as int,
        nextStamp: json['nextStamp']! as int,
        reviveUsed: json['reviveUsed']! as bool,
        isGameOver: json['isGameOver']! as bool,
        mode: GameMode.byName(json['mode'] as String?),
        target: (json['target'] as int?) ?? 0,
        rescueUsed: (json['rescueUsed'] as bool?) ?? false,
        undo: undoJson == null
            ? null
            : GameState.fromJson((undoJson as Map).cast<String, Object?>()),
      );
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('Corrupt save: $e');
    }
  }
}
