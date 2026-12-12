import 'package:cloud_firestore/cloud_firestore.dart';

/// A conversation room.
///
/// Before: the community tab talked to one hard-coded room
/// (`general_chat`), so a Civil Engineering student in semester 3 and a
/// Mechanical student in semester 7 read exactly the same thread.
///
/// After: every batch gets its own room (`batch_civil_sem3`) next to a shared
/// `general` room, and the student can hop between them from the room rail.
class ChatRoom {
  /// The room everybody can see, regardless of branch or semester.
  static const String generalId = 'general';

  /// Room kind: the shared room.
  static const String kindGeneral = 'general';

  /// Room kind: one branch + semester batch.
  static const String kindBatch = 'batch';

  final String id;
  final String name;
  final String kind;
  final String branch;
  final String branchSlug;
  final String semester;
  final String lastMessage;
  final String lastMessageBy;
  final DateTime? lastTimestamp;
  final int messageCount;

  const ChatRoom({
    required this.id,
    required this.name,
    this.kind = kindBatch,
    this.branch = '',
    this.branchSlug = '',
    this.semester = '',
    this.lastMessage = '',
    this.lastMessageBy = '',
    this.lastTimestamp,
    this.messageCount = 0,
  });

  /// The shared room.
  const ChatRoom.general()
      : id = generalId,
        name = 'General',
        kind = kindGeneral,
        branch = '',
        branchSlug = '',
        semester = '',
        lastMessage = '',
        lastMessageBy = '',
        lastTimestamp = null,
        messageCount = 0;

  /// The room of one batch.
  ///
  /// The id is derived from the branch slug and semester so it stays stable
  /// and filesystem/Firestore safe — the branch *name* is only for display.
  factory ChatRoom.batch({
    required String branchSlug,
    required String branchName,
    required String semester,
  }) {
    final String slug = branchSlug.trim().isEmpty ? 'it' : branchSlug.trim();
    final String sem = semester.trim().isEmpty ? '1' : semester.trim();
    final String label = branchName.trim().isEmpty ? slug : branchName.trim();
    return ChatRoom(
      id: 'batch_${slug}_sem$sem',
      name: '$label · Sem $sem',
      kind: kindBatch,
      branch: label,
      branchSlug: slug,
      semester: sem,
    );
  }

  factory ChatRoom.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};
    final String id = doc.id;
    final String kind = data['kind'] as String? ??
        (id == generalId ? kindGeneral : kindBatch);
    return ChatRoom(
      id: id,
      name: data['name'] as String? ?? _nameFor(id),
      kind: kind,
      branch: data['branch'] as String? ?? '',
      branchSlug: data['branchSlug'] as String? ?? '',
      semester: data['semester'] as String? ?? '',
      lastMessage: data['lastMessage'] as String? ?? '',
      lastMessageBy: data['lastMessageBy'] as String? ?? '',
      lastTimestamp: data['lastTimestamp']?.toDate(),
      messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
    );
  }

  static String _nameFor(String id) {
    if (id == generalId) return 'General';
    return id.replaceAll(RegExp(r'[_-]'), ' ');
  }

  /// The static fields of a room.
  ///
  /// The activity fields (`lastMessage`, `lastTimestamp`, `messageCount`) are
  /// deliberately **not** part of this map — they are owned by the service and
  /// updated whenever somebody posts, so writing this map can never wipe the
  /// activity of a room that already has messages.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'name': name,
      'kind': kind,
      'branch': branch,
      'branchSlug': branchSlug,
      'semester': semester,
    };
  }

  bool get isGeneral => kind == kindGeneral;

  /// Short description shown under the room title.
  String get subtitle => isGeneral
      ? 'Everyone in Khudkibook'
      : '$branch · Semester $semester';
}
