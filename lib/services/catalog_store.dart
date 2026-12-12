import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A list of raw catalog entries (one branch's subjects).
typedef CatalogEntries = List<Map<String, dynamic>>;

/// File-backed cache for khudkibook.in's `main.json`.
///
/// `main.json` is ~12 MB and contains every branch, every semester and every
/// subject of the whole university. The previous implementation downloaded it
/// into a `SharedPreferences` string — a 12 MB XML blob rewritten on every
/// cold start, which is one of the worst things you can do to an Android
/// device.
///
/// This store keeps the payload on disk and splits it into small, lazily
/// readable pieces:
///
/// ```
/// khudkibook_catalog/
///   main.json          raw download (never parsed on the UI thread)
///   index.json         { version, branches: [...], generatedAt }
///   branches/<slug>.json   entries for one branch only (~40 KB)
///   search.json        compact, subject-level search records
/// ```
///
/// The heavy split happens once, inside a background isolate, so the UI never
/// blocks and the app never holds the whole catalog in memory.
class CatalogStore {
  CatalogStore({Directory? root}) : _rootOverride = root;

  final Directory? _rootOverride;

  static const String _folderName = 'khudkibook_catalog';
  static const String _branchesFolder = 'branches';

  /// Bumped whenever the on-disk layout changes so stale caches are ignored.
  static const int formatVersion = 9;

  Directory? _root;

  bool get supportsFiles => !kIsWeb;

  Future<Directory> _rootDir() async {
    final Directory? override = _rootOverride;
    if (override != null) {
      if (!await override.exists()) {
        await override.create(recursive: true);
      }
      return override;
    }
    final Directory? cached = _root;
    if (cached != null) return cached;
    final Directory base = await getApplicationSupportDirectory();
    final Directory root = Directory(p.join(base.path, _folderName));
    if (!await root.exists()) await root.create(recursive: true);
    _root = root;
    return root;
  }

  /// The directory that holds every cached artifact.
  Future<Directory> rootDirectory() => _rootDir();

  Future<File> rawFile() async {
    final Directory root = await _rootDir();
    return File(p.join(root.path, 'main.json'));
  }

  Future<File> indexFile() async {
    final Directory root = await _rootDir();
    return File(p.join(root.path, 'index.json'));
  }

  Future<File> searchFile() async {
    final Directory root = await _rootDir();
    return File(p.join(root.path, 'search.json'));
  }

  Future<File> branchFile(String slug) async {
    final Directory root = await _rootDir();
    return File(p.join(root.path, _branchesFolder, '$slug.json'));
  }

  /// True when a usable split catalog already exists on disk.
  Future<bool> hasIndex() async {
    if (!supportsFiles) return false;
    try {
      final File index = await indexFile();
      if (!await index.exists()) return false;
      final Map<String, dynamic> data =
          jsonDecode(await index.readAsString()) as Map<String, dynamic>;
      if (data['version'] != formatVersion) return false;
      final List<dynamic> branches = (data['branches'] as List<dynamic>?) ?? [];
      if (branches.isEmpty) return false;
      for (final dynamic branch in branches) {
        final File probe = await branchFile(branch.toString());
        if (!await probe.exists()) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Branch slugs present in the cached catalog.
  Future<List<String>> branches() async {
    try {
      final File index = await indexFile();
      if (!await index.exists()) return const <String>[];
      final Map<String, dynamic> data =
          jsonDecode(await index.readAsString()) as Map<String, dynamic>;
      return ((data['branches'] as List<dynamic>?) ?? const <dynamic>[])
          .map((e) => e.toString())
          .toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  /// Reads the entries of a single branch. Small and fast.
  Future<CatalogEntries?> readBranch(String slug) async {
    if (!supportsFiles) return null;
    try {
      final File file = await branchFile(slug);
      if (!await file.exists()) return null;
      final List<dynamic> decoded = jsonDecode(await file.readAsString())
          as List<dynamic>;
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
    } catch (_) {
      return null;
    }
  }

  /// Reads the compact subject-level search records.
  Future<CatalogEntries?> readSearchRecords() async {
    if (!supportsFiles) return null;
    try {
      final File file = await searchFile();
      if (!await file.exists()) return null;
      final List<dynamic> decoded = jsonDecode(await file.readAsString())
          as List<dynamic>;
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
    } catch (_) {
      return null;
    }
  }

  /// Removes every cached artifact (used when the format changes or the
  /// download is corrupted).
  Future<void> clear() async {
    try {
      final Directory root = await _rootDir();
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
      _root = null;
    } catch (_) {
      // Nothing to clean up.
    }
  }
}

/// Request payload for the isolate that splits the catalog.
class CatalogIndexRequest {
  final String rawPath;
  final String branchesDir;
  final String indexPath;
  final String searchPath;
  final Map<String, List<dynamic>> solutionOverrides;

  const CatalogIndexRequest({
    required this.rawPath,
    required this.branchesDir,
    required this.indexPath,
    required this.searchPath,
    required this.solutionOverrides,
  });
}

/// Summary returned by the isolate once the split is done.
class CatalogIndexResult {
  final int branchCount;
  final int subjectCount;

  const CatalogIndexResult({
    required this.branchCount,
    required this.subjectCount,
  });
}

String catalogOverrideKey(String slug, Map<String, dynamic> entry) {
  final String link = (entry['bookLink'] as String? ?? '').trim();
  if (link.isNotEmpty) return link;
  return '$slug|${entry['bookCode'] ?? ''}|${entry['sem'] ?? ''}|${entry['bookName'] ?? ''}';
}

String catalogSubjectOverrideKey(Map<String, dynamic> entry) =>
    '${entry['bookCode'] ?? ''}|${entry['sem'] ?? ''}|${entry['bookName'] ?? ''}';

/// Splits the downloaded catalog into per-branch files plus a compact search
/// index. Runs in a background isolate so the 12 MB decode never touches the
/// UI thread.
Future<CatalogIndexResult> buildCatalogIndex(CatalogIndexRequest request) async {
  final File raw = File(request.rawPath);
  final String source = await raw.readAsString();
  final Map<String, dynamic> decoded = jsonDecode(source) as Map<String, dynamic>;

  final Directory branchesDir = Directory(request.branchesDir);
  if (!await branchesDir.exists()) {
    await branchesDir.create(recursive: true);
  }

  final List<String> branches = <String>[];
  final List<Map<String, dynamic>> search = <Map<String, dynamic>>[];
  int subjectCount = 0;

  decoded.forEach((String slug, dynamic value) {
    if (value is! List) return;
    final List<Map<String, dynamic>> entries = value
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => e.cast<String, dynamic>())
        .toList();

    branches.add(slug);
    subjectCount += entries.length;

    for (final Map<String, dynamic> entry in entries) {
      final List<dynamic>? override =
          request.solutionOverrides[catalogOverrideKey(slug, entry)] ??
          request.solutionOverrides[catalogSubjectOverrideKey(entry)];
      if (override != null) entry['solutions'] = override;

      final String? sem = entry['sem'] as String?;
      if (sem == null) continue;
      final String digits = sem.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isEmpty) continue;

      final String? bookLink = entry['bookLink'] as String?;
      final String prefix = _prefixFor(bookLink, slug);

      final List<dynamic> papersRaw =
          (entry['bookPapers'] as List<dynamic>?) ?? const <dynamic>[];
      final List<String> labels = <String>[];
      for (int i = 1; i < papersRaw.length; i += 2) {
        final String label = papersRaw[i].toString().trim();
        if (label.isNotEmpty) labels.add(label);
      }

      final List<dynamic> books =
          (entry['booksLink'] as List<dynamic>?) ?? const <dynamic>[];
      final List<dynamic> guj =
          (entry['GujbooksLink'] as List<dynamic>?) ?? const <dynamic>[];

      search.add(<String, dynamic>{
        's': slug,
        'n': (entry['bookName'] as String? ?? '').trim(),
        'e': digits,
        'c': (entry['bookCode'] as String? ?? '').trim(),
        'p': prefix,
        'k': labels.join('|'),
        'b': books.length,
        'g': guj.length,
        'y': (entry['syllabus'] != null &&
                (entry['syllabus'] as String).trim().isNotEmpty &&
                (entry['syllabus'] as String).trim() != '#')
            ? 1
            : 0,
        'q': (papersRaw.length ~/ 2),
      });
    }
  });

  // Write the branch files first — they are the hot path.
  for (final String slug in branches) {
    final List<dynamic> value = (decoded[slug] as List<dynamic>);
    final File out = File(p.join(branchesDir.path, '$slug.json'));
    await out.writeAsString(jsonEncode(value), flush: true);
  }

  await File(request.searchPath)
      .writeAsString(jsonEncode(search), flush: true);
  await File(request.indexPath).writeAsString(
    jsonEncode(<String, dynamic>{
      'version': CatalogStore.formatVersion,
      'generatedAt': DateTime.now().toIso8601String(),
      'branches': branches,
      'subjects': subjectCount,
    }),
    flush: true,
  );

  return CatalogIndexResult(
    branchCount: branches.length,
    subjectCount: subjectCount,
  );
}

String _prefixFor(String? bookLink, String slug) {
  final String raw = (bookLink ?? '').trim();
  if (!raw.startsWith('/')) return '';
  final List<String> parts =
      raw.split('/').where((e) => e.isNotEmpty).toList(growable: false);
  if (parts.length >= 3 && parts[0] != slug) return parts[0];
  return '';
}
