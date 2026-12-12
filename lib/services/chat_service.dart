import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_report.dart';
import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/chat_moderation.dart';
import 'package:khudkibook/services/chat_repository.dart';

/// Firestore backed community chat.
///
/// The data lives in three places:
/// * `chat_rooms/{roomId}` — the room itself (name, kind, last activity).
/// * `chat_rooms/{roomId}/messages/{id}` — room messages.
/// * `chat_rooms/{roomId}/messages/{id}/replies/{id}` — replies to a message.
///
/// Replies live in a **subcollection** instead of a `parentId` field so the
/// room query stays a single-collection `orderBy` (no composite index, no
/// `== null` filtering) and every thread is read with the same cheap query.
class ChatService implements ChatRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _rooms = 'chat_rooms';
  static const String _messages = 'messages';
  static const String _replies = 'replies';
  static const String _reports = 'reports';
  static const String _users = 'users';

  /// Screens the text before it is stored.
  ///
  /// Insults and spam are hidden, the message is still posted. Explicit
  /// abuse is refused outright — it never reaches the chat.
  static String screened(String text) {
    final ChatModerationResult result = ChatModeration.screen(text);
    if (result.isBlocked) throw ChatBlockedException(result.words);
    return result.text;
  }

  /// The text as it would be posted. Exposed so the UI can preview it.
  String moderate(String text) => ChatModeration.screen(text).text;

  @override
  Stream<ChatMessagePage> watchMessages(String roomId, {int limit = 60}) {
    return _messagesQuery(roomId, limit: limit).snapshots().map(
      (QuerySnapshot<Map<String, dynamic>> snapshot) =>
          _toPage(snapshot),
    );
  }

  @override
  Future<ChatMessagePage> loadOlderMessages(
    String roomId, {
    DocumentSnapshot<Map<String, dynamic>>? cursor,
    int limit = 40,
  }) async {
    Query<Map<String, dynamic>> query = _messagesQuery(roomId, limit: limit);
    if (cursor != null) {
      query = query.startAfterDocument(cursor);
    }
    final QuerySnapshot<Map<String, dynamic>> snapshot = await query.get();
    return _toPage(snapshot);
  }

  @override
  Stream<List<ChatMessage>> watchReplies(
    String roomId,
    String messageId, {
    int limit = 100,
  }) {
    return _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .doc(messageId)
        .collection(_replies)
        .orderBy('timestamp')
        .limit(limit)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot.docs
              .map(ChatMessage.fromFirestore)
              .toList(),
        );
  }

  @override
  Stream<List<ChatRoom>> watchRooms() {
    return _firestore
        .collection(_rooms)
        .orderBy('lastTimestamp', descending: true)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snapshot) =>
              snapshot.docs.map(ChatRoom.fromFirestore).toList(),
        );
  }

  @override
  Future<void> ensureRoom(ChatRoom room) async {
    await _firestore.collection(_rooms).doc(room.id).set(
      room.toMap(),
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> sendMessage({
    required String roomId,
    required UserProfile user,
    required String text,
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final String displayText = screened(trimmed);
    await _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .add(<String, dynamic>{
          'userId': user.uid,
          'username': user.username,
          'text': displayText,
          'timestamp': FieldValue.serverTimestamp(),
          'isDeleted': false,
          'replyCount': 0,
          'reactions': <String, List<String>>{},
        });

    await _touchRoom(roomId, displayText, user.username);
  }

  @override
  Future<void> sendReply({
    required String roomId,
    required String messageId,
    required UserProfile user,
    required String text,
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final String displayText = screened(trimmed);
    final DocumentReference<Map<String, dynamic>> parent = _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .doc(messageId);

    await parent.collection(_replies).add(<String, dynamic>{
      'userId': user.uid,
      'username': user.username,
      'text': displayText,
      'timestamp': FieldValue.serverTimestamp(),
      'isDeleted': false,
    });

    await parent.update(<String, dynamic>{
      'replyCount': FieldValue.increment(1),
    });
    await _touchRoom(roomId, displayText, user.username);
  }

  @override
  Future<void> toggleReaction({
    required String roomId,
    required String messageId,
    required String uid,
    required String emoji,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref = _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .doc(messageId);

    await _firestore.runTransaction((Transaction transaction) async {
      final DocumentSnapshot<Map<String, dynamic>> snapshot =
          await transaction.get(ref);
      final Map<String, List<String>> reactions = _readReactions(
        snapshot.data()?['reactions'],
      );
      final List<String> uids = reactions[emoji] ?? <String>[];
      if (uids.contains(uid)) {
        uids.remove(uid);
        if (uids.isEmpty) {
          reactions.remove(emoji);
        } else {
          reactions[emoji] = uids;
        }
      } else {
        uids.add(uid);
        reactions[emoji] = uids;
      }
      transaction.update(ref, <String, dynamic>{'reactions': reactions});
    });
  }

  @override
  Future<void> deleteMessage({
    required String roomId,
    required String messageId,
    required UserProfile user,
  }) async {
    await _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .doc(messageId)
        .update(<String, dynamic>{
      'isDeleted': true,
      'deletedBy': user.uid,
    });
  }

  @override
  Future<void> deleteReply({
    required String roomId,
    required String messageId,
    required String replyId,
    required UserProfile user,
  }) async {
    await _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .doc(messageId)
        .collection(_replies)
        .doc(replyId)
        .update(<String, dynamic>{
      'isDeleted': true,
      'deletedBy': user.uid,
    });
  }

  @override
  Future<void> reportMessage({
    required String roomId,
    required String messageId,
    String? parentId,
    required String reporterId,
    String? text,
    String? authorId,
    String? authorName,
  }) async {
    await _firestore.collection(_reports).add(<String, dynamic>{
      'roomId': roomId,
      'messageId': messageId,
      if (parentId != null) 'parentId': parentId,
      'reporterId': reporterId,
      'authorId': authorId ?? '',
      'authorName': authorName ?? '',
      'text': text ?? '',
      'timestamp': FieldValue.serverTimestamp(),
      'resolved': false,
    });
  }

  @override
  Stream<List<ChatReport>> watchReports() {
    // Filtering on `resolved` would need a composite index with the sort;
    // the queue is small enough to filter in the client instead.
    return _firestore
        .collection(_reports)
        .orderBy('timestamp', descending: true)
        .limit(200)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snapshot) =>
              snapshot.docs.map(ChatReport.fromFirestore).toList(),
        );
  }

  @override
  Future<void> resolveReport({
    required String reportId,
    required String by,
    required bool removed,
  }) async {
    await _firestore.collection(_reports).doc(reportId).update(<String, dynamic>{
      'resolved': true,
      'resolvedBy': by,
      'resolvedAt': FieldValue.serverTimestamp(),
      'action': removed ? 'removed' : 'dismissed',
    });
  }

  @override
  Future<void> muteUser({
    required String uid,
    required Duration duration,
  }) async {
    await _firestore.collection(_users).doc(uid).update(<String, dynamic>{
      'chatBannedUntil': Timestamp.fromDate(DateTime.now().add(duration)),
    });
  }

  Query<Map<String, dynamic>> _messagesQuery(String roomId, {required int limit}) {
    return _firestore
        .collection(_rooms)
        .doc(roomId)
        .collection(_messages)
        .orderBy('timestamp', descending: true)
        .limit(limit);
  }

  ChatMessagePage _toPage(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final List<ChatMessage> messages = snapshot.docs
        .map(ChatMessage.fromFirestore)
        .toList();
    return ChatMessagePage(
      messages: messages,
      cursor: snapshot.docs.isEmpty ? null : snapshot.docs.last,
    );
  }

  Map<String, List<String>> _readReactions(Object? raw) {
    if (raw is! Map) return <String, List<String>>{};
    final Map<String, List<String>> parsed = <String, List<String>>{};
    raw.forEach((Object? key, Object? value) {
      if (key is! String) return;
      if (value is List) {
        parsed[key] = value.whereType<String>().toList();
      }
    });
    return parsed;
  }

  Future<void> _touchRoom(
    String roomId,
    String text,
    String username,
  ) async {
    await _firestore.collection(_rooms).doc(roomId).set(<String, dynamic>{
      'lastMessage': text,
      'lastMessageBy': username,
      'lastTimestamp': FieldValue.serverTimestamp(),
      'messageCount': FieldValue.increment(1),
    }, SetOptions(merge: true));
  }
}
