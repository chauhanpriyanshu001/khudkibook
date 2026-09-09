import 'package:flutter/widgets.dart';

/// 4pt spacing scale. Every gap in the app should come from here so rhythm
/// stays consistent across screens.
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: lg);
  static const EdgeInsets card = EdgeInsets.all(lg);
}

/// Corner radii. Larger radii on containers, smaller on nested elements.
class AppRadius {
  const AppRadius._();

  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 26;
  static const double pill = 999;

  static BorderRadius all(double r) => BorderRadius.circular(r);
}

/// Motion tokens. Short, purposeful, never blocking.
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 420);
  static const Curve curve = Curves.easeOutCubic;

  /// Respects the OS "reduce motion" accessibility setting.
  static Duration adaptive(BuildContext context, Duration d) {
    return MediaQuery.maybeOf(context)?.disableAnimations == true
        ? Duration.zero
        : d;
  }
}

/// Minimum interactive size (Material + WCAG 2.5.5 target size).
class AppTouch {
  const AppTouch._();
  static const double minTarget = 48;
}
