import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';

/// Where a contribution sits in the review flow.
enum ContributionStatus {
  /// Waiting for a moderator.
  pending,

  /// Accepted — the student earned the points.
  approved,

  /// Turned down. The reason is shown to the student.
  rejected;

  /// The word written in the database.
  String get key {
    switch (this) {
      case ContributionStatus.pending:
        return 'pending';
      case ContributionStatus.approved:
        return 'approved';
      case ContributionStatus.rejected:
        return 'rejected';
    }
  }

  static ContributionStatus fromKey(String? value) {
    switch (value) {
      case 'approved':
        return ContributionStatus.approved;
      case 'rejected':
        return ContributionStatus.rejected;
      default:
        return ContributionStatus.pending;
    }
  }

  /// What the student reads on the card.
  String get label {
    switch (this) {
      case ContributionStatus.pending:
        return 'Waiting';
      case ContributionStatus.approved:
        return 'Approved';
      case ContributionStatus.rejected:
        return 'Rejected';
    }
  }

  Color get color {
    switch (this) {
      case ContributionStatus.pending:
        return AppColors.warning;
      case ContributionStatus.approved:
        return AppColors.success;
      case ContributionStatus.rejected:
        return AppColors.danger;
    }
  }

  IconData get icon {
    switch (this) {
      case ContributionStatus.pending:
        return Icons.schedule_rounded;
      case ContributionStatus.approved:
        return Icons.check_circle_outline_rounded;
      case ContributionStatus.rejected:
        return Icons.cancel_outlined;
    }
  }
}

/// What kind of material was uploaded.
enum ContributionType {
  notes,
  practical,
  pyq,
  paperSolution;

  /// The word written in the database.
  String get key {
    switch (this) {
      case ContributionType.notes:
        return 'notes';
      case ContributionType.practical:
        return 'practical';
      case ContributionType.pyq:
        return 'pyq';
      case ContributionType.paperSolution:
        return 'paper-solution';
    }
  }

  static ContributionType fromKey(String? value) {
    switch (value) {
      case 'practical':
        return ContributionType.practical;
      case 'pyq':
        return ContributionType.pyq;
      case 'paper-solution':
        return ContributionType.paperSolution;
      default:
        return ContributionType.notes;
    }
  }

  /// What the student reads on the chip.
  String get label {
    switch (this) {
      case ContributionType.notes:
        return 'Notes';
      case ContributionType.practical:
        return 'Practical';
      case ContributionType.pyq:
        return 'PYQ';
      case ContributionType.paperSolution:
        return 'Paper solution';
    }
  }

  /// A short line under the title, so a list of uploads can be scanned.
  String get hint {
    switch (this) {
      case ContributionType.notes:
        return 'Handwritten or typed notes';
      case ContributionType.practical:
        return 'Lab manual, viva questions';
      case ContributionType.pyq:
        return 'Previous year question paper';
      case ContributionType.paperSolution:
        return 'Solved paper with steps';
    }
  }

  IconData get icon {
    switch (this) {
      case ContributionType.notes:
        return Icons.description_outlined;
      case ContributionType.practical:
        return Icons.science_outlined;
      case ContributionType.pyq:
        return Icons.history_edu_outlined;
      case ContributionType.paperSolution:
        return Icons.task_alt_rounded;
    }
  }
}

/// One uploaded PDF, from the moment it is submitted until a moderator has
/// decided about it.
///
/// The document keeps a copy of everything a moderator needs (subject, type,
/// title, year, description) so the queue can be read without opening the
/// file, and the student can still see what they sent after the upload is
/// gone.
class Contribution {
  final String id;
  final String uid;
  final String displayName;
  final String email;
  final String college;
  final String subjectCode;
  final String subjectName;
  final String branch;
  final String sem;
  final ContributionType type;
  final String title;
  final String year;
  final String description;
  final String filePath;
  final String fileName;
  final int fileSize;
  final String storagePath;
  final ContributionStatus status;
  final DateTime? submittedAt;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final String reviewedBy;
  final String rejectionNote;
  final int pointsAwarded;
  final String downloadUrl;

  Contribution({
    required this.id,
    required this.uid,
    this.displayName = '',
    this.email = '',
    this.college = '',
    this.subjectCode = '',
    this.subjectName = '',
    this.branch = '',
    this.sem = '',
    this.type = ContributionType.notes,
    this.title = '',
    this.year = '',
    this.description = '',
    this.filePath = '',
    this.fileName = '',
    this.fileSize = 0,
    this.storagePath = '',
    this.status = ContributionStatus.pending,
    this.submittedAt,
    this.createdAt,
    this.reviewedAt,
    this.reviewedBy = '',
    this.rejectionNote = '',
    this.pointsAwarded = 0,
    this.downloadUrl = '',
  });

  factory Contribution.fromMap(String id, Map<String, dynamic>? map) {
    final Map<String, dynamic> data =
        map ?? const <String, dynamic>{};
    return Contribution(
      id: id,
      uid: data['uid'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      email: data['email'] as String? ?? '',
      college: data['college'] as String? ?? '',
      subjectCode: data['subjectCode'] as String? ?? '',
      subjectName: data['subjectName'] as String? ?? '',
      branch: data['branch'] as String? ?? '',
      sem: data['sem'] as String? ?? '',
      type: ContributionType.fromKey(data['type'] as String?),
      title: data['title'] as String? ?? '',
      year: (data['year'] as String?) ??
          (data['academicYear'] as String?) ??
          '',
      description: data['description'] as String? ?? '',
      filePath: data['filePath'] as String? ?? '',
      fileName: data['fileName'] as String? ?? '',
      fileSize: (data['fileSize'] as num?)?.toInt() ?? 0,
      storagePath: data['storagePath'] as String? ?? '',
      status: ContributionStatus.fromKey(data['status'] as String?),
      submittedAt: _date(data['submittedAt']),
      createdAt: _date(data['createdAt']),
      reviewedAt: _date(data['reviewedAt']),
      reviewedBy: data['reviewedBy'] as String? ?? '',
      rejectionNote: data['rejectionNote'] as String? ?? '',
      pointsAwarded: (data['pointsAwarded'] as num?)?.toInt() ?? 0,
      downloadUrl: data['downloadUrl'] as String? ?? '',
    );
  }

  factory Contribution.fromFirestore(DocumentSnapshot doc) {
    return Contribution.fromMap(
      doc.id,
      (doc.data() as Map<String, dynamic>?),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'college': college,
      'subjectCode': subjectCode,
      'subjectName': subjectName,
      'branch': branch,
      'sem': sem,
      'type': type.key,
      'title': title,
      'year': year,
      'description': description,
      'filePath': filePath,
      'fileName': fileName,
      'fileSize': fileSize,
      'storagePath': storagePath,
      'status': status.key,
      'submittedAt': submittedAt ?? FieldValue.serverTimestamp(),
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'reviewedAt': reviewedAt,
      'reviewedBy': reviewedBy,
      'rejectionNote': rejectionNote,
      'pointsAwarded': pointsAwarded,
      'downloadUrl': downloadUrl,
    };
  }

  bool get isPending => status == ContributionStatus.pending;
  bool get isApproved => status == ContributionStatus.approved;
  bool get isRejected => status == ContributionStatus.rejected;

  /// Whether a moderator still has to look at this one.
  bool get needsReview => isPending;

  /// The subject this upload belongs to, with the code when there is one.
  String get subjectLabel {
    if (subjectCode.isEmpty) return subjectName;
    if (subjectName.isEmpty) return subjectCode;
    return '$subjectCode · $subjectName';
  }

  /// The file size in a form a student can read.
  String get readableSize {
    if (fileSize <= 0) return '';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).round()} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  /// Newest first across app (submittedAt) and web (createdAt) documents.
  DateTime get publishedAt =>
      submittedAt ?? createdAt ?? reviewedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// Everything the upload form collects before the file is sent.
class ContributionDraft {
  final String subjectCode;
  final String subjectName;
  final String branch;
  final String sem;
  final ContributionType type;
  final String title;
  final String year;
  final String description;
  final String fileName;
  final String filePath;
  final int fileSize;

  const ContributionDraft({
    required this.subjectCode,
    required this.subjectName,
    required this.branch,
    required this.sem,
    required this.type,
    required this.title,
    required this.year,
    required this.description,
    required this.fileName,
    required this.filePath,
    required this.fileSize,
  });

  /// Whether the form may be sent.
  bool get isComplete =>
      subjectName.isNotEmpty &&
      title.trim().isNotEmpty &&
      filePath.isNotEmpty;
}
