import 'package:flutter/material.dart';

/// A compact, subject-level record from the global catalog.
///
/// Searching for material used to mean materialising every book, paper and
/// syllabus in the university (~60 000 objects) and scanning all of them on
/// every keystroke. The app now searches a compact index of *subjects* and
/// opens the subject page, which is both faster and the flow the website
/// itself uses.
@immutable
class CatalogSearchRecord {
  /// Branch slug, e.g. `civil`.
  final String branchSlug;

  /// Subject name, e.g. `Engineering Mathematics`.
  final String subjectName;

  /// Semester number, e.g. `3`.
  final String semester;

  /// GTU subject code, e.g. `3320301`.
  final String code;

  /// Course domain prefix (`''` diploma, `BE`, `ME`, ...).
  final String urlPrefix;

  /// Question-paper labels, `|` separated.
  final String paperLabels;

  final int bookCount;
  final int gujaratiCount;
  final bool hasSyllabus;
  final int paperCount;

  const CatalogSearchRecord({
    required this.branchSlug,
    required this.subjectName,
    required this.semester,
    required this.code,
    required this.urlPrefix,
    required this.paperLabels,
    required this.bookCount,
    required this.gujaratiCount,
    required this.hasSyllabus,
    required this.paperCount,
  });

  factory CatalogSearchRecord.fromMap(Map<String, dynamic> map) {
    return CatalogSearchRecord(
      branchSlug: (map['s'] as String? ?? '').trim(),
      subjectName: (map['n'] as String? ?? '').trim(),
      semester: (map['e'] as String? ?? '').trim(),
      code: (map['c'] as String? ?? '').trim(),
      urlPrefix: (map['p'] as String? ?? '').trim(),
      paperLabels: (map['k'] as String? ?? '').trim(),
      bookCount: (map['b'] as num?)?.toInt() ?? 0,
      gujaratiCount: (map['g'] as num?)?.toInt() ?? 0,
      hasSyllabus: (map['y'] as num?)?.toInt() == 1,
      paperCount: (map['q'] as num?)?.toInt() ?? 0,
    );
  }

  /// Total downloadable items across books, Gujarati books, papers and the
  /// syllabus.
  int get materialCount =>
      bookCount + gujaratiCount + paperCount + (hasSyllabus ? 1 : 0);

  /// Human readable branch name derived from the slug.
  String get branchName {
    if (branchSlug.isEmpty) return 'General';
    return branchSlug
        .split('-')
        .where((e) => e.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}

/// Which kinds of material a search result matched.
enum SearchScope {
  everything('All'),
  books('Books'),
  papers('Papers'),
  syllabus('Syllabus');

  const SearchScope(this.label);

  final String label;

  bool accepts(CatalogSearchRecord record) {
    switch (this) {
      case SearchScope.everything:
        return true;
      case SearchScope.books:
        return record.bookCount > 0 || record.gujaratiCount > 0;
      case SearchScope.papers:
        return record.paperCount > 0;
      case SearchScope.syllabus:
        return record.hasSyllabus;
    }
  }
}
