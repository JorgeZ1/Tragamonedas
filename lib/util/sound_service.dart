import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum SoundEffect {
  bet,
  betLimit,
  win,
  bigWin,
  lose,
  doubleWin,
  doubleLose,
  cashout,
  onceMore,
}

const Map<SoundEffect, String> _kAssets = {
  SoundEffect.bet: 'sounds/bet.wav',
  SoundEffect.betLimit: 'sounds/bet_limit.wav',
  SoundEffect.win: 'sounds/win_machine_final.wav',
  SoundEffect.bigWin: 'sounds/big_win_machine_final.wav',
  SoundEffect.lose: 'sounds/lose_machine_final.wav',
  SoundEffect.doubleWin: 'sounds/big_win_machine_final.wav',
  SoundEffect.doubleLose: 'sounds/double_lose_reference.wav',
  SoundEffect.cashout: 'sounds/collect_machine.wav',
  SoundEffect.onceMore: 'sounds/once_more_reference.wav',
};

class SoundService {
  static const _referenceSpinAsset = 'sounds/spin_machine.wav';

  /// Recorded left-to-right selector order: D6, C6, B5 ... D5, C5.
  static const _fruitNoteAssets = <String>[
    'sounds/fruit_note_1.wav',
    'sounds/fruit_note_2.wav',
    'sounds/fruit_note_3.wav',
    'sounds/fruit_note_4.wav',
    'sounds/fruit_note_5.wav',
    'sounds/fruit_note_6.wav',
    'sounds/fruit_note_7.wav',
    'sounds/fruit_note_8.wav',
    'sounds/fruit_note_9.wav',
  ];
  static const _fruitSelectorIndex = <String, int>{
    'apple': 0,
    'watermelon': 1,
    'star': 2,
    'seven': 3,
    'bar': 4,
    'bell': 5,
    'plum': 6,
    'orange': 7,
    'cherry': 8,
  };

  bool muted = false;
  final Map<SoundEffect, AudioPlayer> _players = {};
  final List<AudioPool> _fruitNotePools = [];
  final List<AudioPool> _doubleTickPools = [];
  AudioPool? _eventLandingPool;
  AudioPlayer? _referenceSpinPlayer;
  AudioPlayer? _pendingWinPlayer;
  bool _pendingWinPlaying = false;
  StreamSubscription<void>? _referenceSpinSubscription;
  Completer<void>? _referenceSpinCompletion;

  Future<void> init() async {
    _referenceSpinPlayer = AudioPlayer();
    await _referenceSpinPlayer!.setReleaseMode(ReleaseMode.stop);
    await _referenceSpinPlayer!.setVolume(0.9);
    await _referenceSpinPlayer!.setSource(AssetSource(_referenceSpinAsset));
    _referenceSpinSubscription = _referenceSpinPlayer!.onPlayerComplete.listen(
      (_) => _complete(_referenceSpinCompletion),
    );

    _pendingWinPlayer = AudioPlayer();
    await _pendingWinPlayer!.setReleaseMode(ReleaseMode.loop);
    await _pendingWinPlayer!.setVolume(0.95);
    await _pendingWinPlayer!.setSource(
      AssetSource('sounds/pending_win_loop_reference.wav'),
    );

    final tickMode = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? PlayerMode.lowLatency
        : PlayerMode.mediaPlayer;

    for (final path in _fruitNoteAssets) {
      _fruitNotePools.add(
        await AudioPool.createFromAsset(
          path: path,
          minPlayers: 1,
          maxPlayers: 3,
          playerMode: tickMode,
        ),
      );
    }

    // Dos tonos cortos derivados del giro de la máquina. Cada ojo conserva
    // su propio tono para que el recorrido izquierda/derecha sea audible.
    for (final path in const [
      'sounds/spin_tick_1.wav',
      'sounds/spin_tick_3.wav',
    ]) {
      _doubleTickPools.add(
        await AudioPool.createFromAsset(
          path: path,
          minPlayers: 1,
          maxPlayers: 3,
          playerMode: tickMode,
        ),
      );
    }

    _eventLandingPool = await AudioPool.createFromAsset(
      path: 'sounds/event_land_reference.wav',
      minPlayers: 1,
      maxPlayers: 3,
      playerMode: tickMode,
    );

    for (final effect in SoundEffect.values) {
      final player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(1.0);
      await player.setSource(AssetSource(_kAssets[effect]!));
      _players[effect] = player;
    }
  }

  /// Starts the preloaded 5.72 s reference recording. Awaiting resume keeps
  /// the animation clock close to the native audio start without decoding the
  /// asset again on every spin.
  Future<void> startReferenceSpin() async {
    if (muted) {
      _referenceSpinCompletion = null;
      return;
    }
    try {
      _complete(_referenceSpinCompletion);
      await _referenceSpinPlayer?.stop();
      _referenceSpinCompletion = Completer<void>();
      await _referenceSpinPlayer?.resume();
    } catch (_) {
      _complete(_referenceSpinCompletion);
    }
  }

  Future<void> waitForReferenceSpinEnd() =>
      _waitForCompletion(_referenceSpinCompletion);

  void _complete(Completer<void>? completer) {
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  Future<void> _waitForCompletion(Completer<void>? completer) async {
    if (completer == null || completer.isCompleted) return;
    try {
      await completer.future.timeout(const Duration(milliseconds: 800));
    } on TimeoutException {
      // The absolute visual clock remains the fallback on platforms that do
      // not report native playback completion reliably.
    }
  }

  /// Plays the note assigned to a selector in the physical left-to-right row.
  void playFruitSelector(String type) {
    if (muted || _fruitNotePools.isEmpty) return;
    final index = _fruitSelectorIndex[type];
    if (index == null) return;
    unawaited(_playNote(_fruitNotePools[index], volume: 0.9, holdMs: 700));
  }

  void playDoubleStep(String side) {
    if (muted || _doubleTickPools.length < 2) return;
    final index = side == 'left' ? 0 : 1;
    unawaited(_playNote(_doubleTickPools[index], volume: 0.82, holdMs: 90));
  }

  /// Barrido corto de la máquina original al fijar una casilla de evento.
  /// Es independiente del premio: también confirma aterrizajes sin ganancia.
  void playEventLanding() {
    final pool = _eventLandingPool;
    if (muted || pool == null) return;
    unawaited(_playNote(pool, volume: 1.0, holdMs: 360));
  }

  Future<void> startPendingWinLoop() async {
    if (muted || _pendingWinPlaying) return;
    _pendingWinPlaying = true;
    try {
      await _pendingWinPlayer?.resume();
    } catch (_) {
      _pendingWinPlaying = false;
    }
  }

  void stopPendingWinLoop() {
    if (!_pendingWinPlaying) return;
    _pendingWinPlaying = false;
    unawaited(_pendingWinPlayer?.stop());
  }

  Future<void> _playNote(
    AudioPool pool, {
    required double volume,
    required int holdMs,
  }) async {
    try {
      final stop = await pool.start(volume: volume);
      await Future.delayed(Duration(milliseconds: holdMs));
      await stop();
    } catch (_) {}
  }

  void play(SoundEffect effect) {
    if (muted) return;
    final player = _players[effect];
    final path = _kAssets[effect];
    if (player == null || path == null) return;
    try {
      unawaited(_restartEffect(player));
    } catch (_) {}
  }

  Future<void> _restartEffect(AudioPlayer player) async {
    await player.stop();
    await player.resume();
  }

  void dispose() {
    unawaited(_referenceSpinSubscription?.cancel());
    if (_referenceSpinPlayer != null) {
      unawaited(_referenceSpinPlayer!.dispose());
      _referenceSpinPlayer = null;
    }
    if (_pendingWinPlayer != null) {
      unawaited(_pendingWinPlayer!.dispose());
      _pendingWinPlayer = null;
    }
    for (final pool in _fruitNotePools) {
      unawaited(pool.dispose());
    }
    _fruitNotePools.clear();
    for (final pool in _doubleTickPools) {
      unawaited(pool.dispose());
    }
    _doubleTickPools.clear();
    if (_eventLandingPool != null) {
      unawaited(_eventLandingPool!.dispose());
      _eventLandingPool = null;
    }
    for (final player in _players.values) {
      unawaited(player.dispose());
    }
    _players.clear();
  }
}

final soundService = SoundService();
