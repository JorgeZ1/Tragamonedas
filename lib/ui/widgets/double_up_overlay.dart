import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';

/// Dos pilotos fijos integrados en los ojos de la calavera.
/// Son solamente indicadores: la elección se hace con las flechas físicas.
class DoubleUpOverlay extends ConsumerStatefulWidget {
  const DoubleUpOverlay({super.key});

  @override
  ConsumerState<DoubleUpOverlay> createState() => _DoubleUpOverlayState();
}

class _DoubleUpOverlayState extends ConsumerState<DoubleUpOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _standby;

  @override
  void initState() {
    super.initState();
    _standby = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..repeat();
  }

  @override
  void dispose() {
    _standby.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    final active = state.doublingActive;
    final waitingForChoice = active && state.doubleHighlight == null;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _standby,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            // Centros medidos sobre slot_center_bg.png. Las proporciones mantienen
            // cada piloto dentro de su ojo aunque el tablero cambie de tamaño.
            const lampSize = 20.0;
            final left = constraints.maxWidth * 0.398 - lampSize / 2;
            final right = constraints.maxWidth * 0.600 - lampSize / 2;
            final top = constraints.maxHeight * 0.430 - lampSize / 2;

            final standbyLeft = _standby.value < 0.5;
            final leftLit = waitingForChoice
                ? standbyLeft
                : active && state.doubleHighlight == 'left';
            final rightLit = waitingForChoice
                ? !standbyLeft
                : active && state.doubleHighlight == 'right';

            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: top,
                  child: _MachineLamp(lit: leftLit),
                ),
                Positioned(
                  left: right,
                  top: top,
                  child: _MachineLamp(lit: rightLit),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MachineLamp extends StatelessWidget {
  final bool lit;

  const _MachineLamp({required this.lit});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 42),
      width: 20,
      height: 20,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE2D8C9), Color(0xFF827567), Color(0xFF342F2B)],
        ),
        border: Border.all(color: const Color(0xFF171310)),
        boxShadow: lit
            ? const [
                BoxShadow(
                  color: Color(0xD9FF1A0A),
                  blurRadius: 11,
                  spreadRadius: 2,
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x99000000),
                  offset: Offset(0, 1),
                  blurRadius: 2,
                ),
              ],
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 42),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.35, -0.4),
            colors: lit
                ? const [
                    Color(0xFFFFF0E8),
                    Color(0xFFFF3828),
                    Color(0xFFB40000),
                  ]
                : const [
                    Color(0xFF7B2925),
                    Color(0xFF3B0C0A),
                    Color(0xFF190504),
                  ],
            stops: const [0, 0.38, 1],
          ),
          border: Border.all(
            color: lit ? const Color(0xFFFF958B) : const Color(0xFF210504),
            width: 0.8,
          ),
        ),
      ),
    );
  }
}
