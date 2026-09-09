import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity_x/velocity_x.dart';

class MyTheme {
  static ThemeData lightTheme(BuildContext context) => ThemeData(
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.orange,
        brightness: Brightness.light,
        primary: Vx.black,
        secondary: Colors.orange,
        surface: lightbg,
        onPrimary: Colors.white,
      ),
      cardColor: lightel,
      scaffoldBackgroundColor: lightbg,
      appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent, elevation: 0.0),
      iconTheme: IconThemeData(size: 28, color: context.primaryColor),
      primarySwatch: Colors.orange,
      primaryColor: Colors.black,
      canvasColor: lightbg,
      splashColor: Colors.orange.withValues(alpha: 0.15),
      highlightColor: Colors.orange.withValues(alpha: 0.08),
      fontFamily: GoogleFonts.pridi().fontFamily,
      cardTheme: CardThemeData(
        elevation: 0,
        color: lightel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: lightel,
        selectedColor: Colors.orange.withValues(alpha: 0.2),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightel.withValues(alpha: 0.6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.orange, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange.shade600,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: context.primaryColor,
          side: BorderSide(color: context.primaryColor.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: context.primaryColor.withValues(alpha: 0.12),
        thickness: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: Colors.orange.shade600,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      }),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: Colors.orange.shade600,
        selectionColor: Colors.orange.withValues(alpha: 0.3),
        selectionHandleColor: Colors.orange.shade600,
      ));

  static ThemeData darkTheme(BuildContext context) => ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.orange,
        brightness: Brightness.dark,
        primary: Vx.white,
        secondary: Colors.orange,
        surface: darkbg,
        onPrimary: Vx.black,
      ),
      cardColor: darklightel,
      scaffoldBackgroundColor: darkbg,
      appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent, elevation: 0.0),
      iconTheme: IconThemeData(size: 28, color: context.primaryColor),
      primarySwatch: Colors.orange,
      primaryColor: Colors.white,
      canvasColor: darkbg,
      splashColor: Colors.orange.withValues(alpha: 0.2),
      highlightColor: Colors.orange.withValues(alpha: 0.1),
      fontFamily: GoogleFonts.pridi().fontFamily,
      cardTheme: CardThemeData(
        elevation: 0,
        color: darklightel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darklightel,
        selectedColor: Colors.orange.withValues(alpha: 0.25),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darklightel.withValues(alpha: 0.8),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.orange, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange.shade600,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: context.primaryColor,
          side: BorderSide(color: context.primaryColor.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: context.primaryColor.withValues(alpha: 0.15),
        thickness: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: Colors.orange.shade600,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      }),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: Colors.orange.shade600,
        selectionColor: Colors.orange.withValues(alpha: 0.3),
        selectionHandleColor: Colors.orange.shade600,
      ));

  static Color darkbg = Vx.black;
  static Color darklightel = const Color.fromARGB(255, 35, 35, 35);

  static Color lightel = const Color.fromARGB(255, 234, 234, 234);
  static Color lightbg = const Color.fromARGB(255, 255, 255, 255);

  static Color accent = Colors.orange.shade600;

  static Color skeletonBase(BuildContext context) =>
      context.isDarkMode ? const Color.fromARGB(255, 40, 40, 40) : const Color(0xFFE3E3E3);

  static Color skeletonHighlight(BuildContext context) =>
      context.isDarkMode ? const Color.fromARGB(255, 60, 60, 60) : const Color(0xFFF3F3F3);
}

class MyDc {
  // ignore: avoid_types_as_parameter_names, non_constant_identifier_names
  static drkthm(BuildContext) => drkthm(drkthm(false));
}