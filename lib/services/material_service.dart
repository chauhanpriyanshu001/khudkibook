import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/models/search_models.dart';
import 'package:khudkibook/models/subject_model.dart';
import 'package:khudkibook/services/catalog_store.dart';
import 'package:path/path.dart' as p;

/// Loads real study material links from khudkibook.in's central `main.json`.
///
/// `main.json` is keyed by the same branch slug used in `branches.json`
/// (`CatalogBranch.id`), so we can resolve every branch/semester combination
/// to actual book, paper and syllabus links without relying on Firestore
/// seeds.
///
/// The payload is ~12 MB, so it is never held in memory and never written to
/// `SharedPreferences`. It is downloaded to disk once, split into small
/// per-branch files by a background isolate, and read on demand.
class MaterialService {
  static const String defaultMainJsonUrl = 'https://khudkibook.in/main.json';
  static const String solutionApiBase =
      String.fromEnvironment('KHUDKIBOOK_API_BASE', defaultValue: 'https://khudkibook.in');
  static const String solutionCacheQuery = '?v=2';
  static const String bundledMainJsonAsset = 'assets/catalog/main.json';
  static const String bundledOverridesAsset = 'assets/catalog/overrides.json';
  static const Set<String> allowedHosts = <String>{
    'khudkibook.in',
    'www.khudkibook.in',
  };

  static final ValueNotifier<int> catalogRevision = ValueNotifier<int>(0);

  static bool isTrustedCatalogUrl(String url) {
    final Uri? uri = Uri.tryParse(url);
    return uri != null &&
        uri.isAbsolute &&
        uri.scheme == 'https' &&
        allowedHosts.contains(uri.host.toLowerCase()) &&
        uri.port == 443 &&
        uri.userInfo.isEmpty &&
        uri.path == '/main.json' &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
  }

  static String solutionDownloadUrl(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return url;

    String? path;
    final RegExpMatch? api =
        RegExp(r'^/api/ai/papers/([^/]+)/([^/]+)/pdf/?$').firstMatch(uri.path);
    if (api != null) {
      path = '/papers/${api.group(1)}/${api.group(2)}.pdf';
    } else if (RegExp(r'^/papers/.+\.pdf$').hasMatch(uri.path)) {
      path = uri.path;
    }
    if (path == null) return url;

    final String base = solutionApiBase.replaceFirst(RegExp(r'/+$'), '');
    return '$base$path$solutionCacheQuery';
  }

  static void invalidateAll() {
    catalogRevision.value++;
  }

  static Future<dynamic>? _catalogSync;

  static void trackCatalogSync(Future<dynamic> sync) {
    _catalogSync = sync;
    sync.whenComplete(() {
      if (identical(_catalogSync, sync)) _catalogSync = null;
    }).catchError((Object _) {});
  }

  static Future<void> waitForCatalogSync() async {
    final Future<dynamic>? sync = _catalogSync;
    if (sync == null) return;
    try {
      await sync;
    } catch (_) {}
  }

  final Dio _dio;
  final String baseUrl;
  final CatalogStore _store;

  /// Test/preloaded catalog. When set, nothing is downloaded.
  Map<String, List<Map<String, dynamic>>>? _seeded;

  /// In-memory catalog, used on platforms without a writable cache
  /// directory (web) and as a fallback.
  Map<String, List<Map<String, dynamic>>>? _memory;

  /// Recently read branches — avoids hitting the disk on every semester
  /// switch.
  final Map<String, List<Map<String, dynamic>>> _branchCache =
      <String, List<Map<String, dynamic>>>{};

  List<CatalogSearchRecord>? _searchRecords;
  Future<void>? _ready;
  int _seenRevision = catalogRevision.value;

  /// Download progress of the catalog (0..1). Exposed so the UI can show
  /// honest progress instead of an indefinite spinner.
  double downloadProgress = 0;
  bool isDownloading = false;

  MaterialService({
    this.baseUrl = defaultMainJsonUrl,
    CatalogStore? store,
    Dio? dio,
  })  : _store = store ?? CatalogStore(),
        _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: 20000,
              receiveTimeout: 180000,
              sendTimeout: 20000,
              headers: const <String, String>{'Accept': 'application/json'},
            ));

  /// Seeds the in-memory catalog from a raw JSON map (used by tests and
  /// preloaded bundles) instead of downloading it.
  @visibleForTesting
  void seedData(Map<String, dynamic> raw) {
    final map = <String, List<Map<String, dynamic>>>{};
    raw.forEach((k, v) {
      if (v is List) {
        map[k] =
            v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
      }
    });
    _seeded = map;
  }

  /// Makes sure the catalog is available, downloading and splitting it the
  /// first time it is needed.
  Future<void> ensureCatalog() {
    _applyCatalogRevision();
    final Future<void>? ready = _ready;
    if (ready != null) return ready;
    final Future<void> task = _ensureCatalog();
    _ready = task;
    task.then(
      (_) {},
      onError: (Object _) {
        if (identical(_ready, task)) _ready = null;
      },
    );
    return task;
  }

  Future<void> _ensureCatalog() async {
    await waitForCatalogSync();
    await _load();
  }

  void _applyCatalogRevision() {
    final int revision = catalogRevision.value;
    if (_seenRevision == revision) return;
    _seenRevision = revision;
    _ready = null;
    _memory = null;
    _searchRecords = null;
    _branchCache.clear();
  }

  /// True when the catalog is already split on disk and ready to read.
  Future<bool> isCatalogReady() async {
    if (_seeded != null) return true;
    if (_searchRecords != null) return true;
    if (_store.supportsFiles) return _store.hasIndex();
    return _memory != null;
  }

  Future<void> _load() async {
    if (_seeded != null) return;

    if (_store.supportsFiles) {
      if (await _store.hasIndex()) {
        _searchRecords = _recordsFrom(await _store.readSearchRecords());
        return;
      }
      try {
        await _downloadAndSplit();
        return;
      } catch (_) {
        if (await _loadBundled()) return;
        rethrow;
      }
    }

    try {
      await _downloadToMemory();
      return;
    } catch (_) {
      if (await _loadBundled()) return;
      rethrow;
    }
  }

  Future<Map<String, List<dynamic>>> _loadSolutionOverrides() async {
    try {
      final String raw = await rootBundle.loadString(bundledOverridesAsset);
      final Map<String, dynamic> decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (String key, dynamic value) => MapEntry<String, List<dynamic>>(
          key,
          value is List ? value : const <dynamic>[],
        ),
      );
    } catch (_) {
      return const <String, List<dynamic>>{};
    }
  }

  void _applySolutionOverrides(
    Map<String, List<dynamic>> overrides,
    Map<String, List<Map<String, dynamic>>> map,
  ) {
    if (overrides.isEmpty) return;
    map.forEach((String slug, List<Map<String, dynamic>> entries) {
      for (final Map<String, dynamic> entry in entries) {
        final List<dynamic>? solutions =
            overrides[catalogOverrideKey(slug, entry)] ??
            overrides[catalogSubjectOverrideKey(entry)];
        if (solutions != null) entry['solutions'] = solutions;
      }
    });
  }

  Future<bool> _loadBundled() async {
    try {
      final String raw = await rootBundle.loadString(bundledMainJsonAsset);
      final Map<String, dynamic> src = jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, List<Map<String, dynamic>>> map =
          <String, List<Map<String, dynamic>>>{};
      src.forEach((k, v) {
        if (v is List) {
          map[k] =
              v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
        }
      });
      if (map.isEmpty) return false;
      _applySolutionOverrides(await _loadSolutionOverrides(), map);
      _memory = map;
      _searchRecords = _recordsFromRaw(map);
      downloadProgress = 1;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _downloadAndSplit() async {
    final Directory root = await _store.rootDirectory();
    await _downloadAndSplitInto(root);
    await _reloadSearchRecords();
  }

  Future<void> _downloadAndSplitInto(Directory root) async {
    isDownloading = true;
    downloadProgress = 0;
    try {
      final Map<String, List<dynamic>> overrides =
          await _loadSolutionOverrides();
      final File raw = File(p.join(root.path, 'main.json'));
      await raw.parent.create(recursive: true);

      await _dio.download(
        baseUrl,
        raw.path,
        deleteOnError: true,
        options: Options(
          responseType: ResponseType.bytes,
          headers: const <String, String>{'Accept': 'application/json'},
        ),
        onReceiveProgress: (int received, int total) {
          if (total > 0) downloadProgress = received / total;
        },
      );
      downloadProgress = 1;

      await compute(
        buildCatalogIndex,
        CatalogIndexRequest(
          rawPath: raw.path,
          branchesDir: p.join(root.path, 'branches'),
          indexPath: p.join(root.path, 'index.json'),
          searchPath: p.join(root.path, 'search.json'),
          solutionOverrides: overrides,
        ),
      );
    } finally {
      isDownloading = false;
    }
  }

  Future<void> _reloadSearchRecords() async {
    _searchRecords = _recordsFrom(await _store.readSearchRecords());
  }

  Future<void> _downloadToMemory() async {
    isDownloading = true;
    downloadProgress = 0;
    try {
      final Response<Map<String, dynamic>> response =
          await _dio.get<Map<String, dynamic>>(
        baseUrl,
        options: Options(responseType: ResponseType.json),
      );
      final Map<String, dynamic> src =
          response.data ?? const <String, dynamic>{};
      final Map<String, List<Map<String, dynamic>>> map =
          <String, List<Map<String, dynamic>>>{};
      src.forEach((k, v) {
        if (v is List) {
          map[k] =
              v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
        }
      });
      _applySolutionOverrides(await _loadSolutionOverrides(), map);
      _memory = map;
      _searchRecords = _recordsFromRaw(map);
      downloadProgress = 1;
    } finally {
      isDownloading = false;
    }
  }

  List<CatalogSearchRecord> _recordsFrom(List<Map<String, dynamic>>? raw) {
    if (raw == null) return const <CatalogSearchRecord>[];
    return raw.map(CatalogSearchRecord.fromMap).toList(growable: false);
  }

  List<CatalogSearchRecord> _recordsFromRaw(
      Map<String, List<Map<String, dynamic>>> raw) {
    final List<CatalogSearchRecord> out = <CatalogSearchRecord>[];
    raw.forEach((String slug, List<Map<String, dynamic>> entries) {
      for (final Map<String, dynamic> entry in entries) {
        final String? sem = entry['sem'] as String?;
        if (sem == null) continue;
        final String digits = sem.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isEmpty) continue;
        final List<dynamic> papersRaw =
            (entry['bookPapers'] as List<dynamic>?) ?? const <dynamic>[];
        final List<String> labels = <String>[];
        for (int i = 1; i < papersRaw.length; i += 2) {
          final String label = papersRaw[i].toString().trim();
          if (label.isNotEmpty) labels.add(label);
        }
        out.add(CatalogSearchRecord(
          branchSlug: slug,
          subjectName: (entry['bookName'] as String? ?? '').trim(),
          semester: digits,
          code: (entry['bookCode'] as String? ?? '').trim(),
          urlPrefix: _prefixFor(entry['bookLink'] as String?, slug),
          paperLabels: labels.join('|'),
          bookCount:
              ((entry['booksLink'] as List<dynamic>?) ?? const <dynamic>[])
                  .length,
          gujaratiCount:
              ((entry['GujbooksLink'] as List<dynamic>?) ?? const <dynamic>[])
                  .length,
          hasSyllabus: _isUsable(entry['syllabus']),
          paperCount: papersRaw.length ~/ 2,
        ));
      }
    });
    return out;
  }

  /// Every subject in the catalog, for global search.
  Future<List<CatalogSearchRecord>> getSearchRecords() async {
    await ensureCatalog();
    return _searchRecords ?? const <CatalogSearchRecord>[];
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
    final entries = await _entriesFor(branchSlug);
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
    final entries = await _entriesFor(branchSlug);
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
    final entries = await _entriesFor(branchSlug);
    final semKey = 'sem$semester';
    final name = branchName ?? _slugToName(branchSlug);
    return entries
        .where((e) =>
            e['sem'] == semKey &&
            _matchesPrefix(e['bookLink'], urlPrefix, branchSlug, semKey))
        .expand((e) => _toMaterials(e, branchSlug, semester, name))
        .toList();
  }

  /// Returns every material across all branches/semesters.
  Future<List<BookMaterial>> getAllMaterials() async {
    await ensureCatalog();
    final Map<String, List<Map<String, dynamic>>>? source = _seeded ?? _memory;
    if (source != null) {
      final result = <BookMaterial>[];
      source.forEach((slug, entries) {
        for (final e in entries) {
          final sem = e['sem'] as String? ?? '';
          final semNumber = sem.replaceAll(RegExp(r'[^0-9]'), '');
          if (semNumber.isEmpty) continue;
          result.addAll(_toMaterials(e, slug, semNumber, slug));
        }
      });
      return result;
    }

    final List<String> branches = await _store.branches();
    final result = <BookMaterial>[];
    for (final String slug in branches) {
      final entries = await _entriesFor(slug);
      for (final e in entries) {
        final sem = e['sem'] as String? ?? '';
        final semNumber = sem.replaceAll(RegExp(r'[^0-9]'), '');
        if (semNumber.isEmpty) continue;
        result.addAll(_toMaterials(e, slug, semNumber, slug));
      }
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _entriesFor(String slug) async {
    _applyCatalogRevision();
    final seeded = _seeded;
    if (seeded != null) return seeded[slug] ?? const <Map<String, dynamic>>[];

    final cached = _branchCache[slug];
    if (cached != null) return cached;

    final memory = _memory;
    if (memory != null) {
      final entries = memory[slug] ?? const <Map<String, dynamic>>[];
      _rememberBranch(slug, entries);
      return entries;
    }

    final stored = await _store.readBranch(slug);
    if (stored == null) {
      // The catalog may have been refreshed since the last split.
      _ready = null;
      await ensureCatalog();
      final retry = await _store.readBranch(slug);
      final entries = retry ?? _memory?[slug] ?? const <Map<String, dynamic>>[];
      _rememberBranch(slug, entries);
      return entries;
    }
    _rememberBranch(slug, stored);
    return stored;
  }

  void _rememberBranch(String slug, List<Map<String, dynamic>> entries) {
    if (_branchCache.length >= 6) {
      _branchCache.remove(_branchCache.keys.first);
    }
    _branchCache[slug] = entries;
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
    return parts.length >= 2 && parts[0] == branchSlug && parts[1] == semKey;
  }

  /// The catalog points ~98% of its subjects at a single generic placeholder
  /// image (`bg.webp`). Downloading it for every cover is pure waste — the
  /// deterministic gradient cover is faster and far more recognisable, so the
  /// placeholder is dropped and only real artwork is kept.
  String _coverImage(Map<String, dynamic> e) {
    final String url = (e['bookImage'] as String? ?? '').trim();
    if (url.isEmpty) return '';
    final String lower = url.toLowerCase();
    if (lower.endsWith('bg.webp') || lower.endsWith('na.webp')) return '';
    return url;
  }

  Subject _toSubject(
    Map<String, dynamic> e,
    String branchSlug,
    String semester,
    String branchName,
  ) {
    final subjectName = (e['bookName'] as String? ?? 'Unknown Subject').trim();
    final image = _coverImage(e);
    final sl = branchSlug;
    final code = (e['bookCode'] as String? ?? '').trim();
    final credit = (e['bookCredit'] as String? ?? '').trim();

    final books = <SubjectItem>[];
    final bookUrls = _asStringList(e['booksLink']);
    final bookLabels = _asStringList(e['booksLinkLabels']);
    final int bookTotal = bookUrls.where(_isUsable).length;
    for (var i = 0; i < bookUrls.length; i++) {
      final String url = bookUrls[i];
      if (!_isUsable(url)) continue;
      books.add(SubjectItem(
        label: _bookLabelAt(bookLabels, i, books.length, bookTotal),
        url: url,
      ));
    }

    final gujaratiBooks = <SubjectItem>[];
    final gujUrls = _asStringList(e['GujbooksLink']);
    final gujLabels = _asStringList(e['GujbooksLinkLabels']);
    final int gujTotal = gujUrls.where(_isUsable).length;
    for (var i = 0; i < gujUrls.length; i++) {
      final String url = gujUrls[i];
      if (!_isUsable(url)) continue;
      gujaratiBooks.add(SubjectItem(
        label: _bookLabelAt(gujLabels, i, gujaratiBooks.length, gujTotal,
            gujarati: true),
        url: url,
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

    final solutions = <SubjectItem>[];
    final seenSolutions = <String>{};
    final solutionsRaw = _asStringList(e['solutions']);
    for (var i = 0; i + 1 < solutionsRaw.length; i += 2) {
      final url = solutionsRaw[i];
      final label = solutionsRaw[i + 1].trim();
      if (!_isUsable(url)) continue;
      final String key = solutionDownloadUrl(url);
      if (!seenSolutions.add(key)) continue;
      solutions.add(SubjectItem(
        label: label.isEmpty ? 'Solved Paper' : label,
        url: url,
      ));
    }

    SubjectItem? syllabus;
    final syllabusRaw = e['syllabus'];
    if (_isUsable(syllabusRaw)) {
      syllabus = SubjectItem(label: 'Syllabus', url: syllabusRaw.toString());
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
      solutions: solutions,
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
    final image = _coverImage(e);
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
    final readable =
        slug.replaceAll('-', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (readable.isEmpty) return 'Study Material';
    return readable
        .split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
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

  /// Book labels are stored in a parallel array, aligned with the unfiltered
  /// URL array. Label fallback for catalogs saved before `booksLinkLabels` existed.
  /// The last usable item is the complete textbook; earlier ones are units.
  String _bookLabelAt(
    List<String> labels,
    int labelIndex,
    int position,
    int total, {
    bool gujarati = false,
  }) {
    final String suffix = gujarati ? ' (Gujarati Medium)' : '';
    if (labelIndex < labels.length && labels[labelIndex].trim().isNotEmpty) {
      return labels[labelIndex].trim();
    }
    if (total <= 1 || position == total - 1) {
      return gujarati
          ? 'Full-Book (Gujarati Medium)'
          : 'Full-Book (Complete Textbook)';
    }
    return 'Unit-${position + 1}$suffix';
  }

  /// Forces a refresh of the catalog by clearing caches and reloading.
  /// Useful after updating [site_db.json]/main.json in the web repo.
  Future<void> refreshCatalog({bool forceNetwork = false}) async {
    _ready = null;
    _memory = null;
    _searchRecords = null;
    _branchCache.clear();
    if (!forceNetwork) {
      await ensureCatalog();
      return;
    }
    final Future<void> task = _forceNetworkLoad();
    _ready = task;
    task.then(
      (_) {},
      onError: (Object _) {
        if (identical(_ready, task)) _ready = null;
      },
    );
    await task;
    invalidateAll();
    _seenRevision = catalogRevision.value;
  }

  Future<void> _forceNetworkLoad() async {
    final Directory root = await _store.rootDirectory();
    final Directory staging = Directory(p.join(root.path, 'staging'));
    if (await staging.exists()) await staging.delete(recursive: true);
    await staging.create(recursive: true);
    try {
      await _downloadAndSplitInto(staging);
      await _replaceCatalogFiles(staging, root);
      await _reloadSearchRecords();
      return;
    } catch (_) {
      await _reloadSearchRecords();
      if (_searchRecords != null && _searchRecords!.isNotEmpty) return;
      await _downloadToMemory();
    } finally {
      if (await staging.exists()) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<void> _replaceCatalogFiles(Directory staging, Directory root) async {
    const List<String> names = <String>[
      'main.json',
      'index.json',
      'search.json',
      'branches',
    ];
    final Directory backup = Directory(p.join(root.path, 'backup'));
    if (await backup.exists()) await backup.delete(recursive: true);
    await backup.create(recursive: true);
    final List<String> moved = <String>[];
    final List<String> installed = <String>[];
    try {
      for (final String name in names) {
        final FileSystemEntity? old = await _entityAt(p.join(root.path, name));
        if (old == null) continue;
        await old.rename(p.join(backup.path, name));
        moved.add(name);
      }
      for (final String name in names) {
        final FileSystemEntity? fresh =
            await _entityAt(p.join(staging.path, name));
        if (fresh == null) continue;
        await fresh.rename(p.join(root.path, name));
        installed.add(name);
      }
    } catch (_) {
      for (final String name in installed) {
        await _deleteEntity(p.join(root.path, name));
      }
      for (final String name in moved.reversed) {
        final FileSystemEntity? old = await _entityAt(p.join(backup.path, name));
        if (old == null) continue;
        await old.rename(p.join(root.path, name));
      }
      rethrow;
    } finally {
      if (await backup.exists()) {
        try {
          await backup.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<FileSystemEntity?> _entityAt(String path) async {
    final FileSystemEntityType type = await FileSystemEntity.type(path);
    switch (type) {
      case FileSystemEntityType.file:
        return File(path);
      case FileSystemEntityType.directory:
        return Directory(path);
      case FileSystemEntityType.link:
        return Link(path);
      default:
        return null;
    }
  }

  Future<void> _deleteEntity(String path) async {
    final FileSystemEntity? entity = await _entityAt(path);
    if (entity == null) return;
    try {
      await entity.delete(recursive: true);
    } catch (_) {}
  }

  /// Syncs catalog from the web repo's published main.json by downloading
  /// and splitting it, ignoring bundled cache. Call this after regenerating
  /// main.json in the web repo and deploying/publishing it.
  Future<void> syncFromWeb() async {
    await refreshCatalog(forceNetwork: true);
  }
}

String _prefixFor(String? bookLink, String slug) {
  final String raw = (bookLink ?? '').trim();
  if (!raw.startsWith('/')) return '';
  final List<String> parts =
      raw.split('/').where((e) => e.isNotEmpty).toList(growable: false);
  if (parts.length >= 3 && parts[0] != slug) return parts[0];
  return '';
}

/// Small helper so the isolate can reuse the same JSON decoding path.
String decodeJsonString(String source) => jsonDecode(source) as String;
