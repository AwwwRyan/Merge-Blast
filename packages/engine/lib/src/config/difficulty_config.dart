import '../piece.dart';

/// Every tunable weight and threshold of the game rules lives here.
///
/// The same config applies to every player. It only describes how the game
/// reacts to in-game state (score, play time, board fill); it never takes
/// device, location or ad history into account.
///
/// [DifficultyConfig.fromJson] merges a partial JSON map (e.g. from Firebase
/// Remote Config) over the defaults, so A/B tests only need to send the keys
/// they change.
class DifficultyConfig {
  const DifficultyConfig({
    // --- Scoring ---------------------------------------------------------
    this.pointsPerLine = 100,

    // --- Early game ------------------------------------------------------
    // Early while play time < earlyGameSeconds OR score < earlyGameScore.
    this.earlyGameSeconds = 120,
    this.earlyGameScore = 2500,

    // --- Ramp ------------------------------------------------------------
    // After the early game, ramp level goes 0 → 1 between these scores.
    this.rampStartScore = 2500,
    this.rampEndScore = 25000,

    // --- Shape family weights (relative) ---------------------------------
    this.earlyFamilyWeights = const {
      ShapeFamily.dot: 14,
      ShapeFamily.domino: 22,
      ShapeFamily.line3: 18,
      ShapeFamily.corner3: 20,
      ShapeFamily.line4: 6,
      ShapeFamily.square: 10,
      ShapeFamily.tee: 4,
      ShapeFamily.ell: 4,
      ShapeFamily.skew: 2,
    },
    this.midFamilyWeights = const {
      ShapeFamily.dot: 8,
      ShapeFamily.domino: 14,
      ShapeFamily.line3: 14,
      ShapeFamily.corner3: 16,
      ShapeFamily.line4: 10,
      ShapeFamily.square: 12,
      ShapeFamily.tee: 10,
      ShapeFamily.ell: 10,
      ShapeFamily.skew: 6,
    },
    this.lateFamilyWeights = const {
      ShapeFamily.dot: 4,
      ShapeFamily.domino: 8,
      ShapeFamily.line3: 10,
      ShapeFamily.corner3: 12,
      ShapeFamily.line4: 14,
      ShapeFamily.square: 12,
      ShapeFamily.tee: 14,
      ShapeFamily.ell: 14,
      ShapeFamily.skew: 12,
    },

    // --- Cell number weights for values [2, 4, 8] ------------------------
    this.startNumberWeights = const [60, 30, 10],
    this.lateNumberWeights = const [45, 35, 20],

    // --- "Fits" bias -----------------------------------------------------
    // Chance that a dealt piece is re-rolled (up to maxRerolls) if it does
    // not fit anywhere. Higher = friendlier.
    this.earlyFitChance = 0.9,
    this.midFitChance = 0.5,
    this.lateFitChance = 0.25,

    // --- Mercy rule ------------------------------------------------------
    this.mercyFillThreshold = 0.65,
    this.mercyFitChance = 0.85,
    // Chance that one slot of the set is re-rolled until it can complete a
    // line (requires it to fit too).
    this.mercyLineChance = 0.6,

    // How many times one piece may be re-rolled. When the budget runs out
    // the last random draw is kept as is.
    this.maxRerolls = 12,

    // --- Revive ----------------------------------------------------------
    this.reviveMinFractionOfBest = 0.3,
    this.reviveWithinReachPoints = 500,
    this.reviveMinScoreFirstRun = 200,
    this.reviveRowsToClear = 3,

    // --- Maths (Target) modes -------------------------------------------
    // Targets are drawn from the early list during the early game and from
    // the full list afterwards. A new target is picked with each new tray.
    this.earlyTargets = const {
      'add': [10],
      'subtract': [2, 3],
      'multiply': [6, 8, 12],
      'divide': [2],
    },
    this.targets = const {
      'add': [11, 12, 13, 14, 15, 16],
      'subtract': [4, 5, 6, 7, 8],
      'multiply': [6, 8, 10, 12, 14, 15, 16, 18, 20, 21, 24, 27, 28, 30, 32, 35, 36, 40, 42, 45, 48, 54, 56, 63, 72],
      'divide': [2, 3, 4],
    },
    // Relative weight of a tile value that can make the target with some
    // other value (other values weigh 1). Higher = more pairs available.
    this.earlyUsefulWeight = 4.0,
    this.lateUsefulWeight = 1.3,
    this.mercyUsefulWeight = 4.0,
    // Points for a pop; the n-th pop of one placement scores n × this.
    this.pointsPerPop = 30,
  });

  static const List<int> numberValues = [2, 4, 8];

  final int pointsPerLine;
  final int earlyGameSeconds;
  final int earlyGameScore;
  final int rampStartScore;
  final int rampEndScore;
  final Map<ShapeFamily, double> earlyFamilyWeights;
  final Map<ShapeFamily, double> midFamilyWeights;
  final Map<ShapeFamily, double> lateFamilyWeights;
  final List<double> startNumberWeights;
  final List<double> lateNumberWeights;
  final double earlyFitChance;
  final double midFitChance;
  final double lateFitChance;
  final double mercyFillThreshold;
  final double mercyFitChance;
  final double mercyLineChance;
  final int maxRerolls;
  final double reviveMinFractionOfBest;
  final int reviveWithinReachPoints;
  final int reviveMinScoreFirstRun;
  final int reviveRowsToClear;
  final Map<String, List<int>> earlyTargets;
  final Map<String, List<int>> targets;
  final double earlyUsefulWeight;
  final double lateUsefulWeight;
  final double mercyUsefulWeight;
  final int pointsPerPop;

  /// Merges [json] over [base] (defaults when omitted). Unknown keys are
  /// ignored; malformed values fall back to the base value.
  factory DifficultyConfig.fromJson(
    Map<String, Object?> json, {
    DifficultyConfig base = const DifficultyConfig(),
  }) {
    int i(String k, int d) => json[k] is num ? (json[k]! as num).toInt() : d;
    double d(String k, double dv) =>
        json[k] is num ? (json[k]! as num).toDouble() : dv;
    Map<ShapeFamily, double> fam(String k, Map<ShapeFamily, double> dv) {
      final raw = json[k];
      if (raw is! Map) return dv;
      final out = Map<ShapeFamily, double>.of(dv);
      for (final f in ShapeFamily.values) {
        final v = raw[f.name];
        if (v is num) out[f] = v.toDouble();
      }
      return out;
    }

    List<double> nums(String k, List<double> dv) {
      final raw = json[k];
      if (raw is! List || raw.length != numberValues.length) return dv;
      if (raw.any((e) => e is! num)) return dv;
      return [for (final e in raw) (e as num).toDouble()];
    }

    Map<String, List<int>> tmap(String k, Map<String, List<int>> dv) {
      final raw = json[k];
      if (raw is! Map) return dv;
      final out = Map<String, List<int>>.of(dv);
      raw.forEach((key, v) {
        if (key is String && v is List && v.isNotEmpty && v.every((e) => e is num && e > 0)) {
          out[key] = [for (final e in v) (e as num).toInt()];
        }
      });
      return out;
    }

    return DifficultyConfig(
      pointsPerLine: i('pointsPerLine', base.pointsPerLine),
      earlyGameSeconds: i('earlyGameSeconds', base.earlyGameSeconds),
      earlyGameScore: i('earlyGameScore', base.earlyGameScore),
      rampStartScore: i('rampStartScore', base.rampStartScore),
      rampEndScore: i('rampEndScore', base.rampEndScore),
      earlyFamilyWeights: fam('earlyFamilyWeights', base.earlyFamilyWeights),
      midFamilyWeights: fam('midFamilyWeights', base.midFamilyWeights),
      lateFamilyWeights: fam('lateFamilyWeights', base.lateFamilyWeights),
      startNumberWeights: nums('startNumberWeights', base.startNumberWeights),
      lateNumberWeights: nums('lateNumberWeights', base.lateNumberWeights),
      earlyFitChance: d('earlyFitChance', base.earlyFitChance),
      midFitChance: d('midFitChance', base.midFitChance),
      lateFitChance: d('lateFitChance', base.lateFitChance),
      mercyFillThreshold: d('mercyFillThreshold', base.mercyFillThreshold),
      mercyFitChance: d('mercyFitChance', base.mercyFitChance),
      mercyLineChance: d('mercyLineChance', base.mercyLineChance),
      maxRerolls: i('maxRerolls', base.maxRerolls),
      reviveMinFractionOfBest:
          d('reviveMinFractionOfBest', base.reviveMinFractionOfBest),
      reviveWithinReachPoints:
          i('reviveWithinReachPoints', base.reviveWithinReachPoints),
      reviveMinScoreFirstRun:
          i('reviveMinScoreFirstRun', base.reviveMinScoreFirstRun),
      reviveRowsToClear: i('reviveRowsToClear', base.reviveRowsToClear),
      earlyTargets: tmap('earlyTargets', base.earlyTargets),
      targets: tmap('targets', base.targets),
      earlyUsefulWeight: d('earlyUsefulWeight', base.earlyUsefulWeight),
      lateUsefulWeight: d('lateUsefulWeight', base.lateUsefulWeight),
      mercyUsefulWeight: d('mercyUsefulWeight', base.mercyUsefulWeight),
      pointsPerPop: i('pointsPerPop', base.pointsPerPop),
    );
  }

  Map<String, Object?> toJson() {
    Map<String, double> fam(Map<ShapeFamily, double> m) =>
        {for (final e in m.entries) e.key.name: e.value};
    return {
      'pointsPerLine': pointsPerLine,
      'earlyGameSeconds': earlyGameSeconds,
      'earlyGameScore': earlyGameScore,
      'rampStartScore': rampStartScore,
      'rampEndScore': rampEndScore,
      'earlyFamilyWeights': fam(earlyFamilyWeights),
      'midFamilyWeights': fam(midFamilyWeights),
      'lateFamilyWeights': fam(lateFamilyWeights),
      'startNumberWeights': startNumberWeights,
      'lateNumberWeights': lateNumberWeights,
      'earlyFitChance': earlyFitChance,
      'midFitChance': midFitChance,
      'lateFitChance': lateFitChance,
      'mercyFillThreshold': mercyFillThreshold,
      'mercyFitChance': mercyFitChance,
      'mercyLineChance': mercyLineChance,
      'maxRerolls': maxRerolls,
      'reviveMinFractionOfBest': reviveMinFractionOfBest,
      'reviveWithinReachPoints': reviveWithinReachPoints,
      'reviveMinScoreFirstRun': reviveMinScoreFirstRun,
      'reviveRowsToClear': reviveRowsToClear,
      'earlyTargets': earlyTargets,
      'targets': targets,
      'earlyUsefulWeight': earlyUsefulWeight,
      'lateUsefulWeight': lateUsefulWeight,
      'mercyUsefulWeight': mercyUsefulWeight,
      'pointsPerPop': pointsPerPop,
    };
  }
}
