import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/credits_dao.dart';
import '../data/db/stats_dao.dart';
import 'game_controller.dart';
import 'game_state.dart';
import 'spin_engine.dart';

final creditsDaoProvider = Provider<CreditsDao>((_) => CreditsDao());
final statsDaoProvider = Provider<StatsDao>((_) => StatsDao());
final spinEngineProvider = Provider<SpinEngine>((_) => SpinEngine());

/// Increments on each touch made in the game area. Visual-only consumers use
/// it to reset idle animations without coupling them to game rules.
final idleDanceActivityProvider = StateProvider<int>((_) => 0);

/// Loads the persisted credits from SQLite once at app start.
final initialCreditsProvider = FutureProvider<WalletSnapshot>((ref) async {
  return ref.read(creditsDaoProvider).readWallet();
});

/// Main game controller. Depends on initialCredits being resolved.
final gameControllerProvider = StateNotifierProvider<GameController, GameState>(
  (ref) {
    final wallet = ref
        .watch(initialCreditsProvider)
        .maybeWhen(
          data: (v) => v,
          orElse: () => const WalletSnapshot(
            credits: CreditsDao.initialCredits,
          ),
        );
    return GameController(
      creditsDao: ref.read(creditsDaoProvider),
      statsDao: ref.read(statsDaoProvider),
      engine: ref.read(spinEngineProvider),
      initialCredits: wallet.credits,
      initialRewardClaimed: wallet.lastRewardClaimed,
      initialAdsClaimedToday: wallet.adsClaimedToday,
    );
  },
);

final statsProvider = FutureProvider.autoDispose<GameStats>((ref) async {
  return ref.read(statsDaoProvider).read();
});
