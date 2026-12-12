import 'package:flutter/material.dart';

/// A themed icon slot.
///
/// The app used to run a perpetual float/pulse animation on ~55 icons at once
/// (every icon owned its own `AnimationController`), which meant a constant
/// stream of repaints for motion nobody consciously saw. Icons are now plain
/// and free; motion is spent where it reads — entrances, press states,
/// progress and the home hero.
class AppIcon extends StatelessWidget {
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (icon == null) return const SizedBox.shrink();
    return Icon(
      icon,
      size: size,
      color: color,
      semanticLabel: semanticLabel,
    );
  }
}
