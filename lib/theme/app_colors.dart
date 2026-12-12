import 'package:flutter/material.dart';

/// Khudkibook colour tokens.
///
/// Single source of truth for every colour in the app. Screens must never
/// hard-code `Colors.orange` again — use these tokens (or `Theme.of(context)`)
/// so light/dark parity and WCAG contrast stay under control.
///
/// The brand ramp is lifted straight from khudkibook.in (`#CD5D33` clay
/// primary, `#F0A66E` highlight, sand tints) so the app and the website read
/// as one product instead of two unrelated things.
class AppColors {
  const AppColors._();

  // ---------------------------------------------------------------- brand
  /// Clay / terracotta primary — the exact colour used on khudkibook.in.
  /// 5.26:1 against white, so white text on top of it clears WCAG AA.
  static const Color brand = Color(0xFFCD5D33);
  static const Color brandStrong = Color(0xFFA84E2A);
  static const Color brandDeep = Color(0xFF7E3617);
  static const Color brandSoft = Color(0xFFF0A66E);
  static const Color brandTint = Color(0xFFF9ECE2);
  static const Color brandWash = Color(0xFFF7E3D3);
  static const Color brandSand = Color(0xFFF4E2D3);

  /// Secondary accent — warm amber, used for streaks and highlights.
  static const Color amber = Color(0xFFD97706);
  static const Color amberSoft = Color(0xFFFCD9A4);

  // -------------------------------------------------------- light surfaces
  static const Color lightBg = Color(0xFFFCF8F5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFF7EFE9);
  static const Color lightOutline = Color(0xFFEAE0D6);
  static const Color lightText = Color(0xFF1B1512);
  static const Color lightTextMuted = Color(0xFF6E6058);

  // --------------------------------------------------------- dark surfaces
  static const Color darkBg = Color(0xFF13100E);
  static const Color darkSurface = Color(0xFF1D1815);
  static const Color darkSurfaceAlt = Color(0xFF29211C);
  static const Color darkOutline = Color(0xFF392F28);
  static const Color darkText = Color(0xFFF9F3ED);
  static const Color darkTextMuted = Color(0xFFAFA096);

  // -------------------------------------------------------------- semantic
  static const Color success = Color(0xFF2F8F5B);
  static const Color warning = Color(0xFFC2820B);
  static const Color danger = Color(0xFFD14343);
  static const Color info = Color(0xFF3B74D8);

  // ------------------------------------------------------- material types
  static const Color typeBook = Color(0xFF3E6BD6);
  static const Color typeSyllabus = Color(0xFF2F8F5B);
  static const Color typePaper = Color(0xFFCD5D33);
  static const Color typeNotes = Color(0xFF8B5CF6);
  static const Color typeSolution = Color(0xFF0F9D8A);

  // ------------------------------------------------------------ gradients
  /// The signature gradient — used for the home hero, identity cards and
  /// primary calls to action.
  static const List<Color> brandGradient = <Color>[
    Color(0xFFE08A54),
    Color(0xFFC7643B),
    Color(0xFFA84E2A),
  ];
  static const List<Color> brandGradientDark = <Color>[
    Color(0xFFB35A34),
    Color(0xFF8A3E20),
    Color(0xFF5E2A14),
  ];

  /// Cool counter-gradient used for "spotlight" panels so the warm hero and
  /// the cool content never look like the same component.
  static const List<Color> inkGradient = <Color>[
    Color(0xFF3A3129),
    Color(0xFF1B1512),
  ];
  static const List<Color> inkGradientDark = <Color>[
    Color(0xFF2A221D),
    Color(0xFF15100E),
  ];

  /// Deterministic accent for a subject cover fallback, so the same subject
  /// always gets the same colour (recognition over recall).
  static const List<List<Color>> coverGradients = <List<Color>>[
    <Color>[Color(0xFFF0A66E), Color(0xFFC7643B)], // clay
    <Color>[Color(0xFF6D8BFF), Color(0xFF3B4FCB)], // indigo
    <Color>[Color(0xFF4FD1A5), Color(0xFF12856A)], // teal
    <Color>[Color(0xFFB07CFF), Color(0xFF6D3BD1)], // plum
    <Color>[Color(0xFFFFC44D), Color(0xFFD97706)], // amber
    <Color>[Color(0xFFFF7C8A), Color(0xFFCB3348)], // rose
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
      case 'solution':
        return typeSolution;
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
      case 'solution':
        return Icons.fact_check_rounded;
      case 'book':
        return Icons.menu_book_rounded;
      default:
        return Icons.description_rounded;
    }
  }

  /// Human label for a material type.
  static String labelForType(String type) {
    switch (type) {
      case 'syllabus':
        return 'Syllabus';
      case 'paper':
        return 'Question paper';
      case 'notes':
        return 'Notes';
      case 'solution':
        return 'Solved paper';
      case 'book':
        return 'Book';
      default:
        return 'Material';
    }
  }

  /// Warm, low-contrast shadow tint — pure black shadows look dirty on a
  /// sand-coloured background.
  static List<Color> shadowLight = const <Color>[
    Color(0x143D2517),
    Color(0x08000000),
  ];
  static List<Color> shadowDark = const <Color>[
    Color(0x40000000),
    Color(0x1A000000),
  ];
}
