import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A saved (pinned) subject shown in the "Saved" rail on Home.
class SavedSubject {
  final String id;
  final String name;
  final String code;
  final String semester;
  final String branchName;
  final String imageUrl;

  const SavedSubject({
    required this.id,
    required this.name,
    required this.code,
    required this.semester,
    required this.branchName,
    required this.imageUrl,
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'name': name,
        'code': code,
        'semester': semester,
        'branchName': branchName,
        'imageUrl': imageUrl,
      };

  factory SavedSubject.fromMap(Map<String, dynamic> map) => SavedSubject(
        id: (map['id'] ?? '') as String,
        name: (map['name'] ?? '') as String,
        code: (map['code'] ?? '') as String,
        semester: (map['semester'] ?? '') as String,
        branchName: (map['branchName'] ?? '') as String,
        imageUrl: (map['imageUrl'] ?? '') as String,
      );
}

/// App-wide personalisation state.
///
/// Replaces the mutable top-level globals (`globalBranch`, `globalSemester`,
/// `globalBranchSlug`) with something observable and persisted, so the UI can
/// react to changes instead of being rebuilt by hand.
class AppState extends ChangeNotifier {
  static const String _savedKey = 'khudkibook_saved_subjects';
  static const String _semesterKey = 'khudkibook_active_semester';
  static const String _searchesKey = 'khudkibook_recent_searches';
  static const String _rewardViewsKey = 'khudkibook_reward_view_credits';
  static const int rewardViewsPerAd = 3;

  String _displayName = '';
  String _branch = '';
  String _branchSlug = '';
  String _semester = '';
  String _urlPrefix = '';
  int _rewardViewsRemaining = 0;

  List<SavedSubject> _saved = <SavedSubject>[];
  List<String> _recentSearches = <String>[];
  bool _ready = false;

  String get displayName => _displayName;
  String get branch => _branch;
  String get branchSlug => _branchSlug;
  String get semester => _semester;
  String get urlPrefix => _urlPrefix;
  int get rewardViewsRemaining => _rewardViewsRemaining;
  List<SavedSubject> get saved => List.unmodifiable(_saved);
  List<String> get recentSearches => List.unmodifiable(_recentSearches);
  bool get ready => _ready;

  /// First name only — friendlier in a greeting.
  ///
  /// Empty when the profile has no name yet, so the greeting can drop the
  /// name instead of greeting a stranger as "there".
  String get firstName {
    if (_displayName.trim().isEmpty) return '';
    return _displayName.trim().split(RegExp(r'\s+')).first;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _semester = prefs.getString(_semesterKey) ?? _semester;
    _recentSearches = prefs.getStringList(_searchesKey) ?? <String>[];
    _rewardViewsRemaining = prefs.getInt(_rewardViewsKey) ?? 0;
    final raw = prefs.getString(_savedKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _saved = decoded
              .whereType<Map<String, dynamic>>()
              .map(SavedSubject.fromMap)
              .toList();
        }
      } catch (_) {
        _saved = <SavedSubject>[];
      }
    }
    _ready = true;
    notifyListeners();
  }

  void hydrateProfile({
    String? displayName,
    String? branch,
    String? branchSlug,
    String? semester,
    String? urlPrefix,
  }) {
    var changed = false;
    if (displayName != null && displayName != _displayName) {
      _displayName = displayName;
      changed = true;
    }
    if (branch != null && branch.isNotEmpty && branch != _branch) {
      _branch = branch;
      changed = true;
    }
    if (branchSlug != null && branchSlug.isNotEmpty && branchSlug != _branchSlug) {
      _branchSlug = branchSlug;
      changed = true;
    }
    if (semester != null && semester.isNotEmpty && semester != _semester) {
      _semester = semester;
      changed = true;
    }
    if (urlPrefix != null && urlPrefix != _urlPrefix) {
      _urlPrefix = urlPrefix;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> grantRewardViews([int count = rewardViewsPerAd]) async {
    if (count <= 0) return;
    _rewardViewsRemaining += count;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_rewardViewsKey, _rewardViewsRemaining);
    } catch (_) {
      debugPrint('Could not save reward unlocks');
    }
  }

  Future<bool> consumeRewardView() async {
    if (_rewardViewsRemaining <= 0) return false;
    _rewardViewsRemaining--;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_rewardViewsKey, _rewardViewsRemaining);
    } catch (_) {
      debugPrint('Could not save reward unlocks');
    }
    return true;
  }

  Future<void> setSemester(String semester) async {
    if (semester.isEmpty || semester == _semester) return;
    _semester = semester;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_semesterKey, semester);
  }

  bool isSaved(String subjectId) => _saved.any((s) => s.id == subjectId);

  Future<bool> toggleSaved(SavedSubject subject) async {
    final existed = isSaved(subject.id);
    if (existed) {
      _saved.removeWhere((s) => s.id == subject.id);
    } else {
      _saved.insert(0, subject);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _savedKey,
      jsonEncode(_saved.map((s) => s.toMap()).toList()),
    );
    return !existed;
  }

  Future<void> rememberSearch(String term) async {
    final value = term.trim();
    if (value.length < 2) return;
    _recentSearches.removeWhere((e) => e.toLowerCase() == value.toLowerCase());
    _recentSearches.insert(0, value);
    if (_recentSearches.length > 8) {
      _recentSearches = _recentSearches.sublist(0, 8);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_searchesKey, _recentSearches);
  }

  Future<void> clearSearches() async {
    _recentSearches = <String>[];
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_searchesKey);
  }
}
