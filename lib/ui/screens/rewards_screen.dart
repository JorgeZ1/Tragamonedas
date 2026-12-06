import 'package:flutter/material.dart';

import '../../theme/slot_theme.dart';
import '../widgets/reward_button.dart';

class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SlotTheme.bgOuter,
      appBar: AppBar(
        title: Text('PREMIOS', style: SlotTheme.gameFont(size: 14)),
        backgroundColor: SlotTheme.bgOuter,
      ),
      // AppBar handles the status-bar inset; SafeArea keeps the final reward
      // action above the navigation area when Android enforces edge-to-edge.
      body: const SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(20),
          child: RewardsPanel(),
        ),
      ),
    );
  }
}
