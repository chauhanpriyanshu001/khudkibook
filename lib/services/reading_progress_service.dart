import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One "continue reading" entry.
class ReadingProgress {
  final String id;
  final String title;
  final String filePath;
  final int page;
  final int totalPages;
  final DateTime updatedAt;

  const ReadingProgress({
    required this.id,
    required this.title,
    required this.filePath,
    required this.page,
    required this.totalPages,
    required this.updatedAt,
  });

  double get fraction =>
      totalPages <= 0 ? 0 : (page / totalPages).clamp(0.0, 1.0);

  int get percent => (fraction * 100).round();

  bool get isFinished => totalPages > 0 && page >= totalPages;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'title': title,
        'filePath': filePath,
        'page': page,
        'totalPages': totalPages,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ReadingProgress.fromMap(Map<String, dynamic> map) => ReadingProgress(
        id: (map['id'] ?? '') as String,
        title: (map['title'] ?? '') as String,
        filePath: (map['filePath'] ?? '') as String,
        page: (map['page'] ?? 1) as int,
        totalPages: (map['totalPages'] ?? 0) as int,
        updatedAt:
            DateTime.tryParse((map['updatedAt'] ?? '') as String) ??
                DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// Remembers where the reader left off in every downloaded PDF.
///
/// This is what powers the personalised "Pick up where you left off" card on
/// the home screen — recognition over recall, and zero effort to resume.
class ReadingProgressService {
  static const String _key = 'khudkibook_reading_progress';
  static const int _maxEntries = 40;

  static final ReadingProgressService _instance =
      ReadingProgressService._internal();
  factory ReadingProgressService() => _instance;
  ReadingProgressService._internal();

  Future<List<ReadingProgress>> all() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <ReadingProgress>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <ReadingProgress>[];
      final items = decoded
          .whereType<Map<String, dynamic>>()
          .map(ReadingProgress.fromMap)
          .toList();
      items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return items;
    } catch (_) {
      return <ReadingProgress>[];
    }
  }

  /// Most recent items that are not finished yet.
  Future<List<ReadingProgress>> recent({int limit = 6}) async {
    final items = await all();
    final open = items.where((e) => !e.isFinished).toList();
    return open.length > limit ? open.sublist(0, limit) : open;
  }

  Future<ReadingProgress?> forPath(String filePath) async {
    final items = await all();
    for (final item in items) {
      if (item.filePath == filePath) return item;
    }
    return null;
  }

  Future<void> save({
    required String title,
    required String filePath,
    required int page,
    required int totalPages,
  }) async {
    if (filePath.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final items = await all();
    items.removeWhere((e) => e.filePath == filePath);
    items.insert(
      0,
      ReadingProgress(
        id: filePath,
        title: title,
        filePath: filePath,
        page: page,
        totalPages: totalPages,
        updatedAt: DateTime.now(),
      ),
    );
    final trimmed =
        items.length > _maxEntries ? items.sublist(0, _maxEntries) : items;
    await prefs.setString(
      _key,
      jsonEncode(trimmed.map((e) => e.toMap()).toList()),
    );
  }

  Future<void> remove(String filePath) async {
    final prefs = await SharedPreferences.getInstance();
    final items = await all()
      ..removeWhere((e) => e.filePath == filePath);
    await prefs.setString(
      _key,
      jsonEncode(items.map((e) => e.toMap()).toList()),
    );
  }
}
