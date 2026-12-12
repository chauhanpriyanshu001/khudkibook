import 'package:cloud_firestore/cloud_firestore.dart';

/// A single chat message — either a room message or a reply inside a thread.
///
/// The same shape is used for both so a reply renders with the same bubble as
/// a room message. The only difference is where the document lives:
/// `chat_rooms/{roomId}/messages/{id}` and
/// `chat_rooms/{roomId}/messages/{id}/replies/{id}`.
class ChatMessage {
  final String id;
  final String userId;
  final String username;
  final String text;
  final DateTime timestamp;
  final bool isDeleted;
  final String? deletedBy;

  /// How many replies hang off this message. Stored on the document so the
  /// room list can show "3 replies" without reading every thread.
  final int replyCount;

  /// Emoji → uids that reacted. Kept as a map on the document (instead of a
  /// subcollection per emoji) so the whole reaction summary of a room arrives
  /// with the message list itself — no N+1 reads while scrolling.
  final Map<String, List<String>> reactions;

  ChatMessage({
    required this.id,
    required this.userId,
    required this.username,
    required this.text,
    required this.timestamp,
    this.isDeleted = false,
    this.deletedBy,
    this.replyCount = 0,
    Map<String, List<String>>? reactions,
  }) : reactions = reactions ?? const <String, List<String>>{};

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return ChatMessage(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      username: data['username'] as String? ?? 'Anonymous',
      text: data['text'] as String? ?? '',
      timestamp: data['timestamp']?.toDate() ?? DateTime.now(),
      isDeleted: data['isDeleted'] as bool? ?? false,
      deletedBy: data['deletedBy'] as String?,
      replyCount: (data['replyCount'] as num?)?.toInt() ?? 0,
      reactions: _parseReactions(data['reactions']),
    );
  }

  static Map<String, List<String>> _parseReactions(Object? raw) {
    if (raw is! Map) return const <String, List<String>>{};
    final Map<String, List<String>> parsed = <String, List<String>>{};
    raw.forEach((Object? key, Object? value) {
      if (key is! String) return;
      if (value is List) {
        parsed[key] = value.whereType<String>().toList();
      }
    });
    return parsed;
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'userId': userId,
      'username': username,
      'text': text,
      'timestamp': FieldValue.serverTimestamp(),
      'isDeleted': isDeleted,
      'deletedBy': deletedBy,
      'replyCount': replyCount,
      'reactions': reactions,
    };
  }

  /// Text shown in the bubble — a removed message keeps its slot but says so.
  String get displayText => isDeleted ? 'This message was removed' : text;

  /// The reactions a student can leave, keyed by a storage-safe id.
  ///
  /// The ids are ASCII so they are always valid Firestore field names; the
  /// emoji is only the face the student sees.
  static const Map<String, String> reactionEmojis = <String, String>{
    'like': '👍',
    'love': '❤️',
    'help': '❓',
  };

  /// Reactions in a stable order (by count, then emoji) so the chips do not
  /// jump around while new people react.
  List<String> get sortedReactionKeys {
    final List<String> emojis = reactions.keys.toList()
      ..sort((String a, String b) {
        final int byCount = (reactions[b]?.length ?? 0).compareTo(
          reactions[a]?.length ?? 0,
        );
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return emojis;
  }

  int reactionCount(String emoji) => reactions[emoji]?.length ?? 0;

  bool hasReacted(String emoji, String uid) =>
      reactions[emoji]?.contains(uid) ?? false;

  /// Whether the given uid wrote this message.
  bool isMine(String? uid) => uid != null && uid.isNotEmpty && userId == uid;
}
