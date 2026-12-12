import 'package:flutter/material.dart';

/// Spacing, radii, motion and elevation tokens.
///
/// A 4pt spacing scale keeps rhythm consistent across every screen, and a
/// single motion vocabulary is what makes an app feel designed rather than
/// assembled.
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
  static const double huge = 40;

  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: lg);
  static const EdgeInsets card = EdgeInsets.all(lg);
}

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

/// Motion vocabulary.
///
/// Durations are short enough to feel instant and long enough to read as
/// intentional. Every animated widget routes through [adaptive] so the OS
/// "reduce motion" setting is respected everywhere, automatically.
class AppMotion {
  const AppMotion._();

  /// Press feedback.
  static const Duration fast = Duration(milliseconds: 140);

  /// Default state change: chips, selection, small reveals.
  static const Duration base = Duration(milliseconds: 240);

  /// Larger reveals: page-ish content, progress fills.
  static const Duration slow = Duration(milliseconds: 420);

  /// Entrance choreography.
  static const Duration entrance = Duration(milliseconds: 320);

  /// Per-item stagger step.
  static const Duration stagger = Duration(milliseconds: 45);

  /// The house curve — decelerating, confident, never bouncy.
  static const Curve curve = Curves.easeOutCubic;

  /// Curve for content that should feel alive when it lands.
  static const Curve curveSoft = Curves.easeOutBack;

  /// Curve for anything that leaves the screen.
  static const Curve curveExit = Curves.easeInCubic;

  /// Curve for the springy "lift" on press.
  static const Curve curvePress = Curves.easeOutQuint;

  /// Returns [duration] unless the user asked for reduced motion.
  static Duration adaptive(BuildContext context, Duration d) {
    return MediaQuery.maybeDisableAnimationsOf(context) == true
        ? Duration.zero
        : d;
  }

  /// Returns [duration] scaled by [factor] (used for staggered lists).
  static Duration staggerFor(BuildContext context, int index,
      {int max = 8, double step = 45}) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) {
      return Duration.zero;
    }
    final int capped = index > max ? max : index;
    return Duration(milliseconds: (step * capped).round());
  }
}

/// Soft, warm elevation.
///
/// Flat cards look cheap on a sand background; a wide, low-opacity shadow
/// gives depth without the grey halo of Material's default elevation.
class AppShadow {
  const AppShadow._();

  static List<BoxShadow> level1(bool isDark, Color tint) => <BoxShadow>[
        BoxShadow(
          color: tint.withValues(alpha: isDark ? 0.34 : 0.09),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: const Color(0x0A000000).withValues(alpha: isDark ? 0.4 : 1),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> level2(bool isDark, Color tint) => <BoxShadow>[
        BoxShadow(
          color: tint.withValues(alpha: isDark ? 0.46 : 0.14),
          blurRadius: 30,
          offset: const Offset(0, 12),
        ),
        BoxShadow(
          color: const Color(0x0A000000).withValues(alpha: isDark ? 0.5 : 1),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> level3(bool isDark, Color tint) => <BoxShadow>[
        BoxShadow(
          color: tint.withValues(alpha: isDark ? 0.58 : 0.2),
          blurRadius: 48,
          offset: const Offset(0, 22),
        ),
      ];
}

class AppTouch {
  const AppTouch._();

  static const double minTarget = 48;
}
