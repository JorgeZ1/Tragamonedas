import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/game_controller.dart';
import '../../state/providers.dart';
import '../screens/stats_screen.dart';
import 'led_display.dart';

class HeaderPanel extends ConsumerWidget {
  const HeaderPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gameControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TopActionRow(),
        const SizedBox(height: 6),
        _CountersRow(winnings: s.winnings, credits: s.displayCredits),
      ],
    );
  }
}

class _TopActionRow extends ConsumerStatefulWidget {
  const _TopActionRow();

  @override
  ConsumerState<_TopActionRow> createState() => _TopActionRowState();
}

class _TopActionRowState extends ConsumerState<_TopActionRow> {
  Timer? _ticker;
  bool _showingAd = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    final ctrl = ref.read(gameControllerProvider.notifier);
    final freeReady = ctrl.canClaimReward && !state.isBusy;
    final remaining = ctrl.rewardCooldownSeconds;
    final freeLabel = freeReady
        ? 'GRATIS\n+100'
        : '${remaining ~/ 3600}H ${(remaining % 3600) ~/ 60}M\n+100';
    final nextAdReward = GameController.adRewardForClaim(state.adsClaimedToday);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _HeaderButton(
          icon: Icons.card_giftcard_rounded,
          label: freeLabel,
          colors: const [Color(0xFF10B981), Color(0xFF047857)],
          onTap: freeReady ? ctrl.claimReward : null,
        ),

        _HeaderButton(
          icon: Icons.ondemand_video_rounded,
          label: 'VIDEO ${state.adsClaimedToday}/4\n+$nextAdReward',
          colors: const [Color(0xFFF59E0B), Color(0xFFB45309)],
          onTap: ctrl.canClaimAdReward && !_showingAd
              ? () async {
                  setState(() => _showingAd = true);
                  await Future.delayed(const Duration(milliseconds: 1200));
                  await ctrl.claimAdReward();
                  if (mounted) setState(() => _showingAd = false);
                }
              : null,
        ),

        // Estadísticas
        _HeaderButton(
          icon: Icons.bar_chart_rounded,
          label: 'ESTADÍSTICAS',
          colors: const [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const StatsScreen())),
        ),
      ],
    );
  }
}

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final List<Color> colors;
  final VoidCallback? onTap;

  const _HeaderButton({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Opacity(
        opacity: onTap == null ? 0.48 : 1,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.2),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors[1].withValues(alpha: 0.5),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(height: 3),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 9,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountersRow extends StatelessWidget {
  final int winnings;
  final int credits;

  const _CountersRow({required this.winnings, required this.credits});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _RetroCounter(
            title: 'GANANCIAS',
            value: winnings,
            ledColor: const Color(0xFF10B981), // Emerald/Green Neon
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _RetroCounter(
            title: 'MONEDAS',
            value: credits,
            ledColor: const Color(0xFFF59E0B), // Amber Neon
          ),
        ),
      ],
    );
  }
}

class _RetroCounter extends StatelessWidget {
  final String title;
  final int value;
  final Color ledColor;

  const _RetroCounter({
    required this.title,
    required this.value,
    required this.ledColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A), // Very dark slate
        borderRadius: BorderRadius.circular(4), // Square look
        border: Border.all(color: const Color(0xFF334155), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 6),
          LedDisplay(
            value: value,
            digits: 6,
            height: 32,
            onColor: ledColor,
            offColor: ledColor.withValues(alpha: 0.08),
          ),
        ],
      ),
    );
  }
}
