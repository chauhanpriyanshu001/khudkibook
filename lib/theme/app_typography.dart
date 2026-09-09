import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Two-font system:
/// * **Outfit** for display / headings — geometric, friendly, high impact.
/// * **Inter** for body & UI — designed for small sizes and long reading.
///
/// The old app used `Pridi` for *everything*, including 11px labels, which
/// hurt legibility. Pairing a display face with a UI face gives hierarchy
/// without shouting.
class AppTypography {
  const AppTypography._();

  static TextTheme build({required Color onSurface}) {
    final TextStyle display = GoogleFonts.outfit(color: onSurface);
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
      displayLarge: d(40, FontWeight.w700, height: 1.1, ls: -1.0),
      displayMedium: d(34, FontWeight.w700, height: 1.12, ls: -0.8),
      displaySmall: d(30, FontWeight.w700, height: 1.15, ls: -0.6),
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
}
