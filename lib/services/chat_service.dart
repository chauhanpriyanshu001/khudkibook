import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/user_model.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const List<String> _bannedWords = [
    'spam', 'scam', 'hack', 'cheat', 'buy followers',
    'whatsapp', 'telegram', 'free money', 'click here',
  ];

  bool _containsBannedWords(String text) {
    final lower = text.toLowerCase();
    return _bannedWords.any((word) => lower.contains(word));
  }

  String _moderateMessage(String text) {
    String moderated = text;
    for (final word in _bannedWords) {
      final regex = RegExp(word, caseSensitive: false);
      moderated = moderated.replaceAllMapped(regex, (match) {
        return '*' * match.group(0)!.length;
      });
    }
    return moderated;
  }

  Stream<List<ChatMessage>> getMessages(String roomId) {
    return _firestore
        .collection('chat_rooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ChatMessage.fromFirestore(doc))
              .toList(),
        );
  }

  Future<void> sendMessage({
    required String roomId,
    required UserProfile user,
    required String text,
  }) async {
    if (text.trim().isEmpty) return;

    final isBanned = _containsBannedWords(text);
    final displayText = isBanned ? _moderateMessage(text) : text;

    await _firestore
        .collection('chat_rooms')
        .doc(roomId)
        .collection('messages')
        .add({
      'userId': user.uid,
      'username': user.username,
      'text': displayText,
      'timestamp': FieldValue.serverTimestamp(),
      'isDeleted': false,
    });

    await _firestore.collection('chat_rooms').doc(roomId).set({
      'lastMessage': displayText,
      'lastMessageBy': user.username,
      'lastTimestamp': FieldValue.serverTimestamp(),
      'name': roomId.replaceAll('_', ' ').toUpperCase(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteMessage(String roomId, String messageId, UserProfile user) async {
    if (!user.isAdmin) return;
    await _firestore
        .collection('chat_rooms')
        .doc(roomId)
        .collection('messages')
        .doc(messageId)
        .update({
      'isDeleted': true,
      'deletedBy': user.uid,
    });
  }

  Future<void> reportMessage(String roomId, String messageId, String reporterId) async {
    await _firestore.collection('reports').add({
      'roomId': roomId,
      'messageId': messageId,
      'reporterId': reporterId,
      'timestamp': FieldValue.serverTimestamp(),
      'resolved': false,
    });
  }

  Stream<List<Map<String, dynamic>>> getChatRooms() {
    return _firestore.collection('chat_rooms').snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => {'id': doc.id, ...doc.data()})
              .toList(),
        );
  }
}
