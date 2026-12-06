import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/symbols.dart';
import '../../state/providers.dart';
import '../../theme/slot_machine_theme.dart';
import 'led_display.dart';

/// Bottom bet panel — Mexican-arcade style:
///   Prize value (red) → symbol cell → 7-seg LED → big physical 3D button
class BetGrid extends ConsumerStatefulWidget {
  final SlotMachineTheme theme;

  const BetGrid({super.key, this.theme = kActiveSlotMachineTheme});

  // Order matches the reference image (left → right)
  static const List<String> _order = [
    'apple',
    'watermelon',
    'star',
    'seven',
    'bar',
    'bell',
    'plum',
    'orange',
    'cherry',
  ];

  @override
  ConsumerState<BetGrid> createState() => _BetGridState();
}

class _BetGridState extends ConsumerState<BetGrid> {
  final _gridKey = GlobalKey();
  final _visitedTypes = <String>{};
  int? _activePointer;

  void _selectAt(
    PointerEvent event, {
    required bool disabled,
    required bool Function(String type) placeBet,
  }) {
    if (disabled || _activePointer != event.pointer) return;
    final renderObject = _gridKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox) return;

    final local = renderObject.globalToLocal(event.position);
    if (!renderObject.paintBounds.contains(local)) return;
    final columnWidth = renderObject.size.width / BetGrid._order.length;
    final index = (local.dx / columnWidth).floor().clamp(
      0,
      BetGrid._order.length - 1,
    );
    final type = BetGrid._order[index];
    if (!_visitedTypes.add(type)) return;

    if (placeBet(type)) HapticFeedback.selectionClick();
  }

  void _finishPointer(PointerEvent event) {
    if (_activePointer != event.pointer) return;
    _activePointer = null;
    _visitedTypes.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gameControllerProvider);
    final ctrl = ref.read(gameControllerProvider.notifier);
    final disabled = s.isBusy || s.winnings > 0;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        _activePointer = event.pointer;
        _visitedTypes.clear();
        _selectAt(event, disabled: disabled, placeBet: ctrl.placeBet);
      },
      onPointerMove: (event) =>
          _selectAt(event, disabled: disabled, placeBet: ctrl.placeBet),
      onPointerUp: _finishPointer,
      onPointerCancel: _finishPointer,
      child: Container(
        key: _gridKey,
        decoration: BoxDecoration(
          color: const Color(0xFFE67E00),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFFBBF24), width: 2),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: BetGrid._order.map((type) {
            final sym = symbolByType(type);
            final count = s.selectedBets[type] ?? 0;
            return Expanded(
              child: _BetColumn(
                symbol: sym,
                count: count,
                disabled: disabled,
                theme: widget.theme,
                onTap: () => false,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _BetColumn extends StatelessWidget {
  final GameSymbol symbol;
  final int count;
  final bool disabled;
  final SlotMachineTheme theme;
  final bool Function() onTap;

  const _BetColumn({
    required this.symbol,
    required this.count,
    required this.disabled,
    required this.theme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = count > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Prize value (red number) ─────────────────────────────
          FittedBox(
            child: Text(
              '${symbol.prize}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Color(0xFFDC2626),
              ),
            ),
          ),
          const SizedBox(height: 2),

          // ── Symbol cell (white box, sharp corners) ──────────────
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFFEF9C3) : Colors.white,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: selected
                    ? const Color(0xFFFBBF24)
                    : const Color(0xFF9CA3AF),
                width: selected ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.all(2),
            child: AspectRatio(
              aspectRatio: 1,
              child: _SymbolIcon(symbol: symbol, theme: theme),
            ),
          ),
          const SizedBox(height: 3),

          // ── 7-segment LED counter ────────────────────────────────
          LedDisplay(value: count, height: 18),
          const SizedBox(height: 4),

          // ── Physical 3D arcade button ────────────────────────────
          _ArcadeBetButton(
            enabled: !disabled,
            pressed: selected,
            onTap: disabled ? null : onTap,
            handleInput: false,
          ),
        ],
      ),
    );
  }
}

class _SymbolIcon extends StatelessWidget {
  final GameSymbol symbol;
  final SlotMachineTheme theme;
  const _SymbolIcon({required this.symbol, required this.theme});

  @override
  Widget build(BuildContext context) {
    final iconName = symbol.baseType ?? symbol.type;
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: ClipRect(
        child: Transform.scale(
          scale: symbol.type == 'cherry' ? 1.18 : 1.0,
          child: Image.asset(
            theme.symbolAssetFor(iconName),
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

/// Physical button styled like the round white plungers on Mexican
/// arcade slots. Has a clear "depressed" state when held / selected.
class _ArcadeBetButton extends StatefulWidget {
  final bool enabled;
  final bool pressed;
  final bool Function()? onTap;
  final bool handleInput;

  const _ArcadeBetButton({
    required this.enabled,
    required this.pressed,
    required this.onTap,
    required this.handleInput,
  });

  @override
  State<_ArcadeBetButton> createState() => _ArcadeBetButtonState();
}

class _ArcadeBetButtonState extends State<_ArcadeBetButton> {
  bool _hold = false;
  bool _longPress = false;
  bool _repeatPulse = false;
  Timer? _longPressTimer;
  Timer? _repeatTimer;

  void _pressDown() {
    if (!widget.enabled) {
      HapticFeedback.lightImpact();
      return;
    }
    setState(() => _hold = true);
    HapticFeedback.selectionClick();
    if (widget.onTap?.call() == false) {
      _release();
      return;
    }
    _longPressTimer = Timer(const Duration(milliseconds: 360), () {
      if (!mounted || !_hold) return;
      setState(() => _longPress = true);
      HapticFeedback.mediumImpact();
      _repeatTimer = Timer.periodic(const Duration(milliseconds: 170), (_) {
        if (!mounted || !_hold || widget.onTap?.call() == false) {
          _release();
          return;
        }
        HapticFeedback.selectionClick();
        setState(() => _repeatPulse = !_repeatPulse);
      });
    });
  }

  void _release() {
    _longPressTimer?.cancel();
    _repeatTimer?.cancel();
    _longPressTimer = null;
    _repeatTimer = null;
    if (!mounted) return;
    setState(() {
      _hold = false;
      _longPress = false;
      _repeatPulse = false;
    });
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _repeatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Disabled → mismos colores, solo atenuados (NO parece "botón presionado").
    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.52,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.handleInput ? (_) => _pressDown() : null,
        onTapUp: widget.handleInput ? (_) => _release() : null,
        onTapCancel: widget.handleInput ? _release : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 55),
          curve: Curves.easeOut,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          transform: Matrix4.translationValues(0, _hold ? 3 : 0, 0),
          // Transform(rotateX) da la forma trapezoidal / perspectiva POV
          // que da el aspecto 3D del botón visto desde arriba.
          // NOTA: el Transform va fuera del AnimatedContainer. Lo que
          // cambia con la animación es el padding-bottom (no la posición),
          // y AnimatedContainer anima el padding internamente — correctamente
          // incluso cuando el widget está dentro de un Transform.
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.002) // factor de perspectiva POV
              ..rotateX(-0.35), // inclinación ~20° (vista desde arriba)
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 60),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                // Cuerpo exterior del botón (base gris/blanca)
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFFFF), Color(0xFF94A3B8)],
                ),
                borderRadius: BorderRadius.circular(8),
                boxShadow: _hold || !widget.enabled
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x77000000),
                          offset: Offset(0, 5),
                          blurRadius: 4,
                        ),
                      ],
              ),
              // ── Cómo funciona la animación de "hundimiento" ──────────
              // La cara interior se MUEVE dentro del cuerpo exterior fijo.
              // Cambiamos top y bottom juntos para que la POSICIÓN cambie,
              // no el tamaño:
              //
              //   UP   → top:1, bottom:8 → cara en lo ALTO del cuerpo
              //                            rim frontal (abajo) visible = botón LEVANTADO
              //   DOWN → top:7, bottom:1 → cara en lo BAJO del cuerpo
              //                            rim frontal casi desaparece  = botón HUNDIDO
              //
              // La cara se desplaza ~6px hacia abajo dentro del cuerpo.
              // Con rotateX(-0.35) el "abajo local" es el frente del botón
              // (la parte más cercana al espectador), así que hundirse abajo
              // se percibe visualmente como "entrar hacia adentro". ✓
              padding: EdgeInsets.only(
                top: _hold ? (_longPress && _repeatPulse ? 8.0 : 7.0) : 1.0,
                left: 2,
                right: 2,
                bottom: _hold ? (_longPress && _repeatPulse ? 0.0 : 1.0) : 8.0,
              ),
              child: Container(
                // Cara del botón: más oscura cuando está hundida (efecto recessed)
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _hold
                        // Hundido → más gris/oscuro (sombra interior)
                        ? const [
                            Color(0xFFD1D5DB),
                            Color(0xFFB0B8C4),
                            Color(0xFF9CA8B4),
                            Color(0xFF8E9BAA),
                          ]
                        // Levantado → blanco brillante
                        : const [
                            Color(0xFFFFFFFF),
                            Color(0xFFF3F4F6),
                            Color(0xFFE5E7EB),
                            Color(0xFFD1D5DB),
                          ],
                    stops: const [0.0, 0.3, 0.7, 1.0],
                  ),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    // Borde más oscuro al hundirse (borde de la cavidad)
                    color: _hold ? const Color(0xFF9CA3AF) : Colors.white,
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
