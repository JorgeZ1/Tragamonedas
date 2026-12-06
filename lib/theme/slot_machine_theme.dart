import 'package:flutter/material.dart';

/// Recursos visuales intercambiables de una máquina.
///
/// Los IDs de símbolo siguen perteneciendo al motor de juego; esta clase solo
/// decide cómo se ven. Por eso una temática no cambia probabilidades, premios
/// ni la lógica de giro.
class SlotMachineTheme {
  final String id;
  final String displayName;
  final BoardArtwork board;
  final SlotCellArtwork cell;
  final Map<String, String> symbolAssets;

  const SlotMachineTheme({
    required this.id,
    required this.displayName,
    required this.board,
    required this.cell,
    required this.symbolAssets,
  });

  /// Falls back to the legacy icon while a new theme is being completed.
  String symbolAssetFor(String symbolId) {
    return symbolAssets[symbolId] ?? 'assets/icons/$symbolId.png';
  }
}

class BoardArtwork {
  final Color frameFill;
  final Color frameBorder;
  final double frameBorderWidth;
  final double frameRadius;
  final double framePadding;
  final List<BoxShadow> frameShadow;
  final String centerImageAsset;
  final double centerRadius;

  const BoardArtwork({
    required this.frameFill,
    required this.frameBorder,
    required this.frameBorderWidth,
    required this.frameRadius,
    required this.framePadding,
    required this.frameShadow,
    required this.centerImageAsset,
    required this.centerRadius,
  });
}

class SlotCellArtwork {
  final Color idleBackground;
  final Color idleBorder;
  final Color activeBackground;
  final Color activeBorder;
  final Color winnerStart;
  final Color winnerEnd;
  final Color onceMoreFirst;
  final Color onceMoreSecond;
  final Color onceMoreGlow;
  final Color deactivatedBackground;
  final double radius;

  const SlotCellArtwork({
    required this.idleBackground,
    required this.idleBorder,
    required this.activeBackground,
    required this.activeBorder,
    required this.winnerStart,
    required this.winnerEnd,
    required this.onceMoreFirst,
    required this.onceMoreSecond,
    required this.onceMoreGlow,
    required this.deactivatedBackground,
    required this.radius,
  });
}

/// Tema actual. Cambiar esta constante cambia todos los recursos del tablero.
const SlotMachineTheme kActiveSlotMachineTheme = kClassicMexicoTheme;

/// Apariencia actual, extraída del código para conservarla como una temática.
const SlotMachineTheme kClassicMexicoTheme = SlotMachineTheme(
  id: 'classic_mexico',
  displayName: 'México clásico',
  board: BoardArtwork(
    frameFill: Color(0xFFE67E00),
    frameBorder: Color(0xFFFBBF24),
    frameBorderWidth: 3,
    frameRadius: 6,
    framePadding: 4,
    frameShadow: [
      BoxShadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 4)),
    ],
    centerImageAsset: 'assets/images/slot_center_bg.png',
    centerRadius: 6,
  ),
  cell: SlotCellArtwork(
    idleBackground: Colors.white,
    idleBorder: Colors.black,
    activeBackground: Colors.red,
    activeBorder: Colors.redAccent,
    winnerStart: Colors.redAccent,
    winnerEnd: Colors.black,
    onceMoreFirst: Color(0xFFFFF200),
    onceMoreSecond: Color(0xFF0B3DFF),
    onceMoreGlow: Color(0xFF00E5FF),
    deactivatedBackground: Color(0xFF6B7280),
    radius: 2,
  ),
  symbolAssets: {
    'apple': 'assets/icons/apple.png',
    'bell': 'assets/icons/bell-classic-v2.png',
    'cherry': 'assets/icons/cherry-classic-v2.png',
    'lemon': 'assets/icons/lemon.png',
    'orange': 'assets/icons/orange.png',
    'plum': 'assets/icons/plum-classic-v2.png',
    'seven': 'assets/icons/seven.png',
    'star': 'assets/icons/star.png',
    'watermelon': 'assets/icons/watermelon-classic-v2.png',
  },
);
