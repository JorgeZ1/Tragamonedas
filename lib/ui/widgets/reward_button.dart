import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/game_controller.dart';
import '../../state/providers.dart';
import '../../theme/slot_theme.dart';

class RewardsPanel extends ConsumerStatefulWidget {
  const RewardsPanel({super.key});

  @override
  ConsumerState<RewardsPanel> createState() => _RewardsPanelState();
}

class _RewardsPanelState extends ConsumerState<RewardsPanel> {
  Timer? _ticker;
  bool _claimingAd = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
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
    final canClaimFree = ctrl.canClaimReward;
    final seconds = ctrl.rewardCooldownSeconds;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final freeSubtitle = canClaimFree
        ? 'Disponible ahora'
        : 'Disponible en ${hours}h ${minutes.toString().padLeft(2, '0')}m';

    return Column(
      children: [
        _RewardCard(
          icon: Icons.card_giftcard_rounded,
          title: '+100 MONEDAS GRATIS',
          subtitle: freeSubtitle,
          enabled: canClaimFree,
          colors: const [Color(0xFFF59E0B), Color(0xFFD97706)],
          onTap: ctrl.claimReward,
        ),
        const SizedBox(height: 14),
        _RewardCard(
          icon: Icons.ondemand_video_rounded,
          title:
              '+${GameController.adRewardForClaim(state.adsClaimedToday)} POR VIDEO',
          subtitle:
              '${state.adsClaimedToday}/${GameController.adRewardDailyLimit} usados hoy',
          enabled: ctrl.canClaimAdReward && !_claimingAd,
          colors: const [Color(0xFF8B5CF6), Color(0xFF5B21B6)],
          onTap: () async {
            setState(() => _claimingAd = true);
            // Punto de integración: el SDK real sustituirá esta espera y solo
            // llamará al controlador cuando confirme el anuncio completado.
            await Future.delayed(const Duration(milliseconds: 1200));
            await ctrl.claimAdReward();
            if (mounted) setState(() => _claimingAd = false);
          },
        ),
        const SizedBox(height: 12),
        Text(
          'Máximo 3 anuncios recompensados por día.',
          style: SlotTheme.bodyFont(size: 12, color: Colors.white70),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _RewardCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final List<Color> colors;
  final FutureOr<void> Function() onTap;

  const _RewardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white54, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 34),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SlotTheme.gameFont(size: 13, color: Colors.white),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: SlotTheme.bodyFont(size: 12, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
