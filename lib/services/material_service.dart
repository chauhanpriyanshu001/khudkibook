import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loads real study material links from khudkibook.in's central `main.json`.
///
/// `main.json` is keyed by the same branch slug used in `branches.json`
/// (`CatalogBranch.id`), so we can resolve every branch/semester combination
/// to actual book, paper and syllabus links without relying on Firestore
/// seeds. Results are cached in memory and on disk.
class MaterialService {
  static const String defaultMainJsonUrl = 'https://khudkibook.in/main.json';
  static const String _cacheKey = 'khudkibook_main_json';

  final Dio _dio = Dio();
  final String baseUrl;
  Map<String, List<Map<String, dynamic>>>? _cached;

  MaterialService({this.baseUrl = defaultMainJsonUrl});

  /// Seeds the in-memory catalog from a raw JSON map (used by tests and
  /// preloaded bundles) instead of downloading it.
  @visibleForTesting
  void seedData(Map<String, dynamic> raw) {
    final map = <String, List<Map<String, dynamic>>>{};
    raw.forEach((k, v) {
      if (v is List) {
        map[k] = v
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
    });
    _cached = map;
  }

  Future<Map<String, List<Map<String, dynamic>>>> loadAll() async {
    final inMemory = _cached;
    if (inMemory != null) return inMemory;

    final fromPrefs = await _loadFromPrefs();
    if (fromPrefs != null) {
      _cached = fromPrefs;
      return fromPrefs;
    }

    final fromNetwork = await _loadFromNetwork();
    _cached = fromNetwork;
    await _saveToPrefs(fromNetwork);
    return fromNetwork;
  }

  /// Returns the subjects for a specific branch slug and semester as a list
  /// of grouped subjects - each holding its own books, papers and syllabus,
  /// matching the web semester page -> subject page flow.
  ///
  /// [urlPrefix] is the selected course domain's page prefix from the catalog
  /// (empty for the diploma site, 'BE' for the degree site, 'ME' for
  /// post-graduation). It filters `main.json`, which stores every domain's
  /// subjects under the same branch slug, down to only the subjects the
  /// website actually publishes for that branch + semester - so the count
  /// matches the site exactly.
  Future<List<Subject>> getSubjects({
    required String branchSlug,
    required String semester,
    String? branchName,
    String urlPrefix = '',
  }) async {
    final all = await loadAll();
    final entries = all[branchSlug] ?? const [];
    final semKey = 'sem$semester';
    final name = branchName ?? _slugToName(branchSlug);
    return entries
        .where((e) =>
            e['sem'] == semKey &&
            _matchesPrefix(e['bookLink'], urlPrefix, branchSlug, semKey))
        .map((e) => _toSubject(e, branchSlug, semester, name))
        .toList();
  }

  /// Returns the semester numbers (as strings, e.g. '1', '2' ... '8') that have
  /// at least one subject for the given branch slug in the selected domain.
  Future<List<String>> getAvailableSemesters(
    String branchSlug, {
    String urlPrefix = '',
  }) async {
    final all = await loadAll();
    final entries = all[branchSlug] ?? const [];
    final sems = <String>{};
    for (final e in entries) {
      final sem = e['sem'] as String? ?? '';
      final digits = sem.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isEmpty) continue;
      if (!_matchesPrefix(e['bookLink'], urlPrefix, branchSlug, sem)) {
        continue;
      }
      sems.add(digits);
    }
    final list = sems.toList();
    list.sort((a, b) => int.parse(a).compareTo(int.parse(b)));
    return list;
  }

  /// Returns materials for a specific branch slug and semester
  /// (semester is a plain number string, e.g. '1').
  Future<List<BookMaterial>> getMaterials({
    required String branchSlug,
    required String semester,
    String? branchName,
    String urlPrefix = '',
  }) async {
    final all = await loadAll();
    final entries = all[branchSlug] ?? const [];
    final semKey = 'sem$semester';
    final name = branchName ?? _slugToName(branchSlug);
    return entries
        .where((e) =>
            e['sem'] == semKey &&
            _matchesPrefix(e['bookLink'], urlPrefix, branchSlug, semKey))
        .expand((e) => _toMaterials(e, branchSlug, semester, name))
        .toList();
  }

  /// Returns every material across all branches/semesters (for search).
  Future<List<BookMaterial>> getAllMaterials() async {
    final all = await loadAll();
    final result = <BookMaterial>[];
    all.forEach((slug, entries) {
      for (final e in entries) {
        final sem = e['sem'] as String? ?? '';
        final semNumber = sem.replaceAll(RegExp(r'[^0-9]'), '');
        if (semNumber.isEmpty) continue;
        // Search is global by design; keep all domains (diploma / BE / ME).
        result.addAll(_toMaterials(e, slug, semNumber, _slugToName(slug)));
      }
    });
    return result;
  }

  /// True when this catalog entry belongs to the requested web page prefix,
  /// e.g. `/civil/sem1/...` for the diploma site, `/BE/civil/sem1/...` for
  /// the degree (BE) site. `main.json` stores every domain under one branch
  /// slug, so the prefix is what isolates the user's chosen course.
  bool _matchesPrefix(
    Object? bookLink,
    String urlPrefix,
    String branchSlug,
    String semKey,
  ) {
    final raw = bookLink?.toString() ?? '';
    if (raw.isEmpty || raw == '#' || raw == '/') return false;
    final trimmed = raw.trim();
    if (!trimmed.startsWith('/')) return false;
    final parts = trimmed.split('/').where((p) => p.isNotEmpty).toList();
    if (urlPrefix.isNotEmpty) {
      return parts.length >= 3 &&
          parts[0] == urlPrefix &&
          parts[1] == branchSlug &&
          parts[2] == semKey;
    }
    return parts.length >= 2 &&
        parts[0] == branchSlug &&
        parts[1] == semKey;
  }

  Subject _toSubject(
    Map<String, dynamic> e,
    String branchSlug,
    String semester,
    String branchName,
  ) {
    final subjectName = (e['bookName'] as String? ?? 'Unknown Subject').trim();
    final image = e['bookImage'] as String? ?? '';
    final sl = branchSlug;
    final code = (e['bookCode'] as String? ?? '').trim();
    final credit = (e['bookCredit'] as String? ?? '').trim();

    final books = <SubjectItem>[];
    final bookUrls =
        _asStringList(e['booksLink']).where(_isUsable).toList();
    for (var i = 0; i < bookUrls.length; i++) {
      books.add(SubjectItem(
        label: i == 0 ? 'Full-Book (Complete Textbook)' : 'Book ${i + 1}',
        url: bookUrls[i],
      ));
    }

    final gujaratiBooks = <SubjectItem>[];
    final gujUrls =
        _asStringList(e['GujbooksLink']).where(_isUsable).toList();
    for (var i = 0; i < gujUrls.length; i++) {
      gujaratiBooks.add(SubjectItem(
        label: 'Gujarati Book ${i + 1}',
        url: gujUrls[i],
      ));
    }

    final papers = <SubjectItem>[];
    final papersRaw = _asStringList(e['bookPapers']);
    for (var i = 0; i + 1 < papersRaw.length; i += 2) {
      final url = papersRaw[i];
      final label = papersRaw[i + 1].trim();
      if (!_isUsable(url)) continue;
      papers.add(SubjectItem(
        label: label.isEmpty ? 'Previous Year Question Paper' : label,
        url: url,
      ));
    }

    SubjectItem? syllabus;
    final syllabusRaw = e['syllabus'];
    if (_isUsable(syllabusRaw)) {
      syllabus = SubjectItem(label: 'GTU Syllabus', url: syllabusRaw.toString());
    }

    return Subject(
      branchSlug: sl,
      branchName: branchName,
      id: '${sl}_${semester}_$subjectName',
      semester: semester,
      name: subjectName,
      code: code,
      credit: credit,
      imageUrl: image,
      books: books,
      gujaratiBooks: gujaratiBooks,
      papers: papers,
      syllabus: syllabus,
    );
  }

  List<BookMaterial> _toMaterials(
    Map<String, dynamic> e,
    String branchSlug,
    String semester,
    String branchName,
  ) {
    final subject = (e['bookName'] as String? ?? 'Unknown Subject').trim();
    final image = e['bookImage'] as String? ?? '';
    final result = <BookMaterial>[];

    final books = _asStringList(e['booksLink']);
    for (var i = 0; i < books.length; i++) {
      final url = books[i];
      if (url.isEmpty || url == '#' || url.startsWith('/')) continue;
      result.add(BookMaterial(
        id: '${branchSlug}_${semester}_${subject}_book_$i',
        name: subject,
        branch: branchName,
        semester: semester,
        subject: subject,
        type: 'book',
        downloadUrl: url,
        viewUrl: url,
        imageUrl: image,
        size: '',
      ));
    }

    if (_isUsable(e['syllabus'])) {
      final url = e['syllabus'] as String;
      result.add(BookMaterial(
        id: '${branchSlug}_${semester}_${subject}_syllabus',
        name: '$subject - Syllabus',
        branch: branchName,
        semester: semester,
        subject: subject,
        type: 'syllabus',
        downloadUrl: url,
        viewUrl: url,
        imageUrl: image,
        size: '',
      ));
    }

    final papers = _asStringList(e['bookPapers']);
    for (var i = 0; i + 1 < papers.length; i += 2) {
      final url = papers[i];
      final label = papers[i + 1];
      if (!_isUsable(url)) continue;
      result.add(BookMaterial(
        id: '${branchSlug}_${semester}_${subject}_paper_$i',
        name: label.isNotEmpty ? '$subject - $label' : '$subject - Paper',
        branch: branchName,
        semester: semester,
        subject: subject,
        type: 'paper',
        downloadUrl: url,
        viewUrl: url,
        imageUrl: image,
        size: '',
      ));
    }

    return result;
  }

  String _slugToName(String slug) {
    final readable = slug
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return readable.isEmpty ? 'Study Material' : readable;
  }

  bool _isUsable(Object? value) {
    if (value == null) return false;
    final s = value.toString();
    return s.isNotEmpty && s != '#' && !s.startsWith('/');
  }

  List<String> _asStringList(Object? value) {
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    final s = value?.toString() ?? '';
    return s.isEmpty ? const [] : [s];
  }

  Future<Map<String, List<Map<String, dynamic>>>?> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final map = <String, List<Map<String, dynamic>>>{};
      json.forEach((k, v) {
        map[k] = (v as List)
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
      });
      return map;
    } catch (e) {
      debugPrint('MaterialService: failed to read cache: $e');
      return null;
    }
  }

  Future<void> _saveToPrefs(Map<String, List<Map<String, dynamic>>> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(data));
    } catch (e) {
      debugPrint('MaterialService: failed to write cache: $e');
    }
  }

  Future<Map<String, List<Map<String, dynamic>>>> _loadFromNetwork() async {
    final response = await _dio.get<Map<String, dynamic>>(
      baseUrl,
      options: Options(
        responseType: ResponseType.json,
        headers: const {'Accept': 'application/json'},
      ),
    );
    final src = response.data ?? const <String, dynamic>{};
    final map = <String, List<Map<String, dynamic>>>{};
    src.forEach((k, v) {
      if (v is List) {
        map[k] = v
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
    });
    return map;
  }
}
