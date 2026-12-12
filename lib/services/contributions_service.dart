import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/contribution_badge.dart';
import 'package:khudkibook/models/reward.dart';
import 'package:khudkibook/services/contributions_repository.dart';

/// The Firestore side of the contribution system.
///
/// The screens talk to [ContributionsRepository]; this class is the one that
/// knows about collections, transactions and the file store.
class ContributionsService implements ContributionsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  static const String _contributions = 'contributions';
  static const String _transactions = 'pointTransactions';
  static const String _rewards = 'rewards';
  static const String _requests = 'redemptionRequests';
  static const String _users = 'users';

  /// What an approved upload is worth.
  static const int pointsPerUpload = 20;

  /// How many uploads of one student a moderator should approve in a day
  /// before the console asks whether they are sure.
  static const int dailyApprovalCap = 5;

  /// What an upload of this kind is worth when it is approved.
  static int pointsFor(ContributionType type) {
    switch (type) {
      case ContributionType.notes:
        return 20;
      case ContributionType.practical:
        return 20;
      case ContributionType.pyq:
        return 15;
      case ContributionType.paperSolution:
        return 25;
    }
  }

  @override
  Stream<List<Contribution>> watchMyContributions(String uid) {
    return _firestore
        .collection(_contributions)
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) =>
            _newestFirst(snap.docs.map(Contribution.fromFirestore).toList()));
  }

  @override
  Stream<List<Contribution>> watchPendingContributions() {
    return _firestore
        .collection(_contributions)
        .where('status', isEqualTo: ContributionStatus.pending.key)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) =>
            _newestFirst(snap.docs.map(Contribution.fromFirestore).toList()));
  }

  @override
  Stream<List<Contribution>> watchAllContributions() {
    return _firestore.collection(_contributions).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<Contribution> items =
            _newestFirst(snap.docs.map(Contribution.fromFirestore).toList());
        return items.length > 200 ? items.sublist(0, 200) : items;
      },
    );
  }

  @override
  Stream<List<Contribution>> watchApprovedForSubject(String subjectCode) {
    if (subjectCode.trim().isEmpty) {
      return Stream<List<Contribution>>.value(<Contribution>[]);
    }
    return _firestore
        .collection(_contributions)
        .where('subjectCode', isEqualTo: subjectCode)
        .where('status', isEqualTo: ContributionStatus.approved.key)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) {
      final List<Contribution> items =
          snap.docs.map(Contribution.fromFirestore).toList();
      items.sort((Contribution a, Contribution b) =>
          b.publishedAt.compareTo(a.publishedAt));
      return items;
    });
  }

  @override
  Future<String> downloadUrlFor(Contribution contribution) async {
    final String stored = contribution.downloadUrl.trim();
    if (stored.isNotEmpty) return stored;
    final String path = contribution.filePath.isNotEmpty
        ? contribution.filePath
        : contribution.storagePath;
    if (path.isEmpty) return '';
    try {
      return await _storage.ref().child(path).getDownloadURL();
    } catch (_) {
      return '';
    }
  }

  @override
  Stream<List<Reward>> watchRewards() {
    return _firestore.collection(_rewards).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<Reward> rewards =
            snap.docs.map(Reward.fromFirestore).toList();
        final List<Reward> active =
            rewards.where((Reward reward) => reward.isAvailable).toList();
        if (rewards.isEmpty) return Reward.catalogue;
        active.sort((Reward a, Reward b) => a.cost.compareTo(b.cost));
        return active;
      },
    );
  }

  @override
  Stream<List<Reward>> watchAllRewards() {
    return _firestore.collection(_rewards).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<Reward> rewards =
            snap.docs.map(Reward.fromFirestore).toList();
        rewards.sort((Reward a, Reward b) => a.cost.compareTo(b.cost));
        return rewards;
      },
    );
  }

  @override
  Stream<List<RedemptionRequest>> watchMyRedemptions(String uid) {
    return _firestore
        .collection(_requests)
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) =>
            _newestFirst(snap.docs.map(RedemptionRequest.fromFirestore).toList()));
  }

  @override
  Stream<List<RedemptionRequest>> watchRedemptionRequests() {
    return _firestore
        .collection(_requests)
        .where('status', isEqualTo: RedemptionStatus.requested.key)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) =>
            _newestFirst(snap.docs.map(RedemptionRequest.fromFirestore).toList()));
  }

  @override
  Stream<List<RedemptionRequest>> watchAllRedemptions() {
    return _firestore
        .collection(_requests)
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) => _newestFirst(
            snap.docs.map(RedemptionRequest.fromFirestore).toList()));
  }

  @override
  Future<int> approvalsToday(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
        .collection(_contributions)
        .where('uid', isEqualTo: uid)
        .get();
    final DateTime now = DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day);
    int count = 0;
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Contribution contribution = Contribution.fromFirestore(doc);
      if (!contribution.isApproved) continue;
      final DateTime? reviewed = contribution.reviewedAt;
      if (reviewed != null && reviewed.isAfter(start)) count++;
    }
    return count;
  }

  @override
  Stream<ContributionStats> watchStats(String uid) {
    return _firestore.collection(_users).doc(uid).snapshots().map(
      (DocumentSnapshot<Map<String, dynamic>> snap) {
        final Map<String, dynamic> data =
            snap.data() ?? const <String, dynamic>{};
        return ContributionStats(
          points: (data['points'] as num?)?.toInt() ?? 0,
          uploads: (data['contributionsCount'] as num?)?.toInt() ?? 0,
          badges: (data['badges'] as List<dynamic>?)
                  ?.whereType<String>()
                  .toList() ??
              const <String>[],
        );
      },
    );
  }

  @override
  Future<Contribution> submit(
    ContributionDraft draft, {
    required String uid,
    required String displayName,
    required String email,
    required String college,
  }) async {
    final String safeName =
        draft.fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final String authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (authUid.isEmpty) {
      throw const ContributionException('Sign in again to upload.');
    }
    final String path =
        '$_contributions/$authUid/${DateTime.now().millisecondsSinceEpoch}_$safeName';

    final File file = File(draft.filePath);
    final int actualSize = await file.length();
    debugPrint(
      'Contribution upload: authUid=$authUid profileUid=$uid '
      'size=$actualSize declaredSize=${draft.fileSize} path=$path',
    );
    if (actualSize > 20 * 1024 * 1024) {
      throw const ContributionException(
        'That file is larger than the 20 MB limit.',
      );
    }

    final Reference reference = _storage.ref().child(path);
    try {
      await reference.putFile(
        file,
        SettableMetadata(
          contentType: 'application/pdf',
          customMetadata: <String, String>{
            'uid': authUid,
            'status': 'pending',
          },
        ),
      );
    } on FirebaseException catch (error) {
      throw ContributionException(
        'Upload failed (${error.code}). '
        'File size: ${(actualSize / (1024 * 1024)).toStringAsFixed(1)} MB.',
      );
    }
    final String url = await reference.getDownloadURL();

    final Contribution contribution = Contribution(
      id: '',
      uid: uid,
      displayName: displayName,
      email: email,
      college: college,
      subjectCode: draft.subjectCode,
      subjectName: draft.subjectName,
      branch: draft.branch,
      sem: draft.sem,
      type: draft.type,
      title: draft.title,
      year: draft.year,
      description: draft.description,
      fileName: draft.fileName,
      fileSize: draft.fileSize,
      filePath: path,
      storagePath: path,
      downloadUrl: url,
    );

    final DocumentReference<Map<String, dynamic>> doc =
        _firestore.collection(_contributions).doc();
    await doc.set(contribution.toMap());
    return Contribution.fromMap(doc.id, contribution.toMap());
  }

  @override
  Future<void> review(
    String contributionId, {
    required bool approve,
    required String adminId,
    int points = pointsPerUpload,
    String note = '',
  }) async {
    final DocumentReference<Map<String, dynamic>> doc =
        _firestore.collection(_contributions).doc(contributionId);
    final DocumentSnapshot<Map<String, dynamic>> initialSnap = await doc.get();
    if (!initialSnap.exists) return;
    final Contribution initial = Contribution.fromFirestore(initialSnap);
    final String storagePath = initial.filePath.isNotEmpty
        ? initial.filePath
        : initial.storagePath;
    final bool pioneer = approve &&
        initial.subjectCode.isNotEmpty &&
        !await _hasSubject(initial.uid, initial.subjectCode);

    await _firestore.runTransaction((Transaction txn) async {
      final DocumentSnapshot<Map<String, dynamic>> docSnap = await txn.get(doc);
      if (!docSnap.exists) return;
      final Contribution contribution = Contribution.fromFirestore(docSnap);
      final String uid = contribution.uid;
      if (uid.isEmpty || contribution.isApproved) return;

      if (!approve) {
        txn.update(doc, <String, dynamic>{
          'status': ContributionStatus.rejected.key,
          'reviewedAt': FieldValue.serverTimestamp(),
          'reviewedBy': adminId,
          'rejectionNote': note,
          'pointsAwarded': 0,
        });
        return;
      }

      final DocumentReference<Map<String, dynamic>> userRef =
          _firestore.collection(_users).doc(uid);
      final DocumentSnapshot<Map<String, dynamic>> userSnap =
          await txn.get(userRef);
      final Map<String, dynamic> user =
          userSnap.data() ?? const <String, dynamic>{};

      final int award = points > 0 ? points : pointsPerUpload;
      final int currentPoints = (user['points'] as num?)?.toInt() ?? 0;
      final int currentUploads =
          (user['contributionsCount'] as num?)?.toInt() ?? 0;
      final List<String> badges = (user['badges'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          const <String>[];

      final int newPoints = currentPoints + award;
      final int newUploads = currentUploads + 1;
      final Set<String> newBadges = badges.toSet()
        ..addAll(
          ContributionBadges.missing(
            uploads: newUploads,
            points: newPoints,
            earnedIds: badges,
          ),
        );
      if (pioneer) newBadges.add(ContributionBadges.subjectPioneer.id);

      txn.update(userRef, <String, dynamic>{
        'points': newPoints,
        'contributionsCount': newUploads,
        'badges': newBadges.toList(),
      });

      txn.update(doc, <String, dynamic>{
        'status': ContributionStatus.approved.key,
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedBy': adminId,
        'rejectionNote': '',
        'pointsAwarded': award,
      });

      txn.set(
        _firestore.collection(_transactions).doc(),
        <String, dynamic>{
          'uid': uid,
          'type': 'earned',
          'amount': award,
          'reason': 'Contribution approved · ${contribution.title}',
          'refId': contributionId,
          'adminId': adminId,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });

    if (approve && storagePath.isNotEmpty) {
      try {
        await _storage.ref().child(storagePath).updateMetadata(
          SettableMetadata(
            contentType: 'application/pdf',
            customMetadata: <String, String>{
              'uid': _storageOwnerUid(storagePath, initial.uid),
              'status': 'approved',
            },
          ),
        );
      } on FirebaseException catch (error) {
        throw ContributionException(
          'Approved, but the PDF could not be published (${error.code}). '
          'Approve again to retry.',
        );
      }
    }
  }

  @override
  Future<void> redeem(Reward reward, {required String uid}) async {
    await _firestore.runTransaction((Transaction txn) async {
      final DocumentReference<Map<String, dynamic>> userRef =
          _firestore.collection(_users).doc(uid);
      final DocumentReference<Map<String, dynamic>> rewardRef =
          _firestore.collection(_rewards).doc(reward.id);

      final DocumentSnapshot<Map<String, dynamic>> userSnap =
          await txn.get(userRef);
      final DocumentSnapshot<Map<String, dynamic>> rewardSnap =
          await txn.get(rewardRef);
      if (!rewardSnap.exists) {
        throw const ContributionException('This reward is no longer available.');
      }

      final Map<String, dynamic> user =
          userSnap.data() ?? const <String, dynamic>{};
      final Reward stored = Reward.fromFirestore(rewardSnap);
      if (!stored.active) {
        throw const ContributionException('This reward is not available right now.');
      }
      if (stored.stock < 0) {
        throw const ContributionException('This reward is out of stock.');
      }

      final int points = (user['points'] as num?)?.toInt() ?? 0;
      final int cost = stored.cost;
      if (points < cost) {
        throw ContributionException(
          'You need $cost points for this reward.',
        );
      }

      final bool reserveStock = stored.stock > 0;
      final DocumentReference<Map<String, dynamic>> requestRef =
          _firestore.collection(_requests).doc();

      txn.update(userRef, <String, dynamic>{'points': points - cost});
      txn.set(requestRef, <String, dynamic>{
        'uid': uid,
        'userName': user['username'] as String? ??
            user['displayName'] as String? ??
            '',
        'rewardId': reward.id,
        'rewardTitle': stored.title,
        'cost': cost,
        'status': RedemptionStatus.requested.key,
        'createdAt': FieldValue.serverTimestamp(),
        'handledAt': null,
        'handledBy': '',
        'note': '',
        'stockReserved': reserveStock,
      });
      txn.set(
        _firestore.collection(_transactions).doc(),
        <String, dynamic>{
          'uid': uid,
          'type': 'redeemed',
          'amount': -cost,
          'reason': 'Redeemed · ${stored.title}',
          'refId': requestRef.id,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });
  }

  @override
  Future<void> createReward(Reward reward) async {
    await _firestore.collection(_rewards).add(reward.toMap());
  }

  @override
  Future<void> updateReward(Reward reward) async {
    await _firestore
        .collection(_rewards)
        .doc(reward.id)
        .update(reward.toMap());
  }

  @override
  Future<void> deleteReward(String rewardId) async {
    await _firestore.collection(_rewards).doc(rewardId).delete();
  }

  @override
  Future<int> seedDefaultRewards() async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _firestore.collection(_rewards).get();
    final Set<String> existing = snap.docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
            (doc.data()['title'] as String?) ?? '')
        .where((String title) => title.isNotEmpty)
        .toSet();

    int added = 0;
    for (final Reward reward in Reward.seedCatalogue) {
      if (existing.contains(reward.title)) continue;
      await _firestore.collection(_rewards).add(reward.toMap());
      added++;
    }
    return added;
  }

  @override
  Future<void> handleRedemption(
    String requestId, {
    required bool fulfil,
    required String adminId,
    String note = '',
  }) async {
    final DocumentReference<Map<String, dynamic>> requestRef =
        _firestore.collection(_requests).doc(requestId);

    await _firestore.runTransaction((Transaction txn) async {
      final DocumentSnapshot<Map<String, dynamic>> requestSnap =
          await txn.get(requestRef);
      if (!requestSnap.exists) return;
      final RedemptionRequest request =
          RedemptionRequest.fromFirestore(requestSnap);
      if (!request.isWaiting) return;

      DocumentSnapshot<Map<String, dynamic>>? rewardSnap;
      if (fulfil &&
          request.stockReserved &&
          request.rewardId.isNotEmpty) {
        rewardSnap = await txn.get(
          _firestore.collection(_rewards).doc(request.rewardId),
        );
      }

      if (fulfil) {
        if (rewardSnap != null && rewardSnap.exists) {
          final int stock =
              (rewardSnap.data()?['stock'] as num?)?.toInt() ?? 0;
          txn.update(
            _firestore.collection(_rewards).doc(request.rewardId),
            <String, dynamic>{'stock': stock > 0 ? stock - 1 : 0},
          );
        }
        txn.update(requestRef, <String, dynamic>{
          'status': RedemptionStatus.fulfilled.key,
          'handledAt': FieldValue.serverTimestamp(),
          'handledBy': adminId,
          'note': note,
        });
        return;
      }

      final DocumentReference<Map<String, dynamic>> userRef =
          _firestore.collection(_users).doc(request.uid);
      final DocumentSnapshot<Map<String, dynamic>> userSnap =
          await txn.get(userRef);
      final Map<String, dynamic> user =
          userSnap.data() ?? const <String, dynamic>{};
      final int points = (user['points'] as num?)?.toInt() ?? 0;

      txn.update(userRef, <String, dynamic>{'points': points + request.cost});
      txn.update(requestRef, <String, dynamic>{
        'status': RedemptionStatus.rejected.key,
        'handledAt': FieldValue.serverTimestamp(),
        'handledBy': adminId,
        'note': note,
      });
      txn.set(
        _firestore.collection(_transactions).doc(),
        <String, dynamic>{
          'uid': request.uid,
          'type': 'adjust',
          'amount': request.cost,
          'reason': 'Reward request turned down · ${request.rewardTitle}',
          'refId': requestId,
          'adminId': adminId,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });
  }

  String _storageOwnerUid(String path, String fallback) {
    final List<String> parts = path.split('/');
    if (parts.length >= 3 &&
        parts.first == _contributions &&
        parts[1].isNotEmpty) {
      return parts[1];
    }
    return fallback;
  }

  Future<bool> _hasSubject(String uid, String subjectCode) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
        .collection(_contributions)
        .where('uid', isEqualTo: uid)
        .where('status', isEqualTo: ContributionStatus.approved.key)
        .get();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      if (doc.data()['subjectCode'] == subjectCode) return true;
    }
    return false;
  }

  /// Newest first, the order a student expects to read their uploads in.
  List<T> _newestFirst<T>(List<T> items) {
    items.sort((T a, T b) => _time(b).compareTo(_time(a)));
    return items;
  }

  DateTime _time(Object? item) {
    if (item is Contribution) {
      return item.publishedAt;
    }
    if (item is RedemptionRequest) {
      return item.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}

/// A failure the student can read.
class ContributionException implements Exception {
  final String message;

  const ContributionException(this.message);

  @override
  String toString() => message;
}
