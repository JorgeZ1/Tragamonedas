// Smoke tests intentionally minimal — UI is heavily animation-driven and
// requires SQLite + animation timers, which are out of scope for this MVP.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:tragamonedas/state/spin_engine.dart';

void main() {
  test('SpinEngine builds a 24-slot board with fixed BAR and ONCE MORE', () {
    final board = SpinEngine().buildBoard();
    expect(board.length, 24);
    expect(board[2].type, 'bar');
    expect(board[9].isOnceMore, true);
    expect(board[21].isOnceMore, true);
    expect(board[2].prize, 50);
    expect(board[3].prize, 100);
    expect(board[4].prize, 5);
  });

  test('landing selection favors lower total exposure, not lower unit bet', () {
    final engine = SpinEngine(Random(42));
    final board = engine.buildBoard();
    final bets = {
      'apple': 10,
      'watermelon': 10,
      'star': 10,
      'seven': 10,
      'bar': 10,
      'bell': 1,
      'plum': 10,
      'orange': 10,
      'cherry': 10,
    };
    var apples = 0;
    var bells = 0;
    for (var i = 0; i < 5000; i++) {
      final target = engine.pickMainTarget(board: board, selectedBets: bets);
      final type = board[target].effectiveType;
      if (type == 'apple') apples++;
      if (type == 'bell') bells++;
    }
    // There are four apple cells but only two bell cells; compare probability
    // per physical cell rather than raw totals.
    expect(bells / 2, greaterThan(apples / 4));
  });

  double simulatedNormalRtp(
    Map<String, int> bets, {
    int seed = 41,
    int rounds = 12000,
  }) {
    final engine = SpinEngine(Random(seed));
    final board = engine.buildBoard();
    final totalBet = bets.values.fold<int>(0, (sum, bet) => sum + bet);
    var totalPrize = 0;
    const noEvents = SpinBalanceContext(
      recentBet: 0,
      recentPrize: 0,
      lossStreak: 0,
      winStreak: 0,
      sampleSize: 0,
      spinsSinceEvent: 0,
    );

    for (var i = 0; i < rounds; i++) {
      final target = engine.pickMainTarget(
        board: board,
        selectedBets: bets,
        balance: noEvents,
      );
      final symbol = board[target];
      totalPrize += symbol.prize * (bets[symbol.effectiveType] ?? 0);
    }
    return totalPrize / (rounds * totalBet);
  }

  test(
    'normal economy approaches the configured return across bet patterns',
    () {
      const patterns = <Map<String, int>>[
        {'cherry': 10},
        {'bar': 10},
        {
          'apple': 1,
          'watermelon': 1,
          'star': 1,
          'seven': 1,
          'bar': 1,
          'bell': 1,
          'plum': 1,
          'orange': 1,
          'cherry': 1,
        },
        {
          'apple': 10,
          'watermelon': 10,
          'star': 10,
          'seven': 10,
          'bar': 10,
          'bell': 10,
          'plum': 10,
          'orange': 10,
          'cherry': 10,
        },
      ];

      for (final bets in patterns) {
        final highVariance = bets.length == 1 && bets.containsKey('bar');
        expect(
          simulatedNormalRtp(bets, rounds: highVariance ? 60000 : 12000),
          closeTo(SpinEngine.normalTargetRtp, highVariance ? 0.06 : 0.045),
          reason: 'Unexpected return for $bets',
        );
      }
    },
  );

  test('premium board prizes remain reachable under a broad max wager', () {
    final engine = SpinEngine(Random(77));
    final board = engine.buildBoard();
    const bets = {
      'apple': 10,
      'watermelon': 10,
      'star': 10,
      'seven': 10,
      'bar': 10,
      'bell': 10,
      'plum': 10,
      'orange': 10,
      'cherry': 10,
    };
    const noEvents = SpinBalanceContext(
      recentBet: 0,
      recentPrize: 0,
      lossStreak: 0,
      winStreak: 0,
      sampleSize: 0,
      spinsSinceEvent: 0,
    );
    var premiumLandings = 0;
    for (var i = 0; i < 5000; i++) {
      final target = engine.pickMainTarget(
        board: board,
        selectedBets: bets,
        balance: noEvents,
      );
      if (board[target].prize >= 40) premiumLandings++;
    }
    expect(premiumLandings, greaterThan(20));
  });

  test('rolling RTP softly adjusts the next hit chance', () {
    const lowReturn = SpinBalanceContext(
      recentBet: 100,
      recentPrize: 20,
      lossStreak: 0,
      winStreak: 0,
      sampleSize: 20,
      spinsSinceEvent: 50,
    );
    const highReturn = SpinBalanceContext(
      recentBet: 100,
      recentPrize: 100,
      lossStreak: 0,
      winStreak: 0,
      sampleSize: 20,
      spinsSinceEvent: 50,
    );
    expect(
      SpinEngine.balancedHitChance(lowReturn),
      greaterThan(SpinEngine.balancedHitChance(null)),
    );
    expect(
      SpinEngine.balancedHitChance(highReturn),
      lessThan(SpinEngine.balancedHitChance(null)),
    );
  });

  test('eight net losses force a landing that recovers the wager', () {
    final engine = SpinEngine(Random(29));
    final board = engine.buildBoard();
    const bets = {'apple': 2, 'cherry': 3};
    const recovery = SpinBalanceContext(
      recentBet: 50,
      recentPrize: 20,
      lossStreak: 8,
      winStreak: 0,
      sampleSize: 10,
      spinsSinceEvent: 0,
    );
    final totalBet = bets.values.fold<int>(0, (sum, bet) => sum + bet);

    for (var i = 0; i < 100; i++) {
      final symbol =
          board[engine.pickMainTarget(
            board: board,
            selectedBets: bets,
            balance: recovery,
          )];
      expect(
        symbol.prize * (bets[symbol.effectiveType] ?? 0),
        greaterThanOrEqualTo(totalBet),
      );
    }
  });

  test('ONCE MORE uses a cooldown instead of clustering', () {
    SpinBalanceContext context(int rounds) => SpinBalanceContext(
      recentBet: 100,
      recentPrize: 55,
      lossStreak: 0,
      winStreak: 0,
      sampleSize: 20,
      spinsSinceEvent: rounds,
    );

    expect(SpinEngine.balancedEventChance(context(0)), 0);
    expect(SpinEngine.balancedEventChance(context(6)), 0);
    expect(SpinEngine.balancedEventChance(context(7)), 0.025);
    expect(SpinEngine.balancedEventChance(context(12)), 0.05);
  });

  test('targeted reference spin lands on every requested position', () {
    final engine = SpinEngine(Random(7));
    for (var start = 0; start < 24; start++) {
      for (var target = 0; target < 24; target++) {
        final steps = engine.referenceStepsToTarget(start, target);
        expect((start + steps - 1) % 24, target);
      }
    }
  });

  test('spin slowdown is progressive through every final step', () {
    const totalSteps = 100;
    final delays = [
      for (var step = 82; step < totalSteps; step++)
        SpinEngine.stepDelayMs(currentStep: step, totalSteps: totalSteps),
    ];
    for (var i = 1; i < delays.length; i++) {
      expect(delays[i], greaterThanOrEqualTo(delays[i - 1]));
    }
    expect(delays.last, 420);
  });

  test('reference spin supports all 24 landing offsets', () {
    expect(SpinEngine.referenceBaseStepCount, 115);
    for (var offset = 0; offset < 24; offset++) {
      final total = SpinEngine.referenceBaseStepCount + offset;
      final timeline = SpinEngine.referenceSpinTimeline(total);
      expect(timeline.length, total);
      expect(
        timeline.last,
        const Duration(milliseconds: SpinEngine.referenceSpinLandingMs),
      );
      for (var i = 1; i < timeline.length; i++) {
        expect(timeline[i], greaterThan(timeline[i - 1]));
      }
    }
  });

  test('event spin supports every targeted landing distance', () {
    expect(SpinEngine.eventBaseStepCount, 25);
    for (var offset = 0; offset < 24; offset++) {
      final total = SpinEngine.eventBaseStepCount + offset;
      final timeline = SpinEngine.eventSpinTimeline(total);
      expect(timeline.length, total);
      expect(
        timeline.last,
        const Duration(milliseconds: SpinEngine.eventSpinLandingMs),
      );
      for (var i = 1; i < timeline.length; i++) {
        expect(timeline[i], greaterThan(timeline[i - 1]));
      }
    }
  });

  test('snake event never finishes on an ONCE MORE cell', () {
    final engine = SpinEngine(Random(91));
    final board = engine.buildBoard();
    for (var start = 0; start < 24; start++) {
      for (var attempt = 0; attempt < 20; attempt++) {
        final steps = engine.randomSnakeReferenceSteps(
          currentLightIndex: start,
          board: board,
        );
        final head = (start + steps - 1) % 24;
        for (final part in engine.snakePartsFromHead(head)) {
          expect(board[part].isOnceMore, false);
        }
      }
    }
  });

  test('event spin ends on the audible progressive braking phrase', () {
    final timeline = SpinEngine.eventSpinTimeline(48);
    final finalGaps = <int>[];
    for (var i = timeline.length - 5; i < timeline.length; i++) {
      finalGaps.add((timeline[i] - timeline[i - 1]).inMilliseconds);
    }
    expect(finalGaps, [50, 45, 80, 110, 140]);
  });

  test('stepDelayMs accelerates then decelerates', () {
    final start = SpinEngine.stepDelayMs(currentStep: 0, totalSteps: 50);
    final cruise = SpinEngine.stepDelayMs(currentStep: 20, totalSteps: 50);
    final end = SpinEngine.stepDelayMs(currentStep: 49, totalSteps: 50);
    expect(start, greaterThan(cruise));
    expect(end, greaterThan(cruise));
  });

  test('double-up slowdown is progressive through the final half', () {
    const total = 25;
    final delays = [
      for (var step = 13; step < total; step++)
        SpinEngine.doubleStepDelayMs(currentStep: step, totalSteps: total),
    ];
    for (var i = 1; i < delays.length; i++) {
      expect(delays[i], greaterThanOrEqualTo(delays[i - 1]));
    }
    expect(delays.last, 360);
  });
}
