import 'package:flutter/material.dart';

import '../../ads/ad_placement.dart';

enum AdSlotFormat { banner, sideRail }

class AdSlot extends StatelessWidget {
  final AdPlacement placement;
  final double height;
  final bool showPlaceholder;
  final AdSlotFormat format;

  const AdSlot({
    required this.placement,
    this.height = 50,
    this.showPlaceholder = false,
    this.format = AdSlotFormat.banner,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // No reserves game space until an ad provider has returned real content.
    // The placeholder can still be enabled intentionally for layout previews.
    if (!showPlaceholder) return const SizedBox.shrink();

    final isRail = format == AdSlotFormat.sideRail;
    return SizedBox(
      height: isRail ? double.infinity : height,
      width: isRail ? 24 : double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
