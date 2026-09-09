import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:khudkibook/models/catalog_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CatalogService {
  static const String defaultBranchesUrl = 'https://khudkibook.in/data/branches.json';
  static const String _cacheKey = 'khudkibook_catalog';

  final Dio _dio = Dio();
  final String baseUrl;
  UniversityCatalog? _cached;

  CatalogService({this.baseUrl = defaultBranchesUrl});

  Future<UniversityCatalog> loadCatalog() async {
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

  Future<UniversityCatalog?> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return UniversityCatalog.fromJson(json);
    } catch (e) {
      debugPrint('CatalogService: failed to read cache: $e');
      return null;
    }
  }

  Future<void> _saveToPrefs(UniversityCatalog catalog) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(_toJson(catalog)));
    } catch (e) {
      debugPrint('CatalogService: failed to write cache: $e');
    }
  }

  Future<UniversityCatalog> _loadFromNetwork() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        baseUrl,
        options: Options(
          responseType: ResponseType.json,
          headers: const {'Accept': 'application/json'},
        ),
      );
      return UniversityCatalog.fromJson(response.data ?? {});
    } on DioError catch (e) {
      throw CatalogServiceException('Failed to load catalog: ${e.message}');
    }
  }

  Map<String, dynamic> _toJson(UniversityCatalog catalog) {
    return {
      'config': {
        'currentYear': catalog.config.currentYear,
        'siteUrl': catalog.config.siteUrl,
      },
      'domains': catalog.domains.map(_domainToJson).toList(),
      'universities': catalog.universities
          .map(
            (u) => {
              'id': u.id,
              'name': u.name,
              'shortName': u.shortName,
              'domains': u.domains.map(_domainToJson).toList(),
            },
          )
          .toList(),
    };
  }

  Map<String, dynamic> _domainToJson(CatalogDomain d) {
    return {
      'id': d.id,
      'name': d.name,
      'urlPrefix': d.urlPrefix,
      'branches': d.branches
          .map(
            (b) => {
              'id': b.id,
              'name': b.name,
              'shortName': b.shortName,
              'semesters': b.semesters
                  .map(
                    (s) => {
                      'id': s.id,
                      'name': s.name,
                      if (s.subjectCount != null) 'subjectCount': s.subjectCount,
                    },
                  )
                  .toList(),
            },
          )
          .toList(),
    };
  }
}

class CatalogServiceException implements Exception {
  final String message;
  const CatalogServiceException(this.message);

  @override
  String toString() => message;
}