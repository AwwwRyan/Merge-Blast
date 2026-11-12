/// Small, fast, serializable PRNG (xorshift32).
///
/// The whole state is one 32-bit int, so a saved run can store it and resume
/// with exactly the same future deals.
class Rng {
  /// Seeds the generator. The seed is scrambled so nearby seeds (e.g. two
  /// timestamps a millisecond apart) produce unrelated sequences.
  Rng(int seed) : _state = _nonZero(_mix32(seed));

  /// Restores a generator from [state] previously read via [state].
  Rng.fromState(int state) : _state = _nonZero(state & _mask);

  static const int _mask = 0xFFFFFFFF;
  int _state;

  /// Current internal state; pass to [Rng.fromState] to resume.
  int get state => _state;

  static int _nonZero(int s) => s == 0 ? 0x6D2B79F5 : s;

  static int _mix32(int h) {
    h &= _mask;
    h ^= h >> 16;
    h = (h * 0x85EBCA6B) & _mask;
    h ^= h >> 13;
    h = (h * 0xC2B2AE35) & _mask;
    h ^= h >> 16;
    return h;
  }

  int nextUint32() {
    var x = _state;
    x ^= (x << 13) & _mask;
    x ^= x >> 17;
    x ^= (x << 5) & _mask;
    _state = x & _mask;
    return _state;
  }

  /// Uniform double in [0, 1).
  double nextDouble() => nextUint32() / 4294967296.0;

  /// Uniform int in [0, max).
  int nextInt(int max) {
    if (max <= 0) throw ArgumentError.value(max, 'max', 'must be > 0');
    return (nextDouble() * max).floor();
  }

  /// True with probability [p] (clamped to [0, 1]).
  bool chance(double p) {
    if (p <= 0) return false;
    if (p >= 1) return true;
    return nextDouble() < p;
  }

  /// Picks an index with probability proportional to [weights].
  /// Non-positive weights are never picked. Throws if all are non-positive.
  int weightedIndex(List<double> weights) {
    var total = 0.0;
    for (final w in weights) {
      if (w > 0) total += w;
    }
    if (total <= 0) throw ArgumentError('All weights are zero');
    var roll = nextDouble() * total;
    for (var i = 0; i < weights.length; i++) {
      final w = weights[i];
      if (w <= 0) continue;
      if (roll < w) return i;
      roll -= w;
    }
    // Floating point edge: return the last positive weight.
    for (var i = weights.length - 1; i >= 0; i--) {
      if (weights[i] > 0) return i;
    }
    throw StateError('unreachable');
  }
}
