import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../ads/ad_placement.dart';
import '../../theme/slot_machine_theme.dart';
import '../widgets/action_buttons.dart';
import '../widgets/ad_slot.dart';
import '../widgets/bet_grid.dart';
import '../widgets/header_panel.dart';
import '../widgets/slot_board.dart';

class SlotScreen extends ConsumerWidget {
  const SlotScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gameControllerProvider); // keep reactive
    final idleDanceActivity = ref.watch(idleDanceActivityProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF3DA5C9),
      body: Listener(
        onPointerDown: (_) =>
            ref.read(idleDanceActivityProvider.notifier).state++,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                  // ── Header (Mexican-arcade style) ──────────────────
                  HeaderPanel(),
                  SizedBox(height: 6),

                  // ── Main board (7×7) ───────────────────────────────
                  // The board is the flexible portion of the machine. This
                  // reserves room for the banner on compact devices instead
                  // of letting the bet panel overflow below the screen.
                  Expanded(
                    child: Row(
                      children: [
                        const AdSlot(
                          placement: AdPlacement.homeLeftRail,
                          format: AdSlotFormat.sideRail,
                          showPlaceholder: true,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final side = math.min(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              );
                              return Center(
                                child: SizedBox(
                                  width: side,
                                  height: side,
                                  child: SlotBoard(
                                    theme: kActiveSlotMachineTheme,
                                    activityRevision: idleDanceActivity,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        const AdSlot(
                          placement: AdPlacement.homeRightRail,
                          format: AdSlotFormat.sideRail,
                          showPlaceholder: true,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8),

                  // ── Action buttons: COLLECT | ← | → | START ────────
                  SizedBox(height: 44, child: ActionButtons()),
                  SizedBox(height: 6),

                  // ── Bet panel ──────────────────────────────────────
                  BetGrid(theme: kActiveSlotMachineTheme),

                  SizedBox(height: 8),
                  // Reserved banner position. Replace this placeholder with
                  // the provider widget when real ads are enabled.
                  AdSlot(
                    placement: AdPlacement.homeBanner,
                    showPlaceholder: true,
                  ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
