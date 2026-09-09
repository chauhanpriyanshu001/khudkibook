import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String userId;
  final String username;
  final String text;
  final DateTime timestamp;
  final bool isDeleted;
  final String? deletedBy;

  ChatMessage({
    required this.id,
    required this.userId,
    required this.username,
    required this.text,
    required this.timestamp,
    this.isDeleted = false,
    this.deletedBy,
  });

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ChatMessage(
      id: doc.id,
      userId: data['userId'] ?? '',
      username: data['username'] ?? 'Anonymous',
      text: data['text'] ?? '',
      timestamp: data['timestamp']?.toDate() ?? DateTime.now(),
      isDeleted: data['isDeleted'] ?? false,
      deletedBy: data['deletedBy'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'username': username,
      'text': text,
      'timestamp': FieldValue.serverTimestamp(),
      'isDeleted': isDeleted,
      'deletedBy': deletedBy,
    };
  }

  String get displayText => isDeleted ? 'This message was removed' : text;
}
