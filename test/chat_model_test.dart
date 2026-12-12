import 'package:flutter_test/flutter_test.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_room.dart';

void main() {
  group('ChatRoom', () {
    test('the batch room id is built from the branch slug and semester', () {
      final ChatRoom room = ChatRoom.batch(
        branchSlug: 'civil',
        branchName: 'Civil Engineering',
        semester: '3',
      );

      expect(room.id, 'batch_civil_sem3');
      expect(room.name, 'Civil Engineering · Sem 3');
      expect(room.kind, ChatRoom.kindBatch);
      expect(room.isGeneral, isFalse);
    });

    test('a batch room without details still gets a usable id', () {
      final ChatRoom room = ChatRoom.batch(
        branchSlug: '',
        branchName: '',
        semester: '',
      );

      expect(room.id, 'batch_it_sem1');
      expect(room.isGeneral, isFalse);
    });

    test('the general room is shared by everybody', () {
      const ChatRoom room = ChatRoom.general();

      expect(room.id, ChatRoom.generalId);
      expect(room.isGeneral, isTrue);
      expect(room.kind, ChatRoom.kindGeneral);
    });

    test('the room document never carries the activity fields', () {
      // The activity belongs to the service — writing the room description
      // must not wipe the last message of a busy room.
      final Map<String, dynamic> map = const ChatRoom.general().toMap();

      expect(map.containsKey('lastMessage'), isFalse);
      expect(map.containsKey('lastTimestamp'), isFalse);
      expect(map.containsKey('messageCount'), isFalse);
      expect(map['name'], 'General');
    });
  });

  group('ChatMessage', () {
    ChatMessage build({
      String id = 'm1',
      String userId = 'u1',
      String username = 'Riya',
      String text = 'Does anybody have the Unit 2 notes?',
      Map<String, List<String>> reactions = const <String, List<String>>{},
      int replyCount = 0,
      bool isDeleted = false,
    }) {
      return ChatMessage(
        id: id,
        userId: userId,
        username: username,
        text: text,
        timestamp: DateTime(2026, 3, 4, 14, 5),
        isDeleted: isDeleted,
        replyCount: replyCount,
        reactions: reactions,
      );
    }

    test('reactions are counted and attributed to a student', () {
      final ChatMessage message = build(
        reactions: <String, List<String>>{
          'like': <String>['u2', 'u3'],
          'help': <String>['u4'],
        },
      );

      expect(message.reactionCount('like'), 2);
      expect(message.reactionCount('love'), 0);
      expect(message.hasReacted('like', 'u3'), isTrue);
      expect(message.hasReacted('like', 'u9'), isFalse);
      expect(message.hasReacted('love', 'u2'), isFalse);
    });

    test('the reaction chips are ordered by how many students reacted', () {
      final ChatMessage message = build(
        reactions: <String, List<String>>{
          'like': <String>['u1'],
          'love': <String>['u2', 'u3'],
          'help': <String>['u4', 'u5', 'u6'],
        },
      );

      expect(
        message.sortedReactionKeys,
        <String>['help', 'love', 'like'],
      );
    });

    test('the reaction ids are safe to store as field names', () {
      expect(
        ChatMessage.reactionEmojis.keys.every(
          (String key) => RegExp(r'^[a-z_]+$').hasMatch(key),
        ),
        isTrue,
      );
    });

    test('a removed message keeps its slot but says it was removed', () {
      final ChatMessage message = build(isDeleted: true);

      expect(message.displayText, 'This message was removed');
      expect(message.text, 'Does anybody have the Unit 2 notes?');
    });

    test('a message knows who wrote it', () {
      final ChatMessage message = build(userId: 'u1');

      expect(message.isMine('u1'), isTrue);
      expect(message.isMine('u2'), isFalse);
      expect(message.isMine(null), isFalse);
      expect(message.isMine(''), isFalse);
    });

    test('the reply counter travels with the message', () {
      expect(build(replyCount: 3).replyCount, 3);
    });
  });
}
