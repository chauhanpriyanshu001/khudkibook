import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_dimens.dart';

/// Ergonomic accessors so screens read like design intent instead of
/// `Theme.of(context).colorScheme.onSurfaceVariant` chains.
extension AppThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;

  Color get headingColor => isDarkTheme ? cs.onSurface : cs.primary;

  Color get muted =>
      isDarkTheme ? AppColors.darkTextMuted : AppColors.lightTextMuted;

  Color get surfaceAlt =>
      isDarkTheme ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt;

  Color get outlineSoft =>
      isDarkTheme ? AppColors.darkOutline : AppColors.lightOutline;

  Color get canvas => isDarkTheme ? AppColors.darkBg : AppColors.lightBg;

  /// The signature brand gradient for the current brightness.
  List<Color> get brandGradient =>
      isDarkTheme ? AppColors.brandGradientDark : AppColors.brandGradient;

  /// A darker gradient for buttons that carry white text.
  List<Color> get ctaGradient => isDarkTheme
      ? AppColors.brandGradientDark
      : const <Color>[AppColors.brandStrong, AppColors.brandDeep];

  /// The cool counter-gradient used for spotlight panels.
  List<Color> get inkGradient =>
      isDarkTheme ? AppColors.inkGradientDark : AppColors.inkGradient;

  /// Warm shadow tint that matches the background instead of grey.
  Color get shadowTint => isDarkTheme ? Colors.black : const Color(0xFF3D2517);

  /// Base fill for loading placeholders.
  Color get skeletonBase =>
      isDarkTheme ? AppColors.darkSurfaceAlt : const Color(0xFFEFE6DD);

  /// Highlight that sweeps across a loading placeholder.
  Color get skeletonHighlight =>
      isDarkTheme ? const Color(0xFF352E2A) : const Color(0xFFFBF6F1);

  /// Elevation shadows that are warm in light mode and deep in dark mode.
  List<BoxShadow> get shadow1 => AppShadow.level1(isDarkTheme, shadowTint);
  List<BoxShadow> get shadow2 => AppShadow.level2(isDarkTheme, shadowTint);
  List<BoxShadow> get shadow3 => AppShadow.level3(isDarkTheme, shadowTint);
}
