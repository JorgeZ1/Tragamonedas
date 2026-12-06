import 'database.dart';

enum SpinKind { normal, specialEvent }

class SpinRecord {
  final int totalBet;
  final int prize;
  final bool wasEvent;
  final String? eventType;
  final SpinKind kind;

  SpinRecord({
    required this.totalBet,
    required this.prize,
    required this.wasEvent,
    this.eventType,
    this.kind = SpinKind.normal,
  });
}

class GameStats {
  final int totalSpins;
  final int totalBet;
  final int totalPrize;
  final int biggestWin;
  final int eventCount;
  final Map<String, int> eventBreakdown;
  final int wins;
  final int losses;
  final int currentStreak;
  final bool streakIsWin;
  final List<SpinHistoryEntry> recentSpins;

  GameStats({
    required this.totalSpins,
    required this.totalBet,
    required this.totalPrize,
    required this.biggestWin,
    required this.eventCount,
    required this.eventBreakdown,
    required this.wins,
    required this.losses,
    required this.currentStreak,
    required this.streakIsWin,
    required this.recentSpins,
  });

  /// RTP = SUM(prize) / SUM(total_bet). Free spins (total_bet == 0) excluded
  /// from the denominator so they don't artificially inflate RTP.
  double get rtp => totalBet == 0 ? 0 : totalPrize / totalBet;
  double get winRate => totalSpins == 0 ? 0 : wins / totalSpins;
}

class SpinHistoryEntry {
  final DateTime timestamp;
  final int bet;
  final int prize;
  final String? eventType;
  final SpinKind kind;

  const SpinHistoryEntry({
    required this.timestamp,
    required this.bet,
    required this.prize,
    this.eventType,
    this.kind = SpinKind.normal,
  });

  bool get won => prize > 0;
}

class BalanceSnapshot {
  final int recentBet;
  final int recentPrize;
  final int lossStreak;
  final int winStreak;
  final int sampleSize;
  final int spinsSinceEvent;

  const BalanceSnapshot({
    required this.recentBet,
    required this.recentPrize,
    required this.lossStreak,
    required this.winStreak,
    required this.sampleSize,
    required this.spinsSinceEvent,
  });

  double get recentRtp => recentBet == 0 ? 0 : recentPrize / recentBet;
}

class StatsDao {
  Future<void> recordSpin(SpinRecord r) async {
    final db = await AppDatabase.instance.db;
    await db.insert('spins', {
      'ts': DateTime.now().millisecondsSinceEpoch,
      'total_bet': r.totalBet,
      'prize': r.prize,
      'was_event': r.wasEvent ? 1 : 0,
      'event_type': r.eventType,
      'spin_kind': r.kind.name,
    });
  }

  Future<GameStats> read() async {
    final db = await AppDatabase.instance.db;
    final agg = await db.rawQuery('''
      SELECT
        COUNT(*) AS total_spins,
        COALESCE(SUM(total_bet), 0) AS total_bet,
        COALESCE(SUM(prize), 0) AS total_prize,
        COALESCE(MAX(prize), 0) AS biggest,
        COALESCE(SUM(was_event), 0) AS events,
        COALESCE(SUM(CASE WHEN prize >= total_bet THEN 1 ELSE 0 END), 0) AS wins,
        COALESCE(SUM(CASE WHEN prize < total_bet THEN 1 ELSE 0 END), 0) AS losses
      FROM spins
      WHERE total_bet > 0
    ''');
    final row = agg.first;

    final byType = await db.rawQuery('''
      SELECT event_type, COUNT(*) AS c FROM spins
      WHERE event_type IS NOT NULL GROUP BY event_type
    ''');
    final breakdown = <String, int>{
      for (final r in byType) (r['event_type'] as String): (r['c'] as int),
    };

    final historyRows = await db.query(
      'spins',
      where: 'total_bet > 0',
      orderBy: 'id DESC',
      limit: 20,
    );
    final recent = [
      for (final r in historyRows)
        SpinHistoryEntry(
          timestamp: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
          bet: r['total_bet'] as int,
          prize: r['prize'] as int,
          eventType: r['event_type'] as String?,
          kind: _spinKindFromDatabase(r['spin_kind'] as String?),
        ),
    ];
    var currentStreak = 0;
    var streakIsWin = false;
    if (recent.isNotEmpty) {
      streakIsWin = recent.first.won;
      for (final spin in recent) {
        if (spin.won != streakIsWin) break;
        currentStreak++;
      }
    }

    return GameStats(
      totalSpins: (row['total_spins'] as int?) ?? 0,
      totalBet: (row['total_bet'] as int?) ?? 0,
      totalPrize: (row['total_prize'] as int?) ?? 0,
      biggestWin: (row['biggest'] as int?) ?? 0,
      eventCount: (row['events'] as int?) ?? 0,
      eventBreakdown: breakdown,
      wins: (row['wins'] as int?) ?? 0,
      losses: (row['losses'] as int?) ?? 0,
      currentStreak: currentStreak,
      streakIsWin: streakIsWin,
      recentSpins: recent,
    );
  }

  /// Economy context used by the spin balancer. Keeping this in the database
  /// makes streak protection survive process death and prevents restart abuse.
  Future<BalanceSnapshot> readBalanceSnapshot() async {
    final db = await AppDatabase.instance.db;
    final rows = await db.query(
      'spins',
      columns: ['total_bet', 'prize', 'was_event'],
      where: 'total_bet > 0',
      orderBy: 'id DESC',
      limit: 50,
    );

    var recentBet = 0;
    var recentPrize = 0;
    var lossStreak = 0;
    var winStreak = 0;
    var spinsSinceEvent = 0;
    for (final row in rows) {
      final bet = row['total_bet'] as int;
      final prize = row['prize'] as int;
      recentBet += bet;
      recentPrize += prize;
    }
    if (rows.isNotEmpty) {
      final newestWon =
          (rows.first['prize'] as int) >= (rows.first['total_bet'] as int);
      for (final row in rows) {
        final won = (row['prize'] as int) >= (row['total_bet'] as int);
        if (won != newestWon) break;
        if (won) {
          winStreak++;
        } else {
          lossStreak++;
        }
      }
      for (final row in rows) {
        if ((row['was_event'] as int) == 1) break;
        spinsSinceEvent++;
      }
    }

    return BalanceSnapshot(
      recentBet: recentBet,
      recentPrize: recentPrize,
      lossStreak: lossStreak,
      winStreak: winStreak,
      sampleSize: rows.length,
      spinsSinceEvent: spinsSinceEvent,
    );
  }

  Future<void> reset() async {
    final db = await AppDatabase.instance.db;
    await db.delete('spins');
  }
}

SpinKind _spinKindFromDatabase(String? value) {
  return value == SpinKind.specialEvent.name
      ? SpinKind.specialEvent
      : SpinKind.normal;
}
