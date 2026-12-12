import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Two-font system:
/// * **Outfit** for display / headings — geometric, friendly, high impact.
///   The exact face used by khudkibook.in, so the app and the website look
///   like the same product.
/// * **Inter** for body & UI — designed for small sizes and long reading.
///
/// Both faces are bundled in `assets/fonts/`, which means they render on the
/// very first frame instead of being fetched from the network at runtime
/// (google_fonts only hits the network for variants we did not ship).
class AppTypography {
  const AppTypography._();

  static TextTheme build({
    required Color onSurface,
    Color? headingColor,
  }) {
    final TextStyle display =
        GoogleFonts.outfit(color: headingColor ?? onSurface);
    final TextStyle body = GoogleFonts.inter(color: onSurface);

    TextStyle d(double size, FontWeight weight, {double? height, double? ls}) =>
        display.copyWith(
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: ls,
        );

    TextStyle b(double size, FontWeight weight, {double? height, double? ls}) =>
        body.copyWith(
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: ls,
        );

    return TextTheme(
      displayLarge: d(44, FontWeight.w700, height: 1.06, ls: -1.2),
      displayMedium: d(36, FontWeight.w700, height: 1.1, ls: -1.0),
      displaySmall: d(31, FontWeight.w700, height: 1.14, ls: -0.7),
      headlineLarge: d(28, FontWeight.w700, height: 1.18, ls: -0.5),
      headlineMedium: d(24, FontWeight.w700, height: 1.2, ls: -0.4),
      headlineSmall: d(21, FontWeight.w700, height: 1.22, ls: -0.3),
      titleLarge: d(19, FontWeight.w600, height: 1.25),
      titleMedium: d(16.5, FontWeight.w600, height: 1.3),
      titleSmall: d(15, FontWeight.w600, height: 1.3),
      bodyLarge: b(16, FontWeight.w400, height: 1.5),
      bodyMedium: b(14, FontWeight.w400, height: 1.5),
      bodySmall: b(12.5, FontWeight.w400, height: 1.45),
      labelLarge: b(14.5, FontWeight.w600, height: 1.2, ls: 0.1),
      labelMedium: b(12.5, FontWeight.w600, height: 1.2, ls: 0.1),
      labelSmall: b(11, FontWeight.w600, height: 1.2, ls: 0.2),
    );
  }

  /// Display face, exposed for one-off hero copy that needs the brand voice
  /// without living in the [TextTheme] slots.
  static TextStyle display(
    BuildContext context, {
    double size = 28,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    final ThemeData theme = Theme.of(context);
    final Color defaultColor = theme.brightness == Brightness.light
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;
    return GoogleFonts.outfit(
      color: color ?? defaultColor,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}
