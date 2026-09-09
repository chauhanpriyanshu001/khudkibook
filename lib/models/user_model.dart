import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  final String uid;
  final String username;
  final String email;
  final String university;
  final String course;
  final String branch;
  final String branchSlug;
  final String semester;
  final DateTime? createdAt;
  final bool isAdmin;

  UserProfile({
    required this.uid,
    required this.username,
    required this.email,
    this.university = 'GTU',
    this.course = 'Diploma',
    this.branch = '',
    this.branchSlug = '',
    this.semester = '1',
    this.createdAt,
    this.isAdmin = false,
  });

  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserProfile(
      uid: doc.id,
      username: data['username'] ?? '',
      email: data['email'] ?? '',
      university: data['university'] ?? 'GTU',
      course: data['course'] ?? 'Diploma',
      branch: data['branch'] ?? '',
      branchSlug: data['branchSlug'] ?? '',
      semester: data['semester'] ?? '1',
      createdAt: data['datetime']?.toDate(),
      isAdmin: data['isAdmin'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'email': email,
      'university': university,
      'course': course,
      'branch': branch,
      'branchSlug': branchSlug,
      'semester': semester,
      'datetime': FieldValue.serverTimestamp(),
      'isAdmin': isAdmin,
    };
  }
}
