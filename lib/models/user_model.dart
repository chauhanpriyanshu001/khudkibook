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
  final String enrollmentNumber;
  final int? admissionYear;
  final String programTypeCode;
  final String college;
  final DateTime? createdAt;
  final bool isAdmin;

  /// Until when the student may not post in the community chat. Null means
  /// they were never muted.
  final DateTime? chatBannedUntil;

  /// The points the student earned with their contributions.
  final int points;

  /// How many of their uploads were approved.
  final int contributionsCount;

  /// The ids of the badges the student earned.
  final List<String> badges;

  UserProfile({
    required this.uid,
    required this.username,
    required this.email,
    this.university = 'GTU',
    this.course = 'Diploma',
    this.branch = '',
    this.branchSlug = '',
    this.semester = '1',
    this.enrollmentNumber = '',
    this.admissionYear,
    this.programTypeCode = '',
    this.college = '',
    this.createdAt,
    this.isAdmin = false,
    this.chatBannedUntil,
    this.points = 0,
    this.contributionsCount = 0,
    this.badges = const <String>[],
  });

  factory UserProfile.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserProfile(
      uid: doc.id,
      username: data['username']?.toString() ?? '',
      email: data['email']?.toString() ?? '',
      university: data['university']?.toString() ?? 'GTU',
      course: data['course']?.toString() ?? 'Diploma',
      branch: data['branch']?.toString() ?? '',
      branchSlug: data['branchSlug']?.toString() ?? '',
      semester: data['semester']?.toString() ?? '1',
      enrollmentNumber: data['enrollmentNumber']?.toString() ?? '',
      admissionYear: (data['admissionYear'] as num?)?.toInt(),
      programTypeCode: data['programTypeCode']?.toString() ?? '',
      college: data['college']?.toString() ?? '',
      createdAt: _readDate(data['datetime']),
      isAdmin: data['isAdmin'] == true,
      chatBannedUntil: _readDate(data['chatBannedUntil']),
      points: (data['points'] as num?)?.toInt() ?? 0,
      contributionsCount: (data['contributionsCount'] as num?)?.toInt() ?? 0,
      badges: (data['badges'] as List<dynamic>?)?.whereType<String>().toList() ??
          const <String>[],
    );
  }

  UserProfile copyWith({
    String? username,
    String? university,
    String? course,
    String? branch,
    String? branchSlug,
    String? semester,
    String? enrollmentNumber,
    int? admissionYear,
    String? programTypeCode,
    String? college,
    DateTime? createdAt,
    bool? isAdmin,
    DateTime? chatBannedUntil,
    int? points,
    int? contributionsCount,
    List<String>? badges,
  }) {
    return UserProfile(
      uid: uid,
      username: username ?? this.username,
      email: email,
      university: university ?? this.university,
      course: course ?? this.course,
      branch: branch ?? this.branch,
      branchSlug: branchSlug ?? this.branchSlug,
      semester: semester ?? this.semester,
      enrollmentNumber: enrollmentNumber ?? this.enrollmentNumber,
      admissionYear: admissionYear ?? this.admissionYear,
      programTypeCode: programTypeCode ?? this.programTypeCode,
      college: college ?? this.college,
      createdAt: createdAt ?? this.createdAt,
      isAdmin: isAdmin ?? this.isAdmin,
      chatBannedUntil: chatBannedUntil ?? this.chatBannedUntil,
      points: points ?? this.points,
      contributionsCount: contributionsCount ?? this.contributionsCount,
      badges: badges ?? this.badges,
    );
  }

  static DateTime? _readDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  /// True while the mute is still running.
  bool get isChatBanned {
    final DateTime? until = chatBannedUntil;
    return until != null && until.isAfter(DateTime.now());
  }

  bool get hasAcademicProfile =>
      branch.trim().isNotEmpty && semester.trim().isNotEmpty;

  bool get hasEnrollmentNumber => enrollmentNumber.trim().isNotEmpty;

  bool get needsCompletion => !hasAcademicProfile || !hasEnrollmentNumber;

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'email': email,
      'university': university,
      'course': course,
      'branch': branch,
      'branchSlug': branchSlug,
      'semester': semester,
      'enrollmentNumber': enrollmentNumber,
      if (admissionYear != null) 'admissionYear': admissionYear,
      'programTypeCode': programTypeCode,
      'college': college,
      'datetime': FieldValue.serverTimestamp(),
      'isAdmin': isAdmin,
    };
  }
}
