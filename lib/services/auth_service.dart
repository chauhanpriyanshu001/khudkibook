import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/gtu_notification_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserProfile?> getCurrentUserProfile({String? uid}) async {
    final String? resolvedUid = uid ?? currentUser?.uid;
    if (resolvedUid == null) return null;
    final doc = await _firestore.collection('users').doc(resolvedUid).get();
    if (!doc.exists) return null;
    final UserProfile profile = UserProfile.fromFirestore(doc);
    if (profile.isAdmin) return profile;
    try {
      final DocumentSnapshot<Map<String, dynamic>> adminDoc =
          await _firestore.collection('admins').doc(resolvedUid).get();
      if (adminDoc.exists) return profile.copyWith(isAdmin: true);
    } catch (_) {
      return profile;
    }
    return profile;
  }

  Future<String?> register({
    required String email,
    required String password,
    required String username,
    String? enrollmentNumber,
    int? admissionYear,
    String? programTypeCode,
    String? college,
    String? course,
    String? branch,
    String? semester,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await credential.user!.updateDisplayName(username);

      await _firestore.collection('users').doc(credential.user!.uid).set({
        'username': username,
        'email': email,
        'university': 'GTU',
        'course': course ?? 'Diploma',
        'branch': branch ?? '',
        'semester': semester ?? '',
        if (enrollmentNumber != null && enrollmentNumber.isNotEmpty)
          'enrollmentNumber': enrollmentNumber,
        if (admissionYear != null) 'admissionYear': admissionYear,
        if (programTypeCode != null && programTypeCode.isNotEmpty)
          'programTypeCode': programTypeCode,
        if (college != null && college.isNotEmpty) 'college': college,
        'datetime': FieldValue.serverTimestamp(),
        'isAdmin': false,
      });

      await credential.user!.sendEmailVerification();

      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
          return 'An account with this email already exists. Please log in.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'weak-password':
          return 'Password must be at least 6 characters.';
        default:
          return e.message ?? 'Something went wrong. Please try again.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> login({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Incorrect email or password.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'user-disabled':
          return 'This account has been disabled.';
        default:
          return e.message ?? 'Something went wrong. Please try again.';
      }
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> logout() async {
    final String? uid = currentUser?.uid;
    if (uid != null) {
      await GtuNotificationService.instance.unregisterToken(uid);
    }
    await _auth.signOut();
  }

  /// Updates the signed-in user's public profile.
  ///
  /// Only non-null academic fields are written (Firestore merge never clears
  /// what the user did not touch). The display name is also pushed to the
  /// Firebase Auth account so it stays in sync with the Firestore document.
  /// Returns an error message, or null on success.
  Future<String?> updateProfile({
    required String username,
    String? university,
    String? course,
    String? branch,
    String? branchSlug,
    String? semester,
    String? enrollmentNumber,
    int? admissionYear,
    String? programTypeCode,
    String? college,
  }) async {
    final user = currentUser;
    if (user == null) return 'You are not signed in.';

    final String name = username.trim();
    if (name.isEmpty) return 'Username cannot be empty.';

    try {
      await user.updateDisplayName(name);

      final data = <String, dynamic>{'username': name};
      if (university != null && university.isNotEmpty) {
        data['university'] = university;
      }
      if (course != null && course.isNotEmpty) {
        data['course'] = course;
      }
      if (branch != null && branch.isNotEmpty) {
        data['branch'] = branch;
      }
      if (branchSlug != null && branchSlug.isNotEmpty) {
        data['branchSlug'] = branchSlug;
      }
      if (semester != null && semester.isNotEmpty) {
        data['semester'] = semester;
      }
      if (enrollmentNumber != null && enrollmentNumber.isNotEmpty) {
        data['enrollmentNumber'] = enrollmentNumber;
      }
      if (admissionYear != null) {
        data['admissionYear'] = admissionYear;
      }
      if (programTypeCode != null && programTypeCode.isNotEmpty) {
        data['programTypeCode'] = programTypeCode;
      }
      if (college != null && college.isNotEmpty) {
        data['college'] = college;
      }

      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(data, SetOptions(merge: true));
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? 'Could not update your profile.';
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }
}