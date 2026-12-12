import 'package:cloud_firestore/cloud_firestore.dart';

/// One flagged message, as the moderator queue sees it.
///
/// The text and the author are copied into the report when it is created, so
/// the queue still has evidence after the message itself is removed.
class ChatReport {
  final String id;
  final String roomId;
  final String messageId;
  final String? parentId;
  final String reporterId;
  final String authorId;
  final String authorName;
  final String text;
  final DateTime? timestamp;
  final bool resolved;
  final String? resolvedBy;

  /// `removed` or `dismissed`, set when a moderator closes the report.
  final String? action;

  ChatReport({
    required this.id,
    required this.roomId,
    required this.messageId,
    this.parentId,
    required this.reporterId,
    this.authorId = '',
    this.authorName = '',
    this.text = '',
    this.timestamp,
    this.resolved = false,
    this.resolvedBy,
    this.action,
  });

  factory ChatReport.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return ChatReport(
      id: doc.id,
      roomId: data['roomId'] as String? ?? '',
      messageId: data['messageId'] as String? ?? '',
      parentId: data['parentId'] as String?,
      reporterId: data['reporterId'] as String? ?? '',
      authorId: data['authorId'] as String? ?? '',
      authorName: data['authorName'] as String? ?? '',
      text: data['text'] as String? ?? '',
      timestamp: data['timestamp']?.toDate(),
      resolved: data['resolved'] as bool? ?? false,
      resolvedBy: data['resolvedBy'] as String?,
      action: data['action'] as String?,
    );
  }

  bool get isOpen => !resolved;

  /// A name for the room that flagged message lives in.
  String get roomLabel {
    if (roomId == 'general') return 'General';
    if (roomId.startsWith('batch_')) return 'Batch room';
    return roomId;
  }

  /// False for reports created before the text was copied in — the queue then
  /// cannot show what was flagged.
  bool get hasEvidence => text.trim().isNotEmpty;
}
