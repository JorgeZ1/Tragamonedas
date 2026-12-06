import 'package:flutter/material.dart';

import '../../data/symbols.dart';
import '../../theme/slot_machine_theme.dart';

enum SlotVisualState {
  idle,
  active,
  winner,
  onceMoreTriggered,
  eventWon,
  deactivated,
  idleDance,
}

class SlotCell extends StatefulWidget {
  final GameSymbol symbol;
  final SlotVisualState visual;
  final SlotMachineTheme theme;

  const SlotCell({
    super.key,
    required this.symbol,
    required this.visual,
    required this.theme,
  });

  @override
  State<SlotCell> createState() => _SlotCellState();
}

class _SlotCellState extends State<SlotCell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant SlotCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasFast = _isFastBlink(oldWidget.visual);
    final isFast = _isFastBlink(widget.visual);
    if (wasFast != isFast) {
      _pulse.duration = Duration(milliseconds: isFast ? 110 : 500);
      _pulse
        ..value = 0
        ..repeat(reverse: true);
    }
  }

  bool _isFastBlink(SlotVisualState visual) =>
      visual == SlotVisualState.onceMoreTriggered ||
      visual == SlotVisualState.winner ||
      visual == SlotVisualState.eventWon;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWinner = widget.visual == SlotVisualState.winner;
    final isOnceMore = widget.visual == SlotVisualState.onceMoreTriggered;
    final isEventWon = widget.visual == SlotVisualState.eventWon;

    if (isWinner ||
        isOnceMore ||
        isEventWon ||
        widget.visual == SlotVisualState.idleDance) {
      return AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => _buildCell(context),
      );
    }
    return _buildCell(context);
  }

  Widget _buildCell(BuildContext context) {
    final isWinner = widget.visual == SlotVisualState.winner;
    final isOnceMore = widget.visual == SlotVisualState.onceMoreTriggered;
    final isEventWon = widget.visual == SlotVisualState.eventWon;
    final isActive = widget.visual == SlotVisualState.active;
    final isDeactivated = widget.visual == SlotVisualState.deactivated;
    final isIdleDance = widget.visual == SlotVisualState.idleDance;

    // Border color
    Color borderColor;
    if (isOnceMore) {
      borderColor = _pulse.value < 0.5
          ? widget.theme.cell.onceMoreFirst
          : widget.theme.cell.onceMoreSecond;
    } else if (isWinner || isEventWon) {
      borderColor = Color.lerp(
        widget.theme.cell.winnerStart,
        widget.theme.cell.winnerEnd,
        _pulse.value,
      )!;
    } else if (isActive) {
      borderColor = widget.theme.cell.activeBorder;
    } else if (isIdleDance) {
      borderColor = Color.lerp(
        widget.theme.cell.activeBorder,
        const Color(0xFFFF6B6B),
        _pulse.value,
      )!;
    } else {
      borderColor = widget.theme.cell.idleBorder;
    }

    // Background
    Color bgColor;
    if (isDeactivated) {
      bgColor = widget.theme.cell.deactivatedBackground;
    } else if (isOnceMore) {
      bgColor = _pulse.value < 0.5
          ? widget.theme.cell.onceMoreGlow
          : widget.theme.cell.idleBackground;
    } else if (isWinner || isEventWon) {
      bgColor = Color.lerp(
        widget.theme.cell.activeBackground,
        widget.theme.cell.idleBackground,
        _pulse.value,
      )!;
    } else if (isActive) {
      bgColor = widget.theme.cell.activeBackground;
    } else if (isIdleDance) {
      bgColor = Color.lerp(
        const Color(0xFFB91C1C),
        widget.theme.cell.activeBackground,
        _pulse.value,
      )!;
    } else {
      bgColor = widget.theme.cell.idleBackground;
    }

    return AnimatedContainer(
      duration: Duration(milliseconds: isOnceMore ? 20 : 100),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(widget.theme.cell.radius),
        border: Border.all(
          color: borderColor,
          width: isActive || isWinner || isEventWon || isOnceMore || isIdleDance
              ? 3
              : 1,
        ),
        boxShadow: isOnceMore
            ? [
                BoxShadow(
                  color: widget.theme.cell.onceMoreGlow.withValues(
                    alpha: _pulse.value < 0.5 ? 1.0 : 0.25,
                  ),
                  blurRadius: 14,
                  spreadRadius: 4,
                ),
              ]
            : isActive
            ? [
                BoxShadow(
                  color: widget.theme.cell.activeBorder.withValues(alpha: 0.8),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ]
            : isWinner || isEventWon || isIdleDance
            ? [
                BoxShadow(
                  color: widget.theme.cell.winnerStart.withValues(
                    alpha: 0.8 * (1.0 - _pulse.value),
                  ),
                  blurRadius: 8,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(2),
      child: Opacity(
        opacity: isDeactivated ? 0.4 : 1.0,
        child: _SymbolDisplay(symbol: widget.symbol, theme: widget.theme),
      ),
    );
  }
}

class _SymbolDisplay extends StatelessWidget {
  final GameSymbol symbol;
  final SlotMachineTheme theme;
  const _SymbolDisplay({required this.symbol, required this.theme});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final base = c.biggest.shortestSide;
        return _render(symbol, base, theme);
      },
    );
  }

  static Widget _render(GameSymbol s, double base, SlotMachineTheme theme) {
    // ONCE MORE
    if (s.isOnceMore) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: _OutlinedMachineText(
          'ONCE\nMORE',
          fontSize: base * 0.21,
          foreground: const Color(0xFFF1F1EF),
        ),
      );
    }

    if (s.type == 'bar') {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _OutlinedMachineText(
              '50',
              fontSize: base * 0.34,
              foreground: const Color(0xFFFF1E1E),
            ),
            _BarPlate(fontSize: base * 0.22),
          ],
        ),
      );
    }

    final iconName = s.baseType ?? s.type;
    final scale = s.isMini ? 0.6 : (s.type == 'cherry' ? 1.0 : 0.82);

    Widget icon = Image.asset(
      theme.symbolAssetFor(iconName),
      width: base * scale,
      height: base * scale,
      fit: BoxFit.contain,
    );
    if (s.type == 'cherry') {
      icon = ClipRect(child: Transform.scale(scale: 1.22, child: icon));
    }

    if (s.type == 'bar1000') {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BarPlate(fontSize: base * 0.20),
            _OutlinedMachineText(
              '100',
              fontSize: base * 0.29,
              foreground: const Color(0xFFFF2424),
            ),
            _BarPlate(fontSize: base * 0.20),
          ],
        ),
      );
    }

    return icon;
  }
}

class _BarPlate extends StatelessWidget {
  final double fontSize;
  const _BarPlate({required this.fontSize});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize * 0.28),
      color: const Color(0xFF111111),
      child: Text(
        'BAR',
        style: TextStyle(
          fontSize: fontSize,
          height: 1.02,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _OutlinedMachineText extends StatelessWidget {
  final String text;
  final double fontSize;
  final Color foreground;

  const _OutlinedMachineText(
    this.text, {
    required this.fontSize,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: fontSize,
      height: 0.92,
      fontWeight: FontWeight.w900,
    );
    return Stack(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize * 0.16
              ..color = Colors.black,
          ),
        ),
        Text(
          text,
          textAlign: TextAlign.center,
          style: base.copyWith(color: foreground),
        ),
      ],
    );
  }
}
