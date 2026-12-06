import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/light_path.dart';
import '../../state/providers.dart';
import '../../theme/slot_machine_theme.dart';
import '../animations/idle_dance_pattern.dart';
import 'center_display.dart';
import 'slot_cell.dart';

/// 7×7 slot board with an orange frame. Cells are flush (gap=0) and
/// have slightly rounded corners — matches the Mexican-arcade reference.
class SlotBoard extends ConsumerStatefulWidget {
  final SlotMachineTheme theme;
  final int activityRevision;

  const SlotBoard({
    super.key,
    this.theme = kActiveSlotMachineTheme,
    this.activityRevision = 0,
  });

  static const int _cols = 7;
  static const int _rows = 7;

  @override
  ConsumerState<SlotBoard> createState() => _SlotBoardState();
}

class _SlotBoardState extends ConsumerState<SlotBoard>
    with SingleTickerProviderStateMixin {
  static const _idleDelay = Duration(seconds: 18);

  late final AnimationController _idleDance;
  Timer? _idleTimer;
  bool _isIdle = false;

  @override
  void initState() {
    super.initState();
    _idleDance = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    _restartIdleTimer();
  }

  @override
  void didUpdateWidget(covariant SlotBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activityRevision != widget.activityRevision) {
      _restartIdleTimer();
    }
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    if (_isIdle) {
      setState(() => _isIdle = false);
    }
    _idleTimer = Timer(_idleDelay, () {
      if (mounted) setState(() => _isIdle = true);
    });
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _idleDance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gameControllerProvider);
    // The attract animation plays once the machine has no credits, or after
    // 18 seconds without a touch. It never competes with a spin, prize, or
    // a selected bet.
    final danceAllowed =
        !s.isBusy &&
        s.winnings == 0 &&
        s.totalSelectedBet == 0 &&
        (s.credits <= 0 || _isIdle);

    return Container(
      decoration: BoxDecoration(
        color: widget.theme.board.frameFill,
        borderRadius: BorderRadius.circular(widget.theme.board.frameRadius),
        border: Border.all(
          color: widget.theme.board.frameBorder,
          width: widget.theme.board.frameBorderWidth,
        ),
        boxShadow: widget.theme.board.frameShadow,
      ),
      padding: EdgeInsets.all(widget.theme.board.framePadding),
      child: AspectRatio(
        aspectRatio: SlotBoard._cols / SlotBoard._rows,
        child: AnimatedBuilder(
          animation: _idleDance,
          builder: (context, _) => LayoutBuilder(
            builder: (context, c) {
              final cellW = c.maxWidth / SlotBoard._cols;
              final cellH = c.maxHeight / SlotBoard._rows;
              final danceSlots = danceAllowed
                  ? IdleDancePattern.slotsAt(_idleDance.value)
                  : const <int>{};

              double xOf(int col) => col * cellW;
              double yOf(int row) => row * cellH;

              final children = <Widget>[];

              // ── Centre panel (5 cols × 5 rows) ──────────────────────
              children.add(
                Positioned(
                  left: xOf(1),
                  top: yOf(1),
                  width: cellW * 5,
                  height: cellH * 5,
                  child: CenterDisplay(theme: widget.theme),
                ),
              );

              // ── 24 perimeter slot cells ──────────────────────────────
              for (final entry in kSlotGridPos.entries) {
                final slotId = entry.key;
                final pos = entry.value;
                final symbol = s.symbolsOnBoard[slotId];

                SlotVisualState visual;
                if (s.winnerSlots.contains(slotId)) {
                  visual = symbol.isOnceMore
                      ? SlotVisualState.onceMoreTriggered
                      : SlotVisualState.winner;
                } else if (s.eventWonSlots.contains(slotId)) {
                  visual = SlotVisualState.eventWon;
                } else if (s.deactivatedSlots.contains(slotId)) {
                  visual = SlotVisualState.deactivated;
                } else if (s.activeSlotId == slotId ||
                    s.activeSnakeSlots.contains(slotId)) {
                  visual = SlotVisualState.active;
                } else if (danceSlots.contains(slotId)) {
                  visual = SlotVisualState.idleDance;
                } else {
                  visual = SlotVisualState.idle;
                }

                children.add(
                  Positioned(
                    left: xOf(pos.col),
                    top: yOf(pos.row),
                    width: cellW,
                    height: cellH,
                    child: SlotCell(
                      symbol: symbol,
                      visual: visual,
                      theme: widget.theme,
                    ),
                  ),
                );
              }

              return Stack(children: children);
            },
          ),
        ),
      ),
    );
  }
}
