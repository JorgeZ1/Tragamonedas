import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/credits_dao.dart';
import '../data/db/stats_dao.dart';
import '../data/light_path.dart';
import '../util/sound_service.dart';
import 'game_state.dart';
import 'spin_engine.dart';

class GameController extends StateNotifier<GameState> {
  GameController({
    required CreditsDao creditsDao,
    required StatsDao statsDao,
    required SpinEngine engine,
    required int initialCredits,
    DateTime? initialRewardClaimed,
    int initialAdsClaimedToday = 0,
  }) : _creditsDao = creditsDao,
       _statsDao = statsDao,
       _engine = engine,
       super(
         GameState.initial(
           credits: initialCredits,
           board: engine.buildBoard(),
         ).copyWith(
           lastRewardClaimed: initialRewardClaimed,
           adsClaimedToday: initialAdsClaimedToday,
         ),
       );

  final CreditsDao _creditsDao;
  final StatsDao _statsDao;
  final SpinEngine _engine;

  Timer? _stepTimer;
  Completer<void>? _doubleUpCompletion;
  var _referenceSpinGeneration = 0;
  var _spinInProgress = false;
  var _doubleUpInProgress = false;
  var _cashoutInProgress = false;
  var _rewardClaimInProgress = false;
  var _adRewardClaimInProgress = false;

  @override
  void dispose() {
    _stepTimer?.cancel();
    final completion = _doubleUpCompletion;
    if (completion != null && !completion.isCompleted) completion.complete();
    _referenceSpinGeneration++;
    super.dispose();
  }

  // ───────────────────────── Reward ───────────────────────────────

  static const int _rewardAmount = 100;
  static const Duration _rewardCooldown = Duration(hours: 4);
  static const List<int> adRewardAmounts = [200, 400, 600, 1000];
  static const int adRewardDailyLimit = 4;

  /// Reward for the next completed rewarded ad. The real ad SDK must call
  /// [claimAdReward] only from its verified reward callback.
  static int adRewardForClaim(int completedToday) {
    final index = completedToday.clamp(0, adRewardAmounts.length - 1) as int;
    return adRewardAmounts[index];
  }

  /// Returns true if the reward button is currently available.
  bool get canClaimReward {
    final last = state.lastRewardClaimed;
    if (last == null) return true;
    return DateTime.now().difference(last) >= _rewardCooldown;
  }

  /// Returns how many seconds remain until the reward is available again.
  int get rewardCooldownSeconds {
    final last = state.lastRewardClaimed;
    if (last == null) return 0;
    final elapsed = DateTime.now().difference(last);
    final remaining = _rewardCooldown - elapsed;
    return remaining.inSeconds.clamp(0, _rewardCooldown.inSeconds);
  }

  Future<void> claimReward() async {
    if (_rewardClaimInProgress || !canClaimReward) return;
    _rewardClaimInProgress = true;
    try {
      final claim = await _creditsDao.claimTimedReward(
        amount: _rewardAmount,
        cooldown: _rewardCooldown,
      );
      if (claim == null || !mounted) return;
      soundService.play(SoundEffect.cashout);
      state = state.copyWith(
        credits: claim.credits,
        lastRewardClaimed: claim.claimedAt,
        flashCredits: true,
      );
      Future.delayed(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        state = state.copyWith(flashCredits: false);
      });
    } finally {
      _rewardClaimInProgress = false;
    }
  }

  bool get canClaimAdReward =>
      !state.isBusy && state.adsClaimedToday < adRewardDailyLimit;

  Future<bool> claimAdReward() async {
    if (_adRewardClaimInProgress || !canClaimAdReward) return false;
    _adRewardClaimInProgress = true;
    try {
      final claim = await _creditsDao.claimDailyAdReward(
        amount: adRewardForClaim(state.adsClaimedToday),
        dailyLimit: adRewardDailyLimit,
      );
      if (claim == null || !mounted) return false;
      soundService.play(SoundEffect.cashout);
      state = state.copyWith(
        credits: claim.credits,
        adsClaimedToday: claim.dailyCount,
        flashCredits: true,
      );
      Future.delayed(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        state = state.copyWith(flashCredits: false);
      });
      return true;
    } finally {
      _adRewardClaimInProgress = false;
    }
  }

  // ───────────────────────────── Bets ─────────────────────────────

  static const int _maxBetPerSymbol = 10;

  bool placeBet(String type) {
    if (state.isBusy || state.winnings > 0) return false;
    final current = state.selectedBets[type] ?? 0;
    // Límite máximo por símbolo
    if (current >= _maxBetPerSymbol) {
      soundService.play(SoundEffect.betLimit);
      return false;
    }
    // Validar crédito disponible antes de aceptar la apuesta
    if (state.credits <= state.totalSelectedBet) {
      soundService.play(SoundEffect.betLimit);
      return false;
    }
    final next = Map<String, int>.from(state.selectedBets);
    next[type] = current + 1;
    state = state.copyWith(selectedBets: next);
    soundService.playFruitSelector(type);
    return true;
  }

  void clearBetsAndHighlights() {
    state = state.copyWith(selectedBets: const {});
  }

  // ─────────────────────────── Messages ───────────────────────────

  void _showMessage(String? sym, String? title, [String? details]) {
    state = state.copyWith(
      messageSymbol: sym,
      messageTitle: title,
      messageDetails: details,
      showLogo: false,
    );
  }

  void _hideMessage() {
    state = state.copyWith(
      messageSymbol: null,
      messageTitle: null,
      messageDetails: null,
      showLogo: !state.doublingActive,
    );
  }

  // ─────────────────────────── Spin ───────────────────────────────

  Future<void> playOrDouble() async {
    if (state.isBusy || _spinInProgress || _cashoutInProgress) return;

    if (state.canDouble) {
      _startDoubleUp();
      return;
    }

    // If no new bets but lastBet exists, repeat it.
    if (state.totalSelectedBet == 0 && state.totalLastBet > 0) {
      if (state.credits >= state.totalLastBet) {
        state = state.copyWith(selectedBets: Map.from(state.lastBet));
      } else {
        return;
      }
    }
    if (state.totalSelectedBet == 0) return;
    if (state.credits < state.totalSelectedBet) return;

    _spinInProgress = true;
    try {
      await _spin(free: false);
    } finally {
      _spinInProgress = false;
    }
  }

  Future<void> _spin({required bool free}) async {
    BalanceSnapshot? balanceSnapshot;
    try {
      balanceSnapshot = await _statsDao.readBalanceSnapshot();
    } catch (_) {
      // A statistics read must never consume a bet or prevent a spin.
    }
    if (!mounted) return;
    final cost = state.totalSelectedBet;
    if (!free) {
      final committedCredits = await _creditsDao.tryDebit(cost);
      if (committedCredits == null || !mounted) {
        final actualCredits = await _creditsDao.read();
        if (mounted) state = state.copyWith(credits: actualCredits);
        return;
      }
      state = state.copyWith(
        lastBet: Map.from(state.selectedBets),
        credits: committedCredits,
        lastWin: 0,
      );
    }

    state = state.copyWith(
      phase: SpinPhase.spinning,
      winnerSlots: const {},
      eventWonSlots: const {},
    );
    _hideMessage();

    final targetLightIndex = _engine.pickMainTarget(
      board: state.symbolsOnBoard,
      selectedBets: state.selectedBets,
      balance: balanceSnapshot == null
          ? null
          : SpinBalanceContext(
              recentBet: balanceSnapshot.recentBet,
              recentPrize: balanceSnapshot.recentPrize,
              lossStreak: balanceSnapshot.lossStreak,
              winStreak: balanceSnapshot.winStreak,
              sampleSize: balanceSnapshot.sampleSize,
              spinsSinceEvent: balanceSnapshot.spinsSinceEvent,
            ),
    );
    final timeline = SpinEngine.referenceSpinTimeline(
      _engine.referenceStepsToTarget(state.currentLightIndex, targetLightIndex),
    );
    await soundService.startReferenceSpin();
    await _runAudioTimeline(
      timeline: timeline,
      durationMs: SpinEngine.referenceSpinDurationMs,
      onStep: (step) {
        final slotId = kLightPath[state.currentLightIndex];
        state = state.copyWith(activeSlotId: slotId);
        state = state.copyWith(
          currentLightIndex: (state.currentLightIndex + 1) % kLightPath.length,
        );
      },
    );
    await soundService.waitForReferenceSpinEnd();

    await _resolveSpin(free: free);
  }

  Future<void> _resolveSpin({required bool free}) async {
    final n = kLightPath.length;
    final finalPathIndex = (state.currentLightIndex - 1 + n) % n;
    final winningSlotId = kLightPath[finalPathIndex];
    final winningSymbol = state.symbolsOnBoard[winningSlotId];
    final betOnSymbol = state.selectedBets[winningSymbol.effectiveType] ?? 0;

    if (winningSymbol.prize > 0 && betOnSymbol > 0) {
      final prize = winningSymbol.prize * betOnSymbol;
      state = state.copyWith(
        winnings: state.winnings + prize,
        lastWin: prize,
        winnerSlots: {winningSlotId},
        phase: SpinPhase.idle,
        activeSlotId: null,
      );
      _showMessage(winningSymbol.display, '¡GANASTE!', '+$prize');
      unawaited(soundService.startPendingWinLoop());

      if (!free) {
        await _recordSpin(
          SpinRecord(
            totalBet: state.totalSelectedBet,
            prize: prize,
            wasEvent: false,
          ),
        );
      }

      if (free) {
        await Future.delayed(const Duration(milliseconds: 1500));
        await _endSpecialEvent(
          'TIRO GRATIS TERMINADO',
          state.lastWin,
          eventType: 'free_spin',
        );
        return;
      }

      Future.delayed(const Duration(milliseconds: 2500), () {
        if (mounted && !state.doublingActive) _hideMessage();
      });
      return;
    }

    if (winningSymbol.isOnceMore && !free) {
      await _triggerSpecialEvent(winningSlotId);
      return;
    }

    if (!free) {
      await _recordSpin(
        SpinRecord(totalBet: state.totalSelectedBet, prize: 0, wasEvent: false),
      );
    }
    if (free) {
      await Future.delayed(const Duration(milliseconds: 1500));
      await _endSpecialEvent(
        'TIRO GRATIS TERMINADO',
        0,
        eventType: 'free_spin',
      );
      return;
    }
    // Una tirada normal sin premio termina en seco, como en la máquina:
    // no hay sonido, mensaje ni pausa antes de permitir la siguiente apuesta.
    _afterSpinFinalize();
  }

  void _afterSpinFinalize() {
    final keepBets = state.winnings > 0;
    state = state.copyWith(
      phase: SpinPhase.idle,
      activeSlotId: null,
      winnerSlots: keepBets ? state.winnerSlots : const {},
      selectedBets: keepBets ? state.selectedBets : const {},
    );
    _hideMessage();
  }

  /// Statistics must not make an already-paid game round fail.
  Future<void> _recordSpin(SpinRecord record) async {
    try {
      await _statsDao.recordSpin(record);
    } catch (_) {
      // The next round can still be played if local history is unavailable.
    }
  }

  // ──────────────────────── Special Events ────────────────────────

  Future<void> _triggerSpecialEvent(int triggerSlotId) async {
    state = state.copyWith(winnerSlots: {triggerSlotId});
    _showMessage('ONCE MORE', '¡EVENTO ESPECIAL!', '¡PREPÁRATE!');
    soundService.play(SoundEffect.onceMore);
    await Future.delayed(const Duration(milliseconds: 2100));

    if (state.totalSelectedBet == 0) {
      _showMessage('🤔', '¡HAZ UNA APUESTA!', 'PARA JUGAR EL EVENTO');
      await Future.delayed(const Duration(seconds: 2));
      state = state.copyWith(phase: SpinPhase.idle, activeSlotId: null);
      _hideMessage();
      return;
    }

    final deactivated = <int>{};
    for (var i = 0; i < state.symbolsOnBoard.length; i++) {
      if (state.symbolsOnBoard[i].isOnceMore) deactivated.add(i);
    }

    state = state.copyWith(
      phase: SpinPhase.event,
      deactivatedSlots: deactivated,
      winnerSlots: const {},
      eventWonSlots: const {},
    );
    final chosen = _engine.pickSpecialEvent();
    switch (chosen) {
      case 'snake':
        await _snakeEvent();
        break;
      case 'three_prizes':
        await _threePrizesEvent();
        break;
      case 'free_spin':
        await _freeSpinEvent();
        break;
    }
  }

  Future<void> _snakeEvent() async {
    _showMessage('🐍', '¡CULEBRITA!', '¡AHÍ VIENE!');
    await Future.delayed(const Duration(seconds: 2));

    final totalSteps = _engine.randomSnakeReferenceSteps(
      currentLightIndex: state.currentLightIndex,
      board: state.symbolsOnBoard,
    );
    final n = kLightPath.length;

    await soundService.startReferenceSpin();
    await _runAudioTimeline(
      timeline: SpinEngine.referenceSpinTimeline(totalSteps),
      durationMs: SpinEngine.referenceSpinDurationMs,
      onStep: (step) {
        final head = state.currentLightIndex;
        final parts = {
          kLightPath[head],
          kLightPath[(head - 1 + n) % n],
          kLightPath[(head - 2 + n) % n],
        };
        state = state.copyWith(
          activeSlotId: kLightPath[head],
          activeSnakeSlots: parts,
        );
        state = state.copyWith(
          currentLightIndex: (state.currentLightIndex + 1) % n,
        );
      },
    );
    await soundService.waitForReferenceSpinEnd();

    final finalHeadIndex = (state.currentLightIndex - 1 + n) % n;
    final partsIndices = _engine.snakePartsFromHead(finalHeadIndex);

    int totalSnakePrize = 0;
    final winners = <int>{};
    for (final partIndex in partsIndices) {
      final slotId = kLightPath[partIndex];
      final symbol = state.symbolsOnBoard[slotId];
      winners.add(slotId);
      final bet = state.selectedBets[symbol.effectiveType] ?? 0;
      if (!symbol.isOnceMore && bet > 0) {
        totalSnakePrize += symbol.prize * bet;
      }
    }

    state = state.copyWith(
      winnerSlots: winners,
      eventWonSlots: winners,
      activeSnakeSlots: const {},
      winnings: state.winnings + totalSnakePrize,
    );
    soundService.playEventLanding();
    await Future.delayed(const Duration(milliseconds: 360));
    if (totalSnakePrize == 0) soundService.play(SoundEffect.lose);

    await _endSpecialEvent(
      'CULEBRITA TERMINADA',
      totalSnakePrize,
      eventType: 'snake',
    );
  }

  Future<void> _threePrizesEvent() async {
    _showMessage('🌟', '¡RULETA LOCA!', '3 PREMIOS AL AZAR');
    await Future.delayed(const Duration(seconds: 2));

    final targets = _engine.pickThreePrizeTargets(board: state.symbolsOnBoard);

    if (targets.isEmpty) {
      soundService.play(SoundEffect.lose);
      await _endSpecialEvent(
        'SIN PREMIOS APOSTADOS',
        0,
        eventType: 'three_prizes',
      );
      return;
    }

    int totalEventWinnings = 0;
    final winners = <int>{};

    for (final targetSlotId in targets) {
      final targetLightIndex = kLightPath.indexOf(targetSlotId);
      final stepsTotal = _engine.referenceStepsToTarget(
        state.currentLightIndex,
        targetLightIndex,
      );

      await soundService.startReferenceSpin();
      await _runAudioTimeline(
        timeline: SpinEngine.referenceSpinTimeline(stepsTotal),
        durationMs: SpinEngine.referenceSpinDurationMs,
        onStep: (step) {
          state = state.copyWith(
            activeSlotId: kLightPath[state.currentLightIndex],
          );
          state = state.copyWith(
            currentLightIndex:
                (state.currentLightIndex + 1) % kLightPath.length,
          );
        },
      );
      await soundService.waitForReferenceSpinEnd();

      final symbol = state.symbolsOnBoard[targetSlotId];
      final bet = state.selectedBets[symbol.effectiveType] ?? 0;
      final prize = symbol.prize * bet;
      totalEventWinnings += prize;
      winners.add(targetSlotId);

      state = state.copyWith(
        winnings: state.winnings + prize,
        winnerSlots: {targetSlotId},
        eventWonSlots: winners,
      );
      soundService.playEventLanding();
      await Future.delayed(const Duration(milliseconds: 360));
      await Future.delayed(const Duration(milliseconds: 1140));
    }

    await _endSpecialEvent(
      'RULETA TERMINADA',
      totalEventWinnings,
      eventType: 'three_prizes',
    );
  }

  Future<void> _freeSpinEvent() async {
    _showMessage('🔄', '¡TIRO GRATIS!', null);
    await Future.delayed(const Duration(seconds: 2));
    await _spin(free: true);
  }

  Future<void> _endSpecialEvent(
    String message,
    int eventWinnings, {
    required String eventType,
  }) async {
    await _recordSpin(
      SpinRecord(
        totalBet: state.totalSelectedBet,
        prize: eventWinnings,
        wasEvent: true,
        eventType: eventType,
        kind: SpinKind.specialEvent,
      ),
    );
    _showMessage('💰', message, '+$eventWinnings');
    final keepPrize = state.winnings > 0;
    state = state.copyWith(
      phase: SpinPhase.idle,
      activeSlotId: null,
      activeSnakeSlots: const {},
      winnerSlots: keepPrize ? state.winnerSlots : const {},
      eventWonSlots: keepPrize ? state.eventWonSlots : const {},
      deactivatedSlots: const {},
      lastWin: eventWinnings,
      selectedBets: state.winnings > 0 ? state.selectedBets : const {},
    );
    if (eventWinnings > 0) {
      unawaited(soundService.startPendingWinLoop());
    }
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted && !state.doublingActive) _hideMessage();
    });
  }

  // ─────────────────────── Light loop helper ──────────────────────

  /// Advances from an absolute audio event list on display frames. Late
  /// frames catch up immediately, so timing never drifts over the 5.72 s spin.
  Future<void> _runAudioTimeline({
    required List<Duration> timeline,
    required int durationMs,
    required void Function(int step) onStep,
  }) {
    final completer = Completer<void>();
    final generation = ++_referenceSpinGeneration;
    final clock = Stopwatch()..start();
    var step = 0;

    void frame(Duration _) {
      if (!mounted || generation != _referenceSpinGeneration) {
        if (!completer.isCompleted) completer.complete();
        return;
      }

      final elapsed = clock.elapsed;
      while (step < timeline.length && timeline[step] <= elapsed) {
        onStep(step);
        step++;
      }

      if (elapsed.inMilliseconds >= durationMs) {
        if (!completer.isCompleted) completer.complete();
        return;
      }
      SchedulerBinding.instance.scheduleFrameCallback(frame);
    }

    SchedulerBinding.instance.scheduleFrameCallback(frame);
    return completer.future;
  }

  // ──────────────────────── Double Up ─────────────────────────────

  void _startDoubleUp() {
    soundService.stopPendingWinLoop();
    state = state.copyWith(
      doublingActive: true,
      phase: SpinPhase.doubling,
      winnerSlots: const {},
      eventWonSlots: const {},
      doubleHighlight: null,
      doubleWinner: null,
      doubleResult: DoubleResult.none,
      showLogo: false,
    );
  }

  Future<void> chooseDouble(String choice) async {
    if (_doubleUpInProgress || !state.doublingActive) return;
    if (state.doubleResult != DoubleResult.none) return;
    if (state.doubleWinner != null) return; // animation in progress

    _doubleUpInProgress = true;
    try {
      // Locks both physical arrows immediately, before the first timer tick.
      state = state.copyWith(doubleHighlight: choice);

      final winner = _engine.pickDoubleWinner();
      var steps = _engine.randomDoubleSteps();
      var current = DateTime.now().microsecondsSinceEpoch.isEven
          ? 'left'
          : 'right';
      final lastWithCurrentSteps = steps.isOdd
          ? current
          : (current == 'left' ? 'right' : 'left');
      if (lastWithCurrentSteps != winner) steps++;
      var currentStep = 0;

      final completer = Completer<void>();
      _doubleUpCompletion = completer;

      void run() {
        final speed = SpinEngine.doubleStepDelayMs(
          currentStep: currentStep,
          totalSteps: steps,
        );
        _stepTimer = Timer(Duration(milliseconds: speed), () {
          if (!mounted) {
            if (!completer.isCompleted) completer.complete();
            return;
          }
          state = state.copyWith(doubleHighlight: current);
          soundService.playDoubleStep(current);
          current = current == 'left' ? 'right' : 'left';
          currentStep++;
          if (currentStep < steps) {
            run();
          } else {
            completer.complete();
          }
        });
      }

      run();
      await completer.future;
      if (!mounted) return;

      state = state.copyWith(
        doubleWinner: winner,
        doubleHighlight: winner,
        doubleResult: choice == winner ? DoubleResult.won : DoubleResult.lost,
      );

      if (choice == winner) {
        state = state.copyWith(winnings: state.winnings * 2);
        unawaited(soundService.startPendingWinLoop());
        await Future.delayed(const Duration(milliseconds: 1400));

        // Una victoria no cierra DOBLAR: vuelve al modo de espera para que el
        // jugador pueda arriesgar otra vez o retirar con COLLECT.
        state = state.copyWith(
          phase: SpinPhase.doubling,
          doubleHighlight: null,
          doubleWinner: null,
          doubleResult: DoubleResult.none,
        );
        return;
      } else {
        soundService.stopPendingWinLoop();
        state = state.copyWith(winnings: 0);
        soundService.play(SoundEffect.doubleLose);
      }

      await Future.delayed(const Duration(seconds: 2));

      state = state.copyWith(
        doublingActive: false,
        phase: SpinPhase.idle,
        doubleHighlight: null,
        doubleWinner: null,
        doubleResult: DoubleResult.none,
        lastWin: 0,
        showLogo: true,
        selectedBets: const {},
      );
    } finally {
      _doubleUpCompletion = null;
      _doubleUpInProgress = false;
    }
  }

  void cancelDoubleAndCashout() {
    if (!state.doublingActive) return;
    state = state.copyWith(
      doublingActive: false,
      phase: SpinPhase.idle,
      doubleHighlight: null,
      doubleWinner: null,
      doubleResult: DoubleResult.none,
      showLogo: true,
    );
    cashout();
  }

  // ───────────────────────── Cashout ──────────────────────────────

  Future<void> cashout() async {
    if (_cashoutInProgress || state.winnings == 0 || state.isBusy) return;
    _cashoutInProgress = true;
    try {
      soundService.stopPendingWinLoop();
      final collected = state.winnings;
      final newCredits = await _creditsDao.addCredits(collected);
      if (!mounted) return;
      state = state.copyWith(
        credits: newCredits,
        winnings: 0,
        lastWin: 0,
        flashCredits: true,
        selectedBets: const {},
        winnerSlots: const {},
        eventWonSlots: const {},
      );
      Future.delayed(const Duration(milliseconds: 350), () {
        if (!mounted) return;
        state = state.copyWith(flashCredits: false);
      });
    } finally {
      _cashoutInProgress = false;
    }
  }

  // ───────────────────────── Persistence ──────────────────────────

  Future<void> resetWallet({int credits = 100}) async {
    await _creditsDao.reset(credits: credits);
    await _statsDao.reset();
    state = GameState.initial(credits: credits, board: _engine.buildBoard());
  }

  void rebuildBoard() {
    state = state.copyWith(symbolsOnBoard: _engine.buildBoard());
  }
}
