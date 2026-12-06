import 'package:flutter/material.dart';

import '../../theme/slot_machine_theme.dart';
import 'double_up_overlay.dart';

/// The 5x3 centre panel of the board.
/// Shows: logo → message → doubling overlay.
class CenterDisplay extends StatelessWidget {
  final SlotMachineTheme theme;

  const CenterDisplay({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(theme.board.centerRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── Background image ──────────────
          Image.asset(theme.board.centerImageAsset, fit: BoxFit.cover),

          // ── Message overlay (Disabled per user request) ────────────
          // if (s.messageTitle != null && !s.doublingActive)
          //   _MessageOverlay(
          //     symbol: s.messageSymbol,
          //     title: s.messageTitle!,
          //     details: s.messageDetails,
          //   ),

          // ── Doubling overlay ───────────────────────────────────────
          const DoubleUpOverlay(),
        ],
      ),
    );
  }
}
