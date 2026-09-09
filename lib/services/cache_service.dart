import 'dart:convert';
import 'package:khudkibook/models/book_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CacheService {
  static const String _materialsKey = 'khudkibook_cached_materials';

  static List<BookMaterial>? _memoryMaterials;

  Future<List<BookMaterial>?> getCachedMaterials() async {
    if (_memoryMaterials != null) return _memoryMaterials;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_materialsKey);
      if (raw == null || raw.isEmpty) return null;
      final list = (jsonDecode(raw) as List)
          .map((e) => BookMaterial.fromMap(e as Map<String, dynamic>))
          .toList();
      _memoryMaterials = list;
      return list;
    } catch (e) {
      return null;
    }
  }

  Future<void> saveMaterials(List<BookMaterial> materials) async {
    _memoryMaterials = materials;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _materialsKey,
        jsonEncode(materials.map((m) => m.toMap()).toList()),
      );
    } catch (e) {
      // Best-effort cache write; ignore failures.
    }
  }

  Future<void> clear() async {
    _memoryMaterials = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_materialsKey);
    } catch (_) {}
  }
}