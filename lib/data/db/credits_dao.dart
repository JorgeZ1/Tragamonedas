import 'database.dart';

class WalletSnapshot {
  final int credits;
  final DateTime? lastRewardClaimed;
  final int adsClaimedToday;

  const WalletSnapshot({
    required this.credits,
    this.lastRewardClaimed,
    this.adsClaimedToday = 0,
  });
}

class RewardClaim {
  final int credits;
  final DateTime claimedAt;
  final int dailyCount;

  const RewardClaim({
    required this.credits,
    required this.claimedAt,
    this.dailyCount = 0,
  });
}

class CreditsDao {
  static const int initialCredits = 2000;

  Future<int> read() async {
    return (await readWallet()).credits;
  }

  Future<WalletSnapshot> readWallet() async {
    final db = await AppDatabase.instance.db;
    final rows = await db.query('wallet', where: 'id = 1', limit: 1);
    if (rows.isEmpty) return const WalletSnapshot(credits: initialCredits);
    final row = rows.first;
    final rewardMs = row['last_reward_claimed'] as int?;
    return WalletSnapshot(
      credits: row['credits'] as int,
      lastRewardClaimed: rewardMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(rewardMs),
      adsClaimedToday: row['ad_reward_day'] == _dayKey(DateTime.now())
          ? (row['ad_rewards_claimed'] as int? ?? 0)
          : 0,
    );
  }

  /// Debit committed before any spin animation. A process kill can no longer
  /// show the spin while leaving the old balance on disk.
  Future<int?> tryDebit(int amount) async {
    final db = await AppDatabase.instance.db;
    return db.transaction((txn) async {
      final rows = await txn.query('wallet', where: 'id = 1', limit: 1);
      if (rows.isEmpty) return null;
      final current = rows.first['credits'] as int;
      if (amount <= 0 || current < amount) return null;
      final next = current - amount;
      await txn.update('wallet', {'credits': next}, where: 'id = 1');
      return next;
    });
  }

  Future<int> addCredits(int amount) async {
    final db = await AppDatabase.instance.db;
    return db.transaction((txn) async {
      final rows = await txn.query('wallet', where: 'id = 1', limit: 1);
      if (amount <= 0) {
        return rows.isEmpty ? initialCredits : rows.first['credits'] as int;
      }
      final current = rows.isEmpty
          ? initialCredits
          : rows.first['credits'] as int;
      final next = current + amount;
      if (rows.isEmpty) {
        await txn.insert('wallet', {'id': 1, 'credits': next});
      } else {
        await txn.update('wallet', {'credits': next}, where: 'id = 1');
      }
      return next;
    });
  }

  /// Offline clock protection: rolling the clock backwards rejects the claim.
  /// A server timestamp will still be required for ad-backed real rewards.
  Future<RewardClaim?> claimTimedReward({
    required int amount,
    required Duration cooldown,
  }) async {
    final db = await AppDatabase.instance.db;
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    return db.transaction((txn) async {
      final rows = await txn.query('wallet', where: 'id = 1', limit: 1);
      if (rows.isEmpty) return null;
      final row = rows.first;
      final lastSeen = row['last_seen_wall'] as int?;
      final lastClaim = row['last_reward_claimed'] as int?;
      if (lastSeen != null && nowMs < lastSeen) return null;
      if (lastClaim != null && nowMs - lastClaim < cooldown.inMilliseconds) {
        return null;
      }
      final credits = (row['credits'] as int) + amount;
      await txn.update('wallet', {
        'credits': credits,
        'last_reward_claimed': nowMs,
        'last_seen_wall': nowMs,
      }, where: 'id = 1');
      return RewardClaim(credits: credits, claimedAt: now);
    });
  }

  Future<RewardClaim?> claimDailyAdReward({
    required int amount,
    required int dailyLimit,
  }) async {
    final db = await AppDatabase.instance.db;
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final today = _dayKey(now);
    return db.transaction((txn) async {
      final rows = await txn.query('wallet', where: 'id = 1', limit: 1);
      if (rows.isEmpty) return null;
      final row = rows.first;
      final lastSeen = row['last_seen_wall'] as int?;
      if (lastSeen != null && nowMs < lastSeen) return null;
      final storedDay = row['ad_reward_day'] as String?;
      final currentCount = storedDay == today
          ? (row['ad_rewards_claimed'] as int? ?? 0)
          : 0;
      if (currentCount >= dailyLimit) return null;
      final nextCount = currentCount + 1;
      final credits = (row['credits'] as int) + amount;
      await txn.update('wallet', {
        'credits': credits,
        'ad_reward_day': today,
        'ad_rewards_claimed': nextCount,
        'last_seen_wall': nowMs,
      }, where: 'id = 1');
      return RewardClaim(
        credits: credits,
        claimedAt: now,
        dailyCount: nextCount,
      );
    });
  }

  static String _dayKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  Future<void> write(int credits) async {
    final db = await AppDatabase.instance.db;
    await db.transaction((txn) async {
      final updated = await txn.update('wallet', {
        'credits': credits,
      }, where: 'id = 1');
      if (updated == 0) {
        await txn.insert('wallet', {'id': 1, 'credits': credits});
      }
    });
  }

  Future<void> reset({int credits = initialCredits}) async {
    final db = await AppDatabase.instance.db;
    final values = {
      'credits': credits,
      'last_reward_claimed': null,
      'last_seen_wall': null,
      'ad_reward_day': null,
      'ad_rewards_claimed': 0,
    };
    await db.transaction((txn) async {
      final updated = await txn.update('wallet', values, where: 'id = 1');
      if (updated == 0) await txn.insert('wallet', {'id': 1, ...values});
    });
  }
}
