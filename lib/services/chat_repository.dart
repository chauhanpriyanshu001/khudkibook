import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_report.dart';
import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/models/user_model.dart';

/// One page of room messages plus the cursor needed to ask for older ones.
class ChatMessagePage {
  /// Newest first — the chat list renders reversed.
  final List<ChatMessage> messages;

  /// The oldest document of this page. Passing it back to
  /// [ChatRepository.loadOlderMessages] returns the page before it.
  final DocumentSnapshot<Map<String, dynamic>>? cursor;

  const ChatMessagePage({required this.messages, this.cursor});
}

/// Everything the community chat needs from a backend.
///
/// The screens talk to this interface instead of Firestore directly, so the
/// UI can be tested without a live project and the storage layer can be
/// swapped without touching a widget.
abstract class ChatRepository {
  /// Live stream of the newest messages in a room.
  Stream<ChatMessagePage> watchMessages(String roomId, {int limit});

  /// One page of older messages, older than [cursor].
  Future<ChatMessagePage> loadOlderMessages(
    String roomId, {
    DocumentSnapshot<Map<String, dynamic>>? cursor,
    int limit,
  });

  /// Live stream of the replies of one message.
  Stream<List<ChatMessage>> watchReplies(
    String roomId,
    String messageId, {
    int limit,
  });

  /// Live list of every room that has been created.
  Stream<List<ChatRoom>> watchRooms();

  /// Creates the room document if it does not exist yet.
  Future<void> ensureRoom(ChatRoom room);

  /// Posts a message to a room.
  Future<void> sendMessage({
    required String roomId,
    required UserProfile user,
    required String text,
  });

  /// Replies to a message, inside that message's thread.
  Future<void> sendReply({
    required String roomId,
    required String messageId,
    required UserProfile user,
    required String text,
  });

  /// Adds or removes the reaction of [uid] for [emoji].
  Future<void> toggleReaction({
    required String roomId,
    required String messageId,
    required String uid,
    required String emoji,
  });

  /// Removes a message. Allowed for its author and for moderators.
  Future<void> deleteMessage({
    required String roomId,
    required String messageId,
    required UserProfile user,
  });

  /// Removes a reply. Allowed for its author and for moderators.
  Future<void> deleteReply({
    required String roomId,
    required String messageId,
    required String replyId,
    required UserProfile user,
  });

  /// Flags a message for the moderators.
  ///
  /// [text], [authorId] and [authorName] are copied into the report so the
  /// moderator queue can show the evidence without reading the message again.
  Future<void> reportMessage({
    required String roomId,
    required String messageId,
    String? parentId,
    required String reporterId,
    String? text,
    String? authorId,
    String? authorName,
  });

  /// Live moderation queue, newest first. Includes closed reports.
  Stream<List<ChatReport>> watchReports();

  /// Closes a report. [removed] records whether the message was taken down.
  Future<void> resolveReport({
    required String reportId,
    required String by,
    required bool removed,
  });

  /// Blocks a student from posting for [duration].
  Future<void> muteUser({required String uid, required Duration duration});
}
