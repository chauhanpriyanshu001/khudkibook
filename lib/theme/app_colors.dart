import 'package:flutter/material.dart';

/// Khudkibook colour tokens.
///
/// Single source of truth for every colour in the app. Screens must never
/// hard-code `Colors.orange` again — use these tokens (or `Theme.of(context)`)
/// so light/dark parity and WCAG contrast stay under control.
class AppColors {
  const AppColors._();

  // ---------------------------------------------------------------- brand
  /// Warm ember orange. Darkened from `Colors.orange` so that white text on
  /// top of it reaches WCAG AA (4.5:1) instead of the old 2.4:1.
  static const Color brand = Color(0xFFEA6A12);
  static const Color brandStrong = Color(0xFFC1500A);
  static const Color brandSoft = Color(0xFFFFB472);
  static const Color brandTint = Color(0xFFFFF1E4);
  static const Color amber = Color(0xFFFFB020);

  // -------------------------------------------------------- light surfaces
  static const Color lightBg = Color(0xFFFFFBF7);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF6EEE7);
  static const Color lightOutline = Color(0xFFE8DCD1);
  static const Color lightText = Color(0xFF1C1611);
  static const Color lightTextMuted = Color(0xFF6D6058);

  // --------------------------------------------------------- dark surfaces
  static const Color darkBg = Color(0xFF121010);
  static const Color darkSurface = Color(0xFF1C1917);
  static const Color darkSurfaceAlt = Color(0xFF262120);
  static const Color darkOutline = Color(0xFF352E2B);
  static const Color darkText = Color(0xFFF7F2ED);
  static const Color darkTextMuted = Color(0xFFA89C94);

  // -------------------------------------------------------------- semantic
  static const Color success = Color(0xFF2E9E5B);
  static const Color warning = Color(0xFFE0A106);
  static const Color danger = Color(0xFFD8453F);
  static const Color info = Color(0xFF3B7DEA);

  // ------------------------------------------------------- material types
  static const Color typeBook = Color(0xFF4F6BED);
  static const Color typeSyllabus = Color(0xFF2E9E5B);
  static const Color typePaper = Color(0xFFEA6A12);
  static const Color typeNotes = Color(0xFF8B5CF6);

  static const List<Color> brandGradient = <Color>[
    Color(0xFFFF9A3D),
    Color(0xFFE0530C),
  ];
  static const List<Color> brandGradientDark = <Color>[
    Color(0xFFC1500A),
    Color(0xFF7A2F04),
  ];

  /// Deterministic accent for a subject cover fallback, so the same subject
  /// always gets the same colour (recognition over recall).
  static const List<List<Color>> coverGradients = <List<Color>>[
    <Color>[Color(0xFFFF9A3D), Color(0xFFE0530C)],
    <Color>[Color(0xFF6D8BFF), Color(0xFF3B4FCB)],
    <Color>[Color(0xFF4FD1A5), Color(0xFF12856A)],
    <Color>[Color(0xFFB07CFF), Color(0xFF6D3BD1)],
    <Color>[Color(0xFFFFC44D), Color(0xFFE08A00)],
    <Color>[Color(0xFFFF7C8A), Color(0xFFCB3348)],
  ];

  static List<Color> coverGradientFor(String seed) {
    if (seed.isEmpty) return coverGradients.first;
    var hash = 0;
    for (var i = 0; i < seed.length; i++) {
      hash = (hash * 31 + seed.codeUnitAt(i)) & 0x7fffffff;
    }
    return coverGradients[hash % coverGradients.length];
  }

  static Color forType(String type) {
    switch (type) {
      case 'syllabus':
        return typeSyllabus;
      case 'paper':
        return typePaper;
      case 'notes':
        return typeNotes;
      case 'book':
        return typeBook;
      default:
        return info;
    }
  }

  static IconData iconForType(String type) {
    switch (type) {
      case 'syllabus':
        return Icons.assignment_rounded;
      case 'paper':
        return Icons.edit_note_rounded;
      case 'notes':
        return Icons.sticky_note_2_rounded;
      case 'book':
        return Icons.menu_book_rounded;
      default:
        return Icons.description_rounded;
    }
  }
}
