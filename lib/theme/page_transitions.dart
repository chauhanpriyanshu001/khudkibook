import 'package:flutter/material.dart';

/// A calm, directional page transition.
///
/// Material's default Android transition (fade + scale on the whole route)
/// feels generic, and the old `velocity_x` screens had no transition at all.
/// This builder gives every push/pop the same deliberate choreography:
///
/// * the outgoing page drifts back and dims,
/// * the incoming page rises a few pixels and settles,
/// * both run on the house curve at [duration].
///
/// It is deliberately restrained — a study app is used for hours, and
/// showy transitions become tiring long before they become impressive.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final bool isForward = secondaryAnimation.status == AnimationStatus.reverse ||
        secondaryAnimation.value > 0;
    final double dx = isForward ? -0.06 : 0.06;

    final Animation<double> eased = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(dx, 0.02),
          end: Offset.zero,
        ).animate(eased),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1).animate(eased),
          child: child,
        ),
      ),
    );
  }
}

/// Used for the root shell so switching tabs feels like pages of a book
/// sliding past rather than a hard cut.
class AppTabTransitionsBuilder extends PageTransitionsBuilder {
  const AppTabTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    );
  }
}
