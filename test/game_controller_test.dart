import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tragamonedas/data/db/credits_dao.dart';
import 'package:tragamonedas/data/db/stats_dao.dart';
import 'package:tragamonedas/state/game_controller.dart';
import 'package:tragamonedas/state/spin_engine.dart';

class _FakeStatsDao extends StatsDao {
  @override
  Future<BalanceSnapshot> readBalanceSnapshot() async {
    return const BalanceSnapshot(
      recentBet: 0,
      recentPrize: 0,
      lossStreak: 0,
      winStreak: 0,
      sampleSize: 0,
      spinsSinceEvent: 0,
    );
  }
}

class _DelayedCreditsDao extends CreditsDao {
  final cashout = Completer<int>();
  final reward = Completer<RewardClaim?>();
  var addCreditsCalls = 0;
  var timedRewardCalls = 0;

  @override
  Future<int> addCredits(int amount) {
    addCreditsCalls++;
    return cashout.future;
  }

  @override
  Future<RewardClaim?> claimTimedReward({
    required int amount,
    required Duration cooldown,
  }) {
    timedRewardCalls++;
    return reward.future;
  }
}

void main() {
  GameController buildController(_DelayedCreditsDao creditsDao) {
    return GameController(
      creditsDao: creditsDao,
      statsDao: _FakeStatsDao(),
      engine: SpinEngine(Random(1)),
      initialCredits: 2000,
    );
  }

  test(
    'cashout ignores a second tap while the first request is pending',
    () async {
      final creditsDao = _DelayedCreditsDao();
      final controller = buildController(creditsDao);
      addTearDown(controller.dispose);
      controller.state = controller.state.copyWith(winnings: 25);

      final first = controller.cashout();
      final second = controller.cashout();

      expect(creditsDao.addCreditsCalls, 1);
      creditsDao.cashout.complete(125);
      await Future.wait([first, second]);

      expect(controller.state.credits, 125);
      expect(controller.state.winnings, 0);
    },
  );

  test(
    'each of the nine figures can retain ten chips without a global cap',
    () {
      final creditsDao = _DelayedCreditsDao();
      final controller = buildController(creditsDao);
      addTearDown(controller.dispose);
      const types = [
        'apple',
        'watermelon',
        'star',
        'seven',
        'bar',
        'bell',
        'plum',
        'orange',
        'cherry',
      ];

      for (final type in types) {
        for (var chip = 0; chip < 10; chip++) {
          expect(controller.placeBet(type), isTrue);
        }
      }

      expect(controller.state.totalSelectedBet, 90);
      expect(controller.state.selectedBets.values, everyElement(10));
      expect(controller.state.credits, 2000);
    },
  );

  test(
    'timed reward ignores a second tap while the first request is pending',
    () async {
      final creditsDao = _DelayedCreditsDao();
      final controller = buildController(creditsDao);
      addTearDown(controller.dispose);

      final first = controller.claimReward();
      final second = controller.claimReward();

      expect(creditsDao.timedRewardCalls, 1);
      final claimedAt = DateTime(2026, 8, 26, 12);
      creditsDao.reward.complete(
        RewardClaim(credits: 130, claimedAt: claimedAt),
      );
      await Future.wait([first, second]);

      expect(controller.state.credits, 130);
      expect(controller.state.lastRewardClaimed, claimedAt);
    },
  );

  test('rewarded video ladder grants the next of four daily amounts', () {
    expect(GameController.adRewardDailyLimit, 4);
    expect(
      [for (var i = 0; i < 4; i++) GameController.adRewardForClaim(i)],
      [200, 400, 600, 1000],
    );
  });
}
