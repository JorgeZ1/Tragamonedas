import 'dart:math';

import '../data/light_path.dart';
import '../data/symbols.dart';

class SpinBalanceContext {
  final int recentBet;
  final int recentPrize;
  final int lossStreak;
  final int winStreak;
  final int sampleSize;
  final int spinsSinceEvent;

  const SpinBalanceContext({
    required this.recentBet,
    required this.recentPrize,
    required this.lossStreak,
    required this.winStreak,
    required this.sampleSize,
    this.spinsSinceEvent = 50,
  });

  double get recentRtp => recentBet == 0 ? 0 : recentPrize / recentBet;
}

class SpinEngine {
  /// Target return for regular board landings. Special-event payouts are
  /// audited independently because each event has its own multi-step rules.
  /// Expected return of a normal, neutral round. Events are measured apart.
  /// A 94% baseline keeps the machine tense without making the player's
  /// balance feel like it can only travel downward.
  static const double normalTargetRtp = 0.94;
  static const double _weightExposureCap = 4.0;

  final Random _rng;
  SpinEngine([Random? rng]) : _rng = rng ?? Random();

  /// Build the 24-slot board with the exact symbol order from the
  /// "máquina mexicana" reference image (clockwise from top-left).
  List<GameSymbol> buildBoard() {
    const order = <String>[
      'orange', //  0  top-left
      'bell', //  1
      'bar', //  2  BAR-500
      'bar1000', //  3  BAR-1000
      'apple', //  4
      'cherry', //  5
      'plum', //  6  top-right
      'watermelon', //  7
      'cherry', //  8
      'once_more', //  9  right centre
      'apple', // 10
      'cherry', // 11
      'orange', // 12  bottom-right
      'bell', // 13
      'cherry', // 14
      'seven', // 15
      'apple', // 16
      'cherry', // 17
      'plum', // 18  bottom-left
      'star', // 19
      'cherry', // 20
      'once_more', // 21  left centre
      'apple', // 22
      'cherry', // 23
    ];
    return [for (final t in order) kSymbols[t]!];
  }

  /// Organic acceleration, cruise and progressive mechanical slowdown.
  static int stepDelayMs({
    required int currentStep,
    required int totalSteps,
    int initialSpeed = 170,
    int topSpeed = 65,
    int slowdownSteps = 18,
  }) {
    if (currentStep < 10) {
      final t = currentStep / 9;
      final eased = 1 - pow(1 - t, 3).toDouble();
      return (initialSpeed + (topSpeed - initialSpeed) * eased).round();
    }
    final slowdownStart = totalSteps - slowdownSteps;
    if (currentStep >= slowdownStart) {
      final t = (currentStep - slowdownStart) / (slowdownSteps - 1);
      return (topSpeed + (420 - topSpeed) * t * t).round();
    }
    return topSpeed;
  }

  static const int referenceSpinDurationMs = 5720;
  static const int referenceSpinLandingMs = 5371;

  static List<int> _referenceBaseTimesMs() {
    final times = <int>[
      // Intro: F5, E5, D5, C5.
      46, 361, 621, 851,
      // Accelerating C6 -> C5 scale.
      1051, 1221, 1361, 1476, 1556, 1606, 1626, 1646,
    ];

    // Eleven complete C6 -> C5 sweeps. Each octave lasts 160 ms.
    const cruiseOffsets = <int>[0, 20, 35, 60, 80, 100, 120, 140];
    for (var cycle = 0; cycle < 11; cycle++) {
      final base = 1666 + cycle * 160;
      times.addAll([for (final offset in cruiseOffsets) base + offset]);
    }

    times.addAll(const [
      // First progressive slowdown, C6 -> C5.
      3431, 3446, 3461, 3491, 3511, 3556, 3636, 3746,
      // Slow final phrase, C6 -> E5.
      3886, 4056, 4251, 4486, 4746, 5036,
      // D6 landing accent.
      referenceSpinLandingMs,
    ]);
    return times;
  }

  static int get referenceBaseStepCount => _referenceBaseTimesMs().length;

  /// Adds 0-23 imperceptible steps inside the dense cruise section, allowing
  /// every board position to be reached without changing the reference audio.
  static List<Duration> referenceSpinTimeline(int totalSteps) {
    final base = _referenceBaseTimesMs();
    final extraSteps = totalSteps - base.length;
    if (extraSteps < 0 || extraSteps >= kLightPath.length) {
      throw ArgumentError.value(totalSteps, 'totalSteps');
    }

    final times = <int>[...base];
    const firstCruiseIndex = 12;
    const cruiseGapCount = 87;
    for (var i = 0; i < extraSteps; i++) {
      final gapOffset = ((i + 1) * cruiseGapCount / (extraSteps + 1)).floor();
      final leftIndex = firstCruiseIndex + gapOffset;
      times.add((base[leftIndex] + base[leftIndex + 1]) ~/ 2);
    }
    times.sort();
    return [for (final ms in times) Duration(milliseconds: ms)];
  }

  int randomReferenceTotalSteps() =>
      referenceBaseStepCount + _rng.nextInt(kLightPath.length);

  /// Chooses a regular landing from its real exposure (`prize * bet`).
  ///
  /// The weight curve is solved per bet pattern so the expected return of a
  /// normal round approaches [normalTargetRtp]. This keeps a broad wager from
  /// degenerating into near-constant low cherry payouts. The capped exposure
  /// preserves the rarity of large prizes without making BAR/7 unreachable.
  int pickMainTarget({
    required List<GameSymbol> board,
    required Map<String, int> selectedBets,
    SpinBalanceContext? balance,
  }) {
    final totalBet = selectedBets.values.fold<int>(0, (a, b) => a + b);
    if (totalBet <= 0) return _rng.nextInt(kLightPath.length);

    final eventIndices = <int>[];
    final normalIndices = <int>[];
    final payouts = <double>[];
    for (var lightIndex = 0; lightIndex < kLightPath.length; lightIndex++) {
      final symbol = board[kLightPath[lightIndex]];
      if (symbol.isOnceMore) {
        eventIndices.add(lightIndex);
        continue;
      }
      normalIndices.add(lightIndex);
      payouts.add(
        symbol.prize * (selectedBets[symbol.effectiveType] ?? 0) / totalBet,
      );
    }

    final specialChance = eventIndices.isEmpty
        ? 0.0
        : balancedEventChance(balance);
    if (specialChance > 0 && _rng.nextDouble() < specialChance) {
      return eventIndices[_rng.nextInt(eventIndices.length)];
    }

    // Solve for a distribution with the intended return. We cap only the
    // *weighting* exposure: actual payouts remain untouched, but a BAR-100
    // does not become exponentially less likely than every other premium
    // symbol simply because a player put several chips on it.
    final weightsExposure = [
      for (final payout in payouts) min(payout, _weightExposureCap),
    ];

    double expectedAt(double lambda) {
      var weightedPayout = 0.0;
      var totalWeight = 0.0;
      for (var i = 0; i < payouts.length; i++) {
        final exponent = (-lambda * weightsExposure[i]).clamp(-700.0, 700.0);
        final weight = exp(exponent);
        weightedPayout += payouts[i] * weight;
        totalWeight += weight;
      }
      return totalWeight == 0 ? 0 : weightedPayout / totalWeight;
    }

    const bound = 512.0;
    var low = -bound;
    var high = bound;
    final minimum = expectedAt(high);
    final maximum = expectedAt(low);
    // A losing streak is measured as a net loss (prize < total wager), not
    // merely as a landing with no prize. This lets a small prize still count
    // as an unrecovered round and gives the next spins a gentle comeback.
    // We never lower the return after a win streak.
    if (balance != null && balance.lossStreak >= 8) {
      final recoveryIndices = <int>[];
      final recoveryWeights = List<double>.filled(kLightPath.length, 0);
      for (var i = 0; i < normalIndices.length; i++) {
        if (payouts[i] >= 1) {
          final index = normalIndices[i];
          recoveryIndices.add(index);
          // Prefer the smallest full recovery; premium prizes remain possible.
          recoveryWeights[index] = 1 / min(payouts[i], _weightExposureCap);
        }
      }
      if (recoveryIndices.isNotEmpty) {
        return _weightedIndex(recoveryIndices, recoveryWeights);
      }
    }

    final target = _targetReturnFor(balance).clamp(minimum, maximum);
    for (var i = 0; i < 56; i++) {
      final middle = (low + high) / 2;
      if (expectedAt(middle) > target) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final lambda = (low + high) / 2;
    final weights = List<double>.filled(kLightPath.length, 0);
    for (var i = 0; i < normalIndices.length; i++) {
      weights[normalIndices[i]] = exp(
        (-lambda * weightsExposure[i]).clamp(-700.0, 700.0),
      );
    }
    return _weightedIndex(normalIndices, weights);
  }

  /// Return target for the next regular landing. The adjustment only helps a
  /// player recover from net losses; wins never trigger a punitive phase.
  static double _targetReturnFor(SpinBalanceContext? balance) {
    if (balance == null) return normalTargetRtp;

    var target = normalTargetRtp;
    if (balance.lossStreak >= 7) {
      target = 1.12;
    } else if (balance.lossStreak >= 4) {
      target = 1.04;
    } else if (balance.lossStreak >= 2) {
      target = 0.98;
    }

    if (balance.sampleSize >= 12) {
      if (balance.recentRtp < 0.70) {
        target = max(target, 1.06);
      } else if (balance.recentRtp < 0.82) {
        target = max(target, 0.99);
      }
    }
    return target;
  }

  static double balancedHitChance(SpinBalanceContext? balance) {
    // Kept for compatibility with older callers. Landing selection now uses
    // a measurable expected-return curve instead of this hidden adjustment.
    var chance = 0.30;
    if (balance == null) return chance;

    if (balance.lossStreak >= 9) {
      chance = 0.38;
    } else if (balance.lossStreak >= 3) {
      chance += 0.03 * (balance.lossStreak - 2);
      chance = min(chance, 0.36);
    } else if (balance.winStreak >= 2) {
      chance = 0.26;
    } else if (balance.winStreak == 1) {
      chance = 0.28;
    }

    if (balance.sampleSize >= 10) {
      final rtp = balance.recentRtp;
      if (rtp < 0.48) {
        chance += min(0.05, (0.48 - rtp) * 0.20);
      } else if (rtp > 0.62) {
        chance -= min(0.08, (rtp - 0.62) * 0.20);
      }
    }
    return chance.clamp(0.22, 0.40);
  }

  static double balancedEventChance(SpinBalanceContext? balance) {
    if (balance == null) return 0.05;
    // Prevent visible clusters: six complete normal rounds with no event,
    // followed by a gentle recovery instead of an immediate full chance.
    if (balance.spinsSinceEvent <= 6) return 0;
    if (balance.spinsSinceEvent <= 11) return 0.025;
    return 0.05;
  }

  int _weightedIndex(List<int> indices, List<double> weights) {
    if (indices.isEmpty) return _rng.nextInt(kLightPath.length);
    final total = indices.fold<double>(0, (sum, i) => sum + weights[i]);
    if (total <= 0 || !total.isFinite) {
      return indices[_rng.nextInt(indices.length)];
    }
    var ticket = _rng.nextDouble() * total;
    for (final i in indices) {
      ticket -= weights[i];
      if (ticket <= 0) return i;
    }
    return indices.last;
  }

  int referenceStepsToTarget(int currentLightIndex, int targetLightIndex) {
    final baseOffset = (referenceBaseStepCount - 1) % kLightPath.length;
    final extra =
        (targetLightIndex - currentLightIndex - baseOffset) % kLightPath.length;
    return referenceBaseStepCount + extra;
  }

  static const int eventSpinDurationMs = 2059;
  static const int eventSpinLandingMs = 1710;
  static const int eventBaseStepCount = 25;

  static List<int> _eventAudioTimesMs() {
    final times = <int>[0, 170, 310, 425, 505, 555, 575, 595];
    const cruiseOffsets = <int>[0, 20, 35, 60, 80, 100, 120, 140];
    for (var cycle = 0; cycle < 4; cycle++) {
      final base = 615 + cycle * 160;
      times.addAll([for (final offset in cruiseOffsets) base + offset]);
    }
    times.addAll(const [
      1255,
      1270,
      1285,
      1315,
      1335,
      1380,
      1460,
      1570,
      eventSpinLandingMs,
    ]);
    return times;
  }

  static List<Duration> eventSpinTimeline(int totalSteps) {
    final extraSteps = totalSteps - eventBaseStepCount;
    if (extraSteps < 0 || extraSteps >= kLightPath.length) {
      throw ArgumentError.value(totalSteps, 'totalSteps');
    }

    final audio = _eventAudioTimesMs();
    // These six audible notes form the visible braking phrase. Very dense
    // 15-20 ms notes are intentionally left audible but not rendered as cells.
    const braking = [1285, 1335, 1380, 1460, 1570, eventSpinLandingMs];
    final early = audio.where((time) => time < braking.first).toList();
    final earlyNeeded = totalSteps - braking.length;
    final selected = <int>[];
    for (var i = 0; i < earlyNeeded; i++) {
      final index = earlyNeeded == 1
          ? 0
          : (i * (early.length - 1) / (earlyNeeded - 1)).round();
      selected.add(early[index]);
    }
    selected.addAll(braking);
    return [for (final ms in selected) Duration(milliseconds: ms)];
  }

  int randomSnakeSteps() =>
      eventBaseStepCount + _rng.nextInt(kLightPath.length);

  int randomSnakeReferenceSteps({
    required int currentLightIndex,
    required List<GameSymbol> board,
  }) {
    final validHeads = <int>[];
    for (var head = 0; head < kLightPath.length; head++) {
      final parts = snakePartsFromHead(head);
      if (parts.every((i) => !board[kLightPath[i]].isOnceMore)) {
        validHeads.add(head);
      }
    }
    final target = validHeads[_rng.nextInt(validHeads.length)];
    return referenceStepsToTarget(currentLightIndex, target);
  }

  int randomDoubleSteps() => 21 + _rng.nextInt(7);

  static int doubleStepDelayMs({
    required int currentStep,
    required int totalSteps,
  }) {
    final p = totalSteps <= 1 ? 1.0 : currentStep / (totalSteps - 1);
    if (p < 0.18) {
      final t = p / 0.18;
      return (125 - 65 * (1 - pow(1 - t, 3).toDouble())).round();
    }
    if (p < 0.52) return 60;
    final t = (p - 0.52) / 0.48;
    return (60 + 300 * t * t).round();
  }

  String pickSpecialEvent() {
    const events = ['snake', 'three_prizes', 'free_spin'];
    return events[_rng.nextInt(events.length)];
  }

  String pickDoubleWinner() => _rng.nextBool() ? 'left' : 'right';

  /// Returns three genuinely random board positions. The event must not inspect
  /// the player's bets first or it becomes a guaranteed payout.
  List<int> pickThreePrizeTargets({required List<GameSymbol> board}) {
    final candidates = <int>[];
    for (final slotId in kLightPath) {
      final s = board[slotId];
      if (s.isOnceMore) continue;
      if (s.prize == 0) continue;
      candidates.add(slotId);
    }
    candidates.shuffle(_rng);
    return candidates.take(3).toList();
  }

  /// Resolve the snake's 3 cells (head + 2 trailing) given the final
  /// head position in the light path.
  List<int> snakePartsFromHead(int headLightIndex) {
    final n = kLightPath.length;
    return [
      headLightIndex,
      (headLightIndex - 1 + n) % n,
      (headLightIndex - 2 + n) % n,
    ];
  }

  /// Number of steps to reach a specific light index (always at least one
  /// full lap so the animation has visual weight).
  int stepsToTarget(int currentLightIndex, int targetLightIndex) {
    final n = kLightPath.length;
    var stepsToTarget = (targetLightIndex - currentLightIndex + n) % n;
    if (stepsToTarget == 0) stepsToTarget = n;
    return stepsToTarget + n;
  }
}
