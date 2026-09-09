import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/services/cache_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CacheService _cache = CacheService();

  FirestoreService() {
    _enableOfflineCache();
  }

  void _enableOfflineCache() {
    if (kIsWeb) return;
    try {
      final settings = _firestore.settings;
      if (settings.persistenceEnabled == false) {
        _firestore.settings = const Settings(persistenceEnabled: true);
      }
    } catch (e) {
      debugPrint('Firestore persistence setup skipped: $e');
    }
  }

  Stream<List<BookMaterial>> getMaterials(String branch, String semester, String subject) {
    return _firestore
        .collection('materials')
        .where('branch', isEqualTo: branch)
        .where('semester', isEqualTo: semester)
        .where('subject', isEqualTo: subject)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookMaterial.fromFirestore(doc))
              .toList(),
        );
  }

  Future<List<BookMaterial>> getMaterialsOnce(String branch, String semester, String subject) async {
    final snapshot = await _firestore
        .collection('materials')
        .where('branch', isEqualTo: branch)
        .where('semester', isEqualTo: semester)
        .where('subject', isEqualTo: subject)
        .get();
    return snapshot.docs
        .map((doc) => BookMaterial.fromFirestore(doc))
        .toList();
  }

  Stream<List<BookMaterial>> searchMaterials(String query) {
    if (query.isEmpty) return Stream.value([]);
    final q = query.toLowerCase();
    return _firestore
        .collection('materials')
        .orderBy('name')
        .startAt([q])
        .endAt(['$q\uf8ff'])
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookMaterial.fromFirestore(doc))
              .toList(),
        );
  }

  Stream<List<BookMaterial>> getAllMaterials() {
    return _firestore.collection('materials').snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => BookMaterial.fromFirestore(doc))
              .toList(),
        );
  }

  Future<List<BookMaterial>?> getCachedMaterials() => _cache.getCachedMaterials();

  Future<void> saveMaterialsToCache(List<BookMaterial> materials) =>
      _cache.saveMaterials(materials);

  Future<void> submitFeedback(String email, String message) async {
    await _firestore.collection('feedback').add({
      'email': email,
      'message': message,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }
}
