import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MaterialActivityService {
  MaterialActivityService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static final MaterialActivityService instance = MaterialActivityService();

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static String keyFor(String materialId, {String fallback = ''}) {
    final String source =
        materialId.trim().isNotEmpty ? materialId.trim() : fallback.trim();
    if (source.isEmpty) return '';
    return base64Url.encode(utf8.encode(source));
  }

  Future<void> recordMaterial(
    String materialId, {
    String fallback = '',
    String kind = 'view',
  }) async {
    final String materialKey = keyFor(materialId, fallback: fallback);
    if (materialKey.isEmpty) return;

    final String? uid = _auth.currentUser?.uid;
    if (uid == null) return;

    try {
      await _firestore
          .collection('materialActivity')
          .doc('${uid}_$materialKey')
          .set(
        <String, dynamic>{
          'uid': uid,
          'materialKey': materialKey,
          'kind': kind,
          'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (error) {
      debugPrint('Material activity was not saved: $error');
    }
  }
}
