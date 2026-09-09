import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_theme.dart';

/// Backwards-compatible shim.
///
/// The real theme now lives in `lib/theme/`. This class is kept so that any
/// screen that has not been migrated yet keeps compiling. Prefer [AppTheme]
/// and the tokens in `lib/theme/app_colors.dart` for new code.
class MyTheme {
  static ThemeData lightTheme(BuildContext context) => AppTheme.light();
  static ThemeData darkTheme(BuildContext context) => AppTheme.dark();

  static Color accent = AppColors.brand;
  static Color darkbg = AppColors.darkBg;
  static Color darklightel = AppColors.darkSurfaceAlt;
  static Color lightel = AppColors.lightSurfaceAlt;
  static Color lightbg = AppColors.lightBg;

  static Color skeletonBase(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkSurfaceAlt
          : const Color(0xFFEFE6DD);

  static Color skeletonHighlight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF352E2A)
          : const Color(0xFFFBF6F1);
}
