import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Small, explicit theme helpers that replace scattered `velocity_x`
/// extensions (`context.primaryColor`, `context.canvasColor`, ...) which were
/// semantically misleading — `primaryColor` was actually the *text* colour.
extension AppThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;

  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;

  /// Secondary text colour — always AA against the surface.
  Color get muted =>
      isDarkTheme ? AppColors.darkTextMuted : AppColors.lightTextMuted;

  /// Subtle raised container (chips, skeletons, inputs).
  Color get surfaceAlt =>
      isDarkTheme ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt;

  Color get outlineSoft =>
      isDarkTheme ? AppColors.darkOutline : AppColors.lightOutline;

  List<Color> get brandGradient => isDarkTheme
      ? AppColors.brandGradientDark
      : AppColors.brandGradient;
}
