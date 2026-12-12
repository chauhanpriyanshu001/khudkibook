import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_report.dart';
import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/chat/chat_screen.dart';
import 'package:khudkibook/screens/chat/moderation_screen.dart';
import 'package:khudkibook/screens/chat/chat_widgets.dart';
import 'package:khudkibook/services/chat_repository.dart';
import 'package:khudkibook/theme/app_theme.dart';

/// An in-memory stand-in for the Firestore backed chat.
///
/// The screens only talk to [ChatRepository], so the whole community chat can
/// be driven from a test without a live project.
class FakeChatRepository implements ChatRepository {
  FakeChatRepository({List<ChatRoom>? rooms}) {
    _rooms.addAll(rooms ?? <ChatRoom>[]);
  }

  final List<ChatRoom> _rooms = <ChatRoom>[];
  final Map<String, List<ChatMessage>> _messages =
      <String, List<ChatMessage>>{};
  final Map<String, List<ChatMessage>> _olderPages =
      <String, List<ChatMessage>>{};
  final Map<String, List<ChatMessage>> _replies = <String, List<ChatMessage>>{};
  final Map<String, StreamController<ChatMessagePage>> _controllers =
      <String, StreamController<ChatMessagePage>>{};

  /// Everything the screen asked the backend to do.
  final List<String> sentMessages = <String>[];
  final List<String> toggledReactions = <String>[];
  final List<String> reportedMessages = <String>[];
  final List<String> deletedMessages = <String>[];
  final List<String> deletedReplies = <String>[];
  final List<String> resolvedReports = <String>[];
  final List<String> mutedUsers = <String>[];
  final List<ChatReport> reports = <ChatReport>[];
  int olderLoads = 0;

  /// When set, the message stream fails with this error instead of loading.
  Object? messageFailure;

  void seed(String roomId, List<ChatMessage> messages) {
    _messages[roomId] = List<ChatMessage>.from(messages);
  }

  /// The messages one "load earlier" step returns.
  void seedOlder(String roomId, List<ChatMessage> messages) {
    _olderPages[roomId] = List<ChatMessage>.from(messages);
  }

  void seedReplies(String roomId, String messageId, List<ChatMessage> replies) {
    _replies['$roomId/$messageId'] = List<ChatMessage>.from(replies);
  }

  void addRoom(ChatRoom room) => _rooms.add(room);

  @override
  Stream<List<ChatRoom>> watchRooms() async* {
    yield List<ChatRoom>.from(_rooms);
    yield* _roomsController.stream;
  }

  final StreamController<List<ChatRoom>> _roomsController =
      StreamController<List<ChatRoom>>.broadcast();

  void publishRooms(List<ChatRoom> rooms) {
    _rooms
      ..clear()
      ..addAll(rooms);
    _roomsController.add(rooms);
  }

  @override
  Stream<ChatMessagePage> watchMessages(String roomId,
      {int limit = 60}) async* {
    final Object? failure = messageFailure;
    if (failure != null) throw failure;
    final StreamController<ChatMessagePage> controller =
        _controllers.putIfAbsent(
      roomId,
      () => StreamController<ChatMessagePage>.broadcast(),
    );
    yield _pageFor(roomId, limit: limit);
    yield* controller.stream;
  }

  @override
  Future<ChatMessagePage> loadOlderMessages(
    String roomId, {
    DocumentSnapshot<Map<String, dynamic>>? cursor,
    int limit = 40,
  }) async {
    olderLoads += 1;
    final List<ChatMessage> older =
        _olderPages.remove(roomId) ?? <ChatMessage>[];
    return ChatMessagePage(messages: older);
  }

  @override
  Stream<List<ChatMessage>> watchReplies(
    String roomId,
    String messageId, {
    int limit = 100,
  }) async* {
    yield List<ChatMessage>.from(
      _replies['$roomId/$messageId'] ?? <ChatMessage>[],
    );
  }

  @override
  Future<void> ensureRoom(ChatRoom room) async {
    if (!_rooms.any((ChatRoom existing) => existing.id == room.id)) {
      _rooms.add(room);
    }
  }

  @override
  Future<void> sendMessage({
    required String roomId,
    required UserProfile user,
    required String text,
  }) async {
    sentMessages.add(text);
    final ChatMessage message = ChatMessage(
      id: 'm${sentMessages.length}',
      userId: user.uid,
      username: user.username,
      text: text,
      timestamp: DateTime.now(),
    );
    _messages.putIfAbsent(roomId, () => <ChatMessage>[]).insert(0, message);
    _publish(roomId);
  }

  @override
  Future<void> sendReply({
    required String roomId,
    required String messageId,
    required UserProfile user,
    required String text,
  }) async {}

  @override
  Future<void> toggleReaction({
    required String roomId,
    required String messageId,
    required String uid,
    required String emoji,
  }) async {
    toggledReactions.add(emoji);
  }

  @override
  Future<void> deleteMessage({
    required String roomId,
    required String messageId,
    required UserProfile user,
  }) async {
    deletedMessages.add(messageId);
  }

  @override
  Future<void> deleteReply({
    required String roomId,
    required String messageId,
    required String replyId,
    required UserProfile user,
  }) async {
    deletedReplies.add(replyId);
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
    reportedMessages.add(messageId);
  }

  @override
  Stream<List<ChatReport>> watchReports() async* {
    yield List<ChatReport>.from(reports);
  }

  @override
  Future<void> resolveReport({
    required String reportId,
    required String by,
    required bool removed,
  }) async {
    resolvedReports.add('$reportId:${removed ? 'removed' : 'dismissed'}');
  }

  @override
  Future<void> muteUser(
      {required String uid, required Duration duration}) async {
    mutedUsers.add(uid);
  }

  void _publish(String roomId) {
    final StreamController<ChatMessagePage>? controller = _controllers[roomId];
    controller?.add(_pageFor(roomId));
  }

  ChatMessagePage _pageFor(String roomId, {int limit = 60}) {
    final List<ChatMessage> messages =
        List<ChatMessage>.from(_messages[roomId] ?? <ChatMessage>[]);
    return ChatMessagePage(
      messages: messages.take(limit).toList(),
    );
  }
}

ChatMessage _message({
  required String id,
  required String text,
  String username = 'Riya',
  String userId = 'u1',
  Map<String, List<String>> reactions = const <String, List<String>>{},
  int replyCount = 0,
}) {
  return ChatMessage(
    id: id,
    userId: userId,
    username: username,
    text: text,
    timestamp: DateTime(2026, 3, 4, 14, 5),
    reactions: reactions,
    replyCount: replyCount,
  );
}

void main() {
  final UserProfile student = UserProfile(
    uid: 'u1',
    username: 'Riya',
    email: 'riya@example.com',
  );

  Future<void> pumpChat(
    WidgetTester tester,
    FakeChatRepository repository, {
    UserProfile? profile,
    bool signedIn = true,
    String roomId = ChatRoom.generalId,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ChatScreen(
          repository: repository,
          profile: signedIn ? (profile ?? student) : null,
          roomId: roomId,
          branch: 'Civil Engineering',
          branchSlug: 'civil',
          semester: '3',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();
  }

  group('moderation', () {
    final UserProfile moderator = UserProfile(
      uid: 'mod1',
      username: 'Mod',
      email: 'mod@example.com',
      isAdmin: true,
    );

    FakeChatRepository repositoryWithReports() {
      final FakeChatRepository repository = FakeChatRepository()
        ..reports.addAll(<ChatReport>[
          ChatReport(
            id: 'r1',
            roomId: ChatRoom.generalId,
            messageId: 'm1',
            reporterId: 'u2',
            authorId: 'u3',
            authorName: 'Spammer',
            text: 'buy followers now',
            timestamp: DateTime(2026, 3, 4, 10),
          ),
          ChatReport(
            id: 'r2',
            roomId: 'batch_it_sem3',
            messageId: 'm2',
            reporterId: 'u4',
            authorId: 'u5',
            authorName: 'Troll',
            text: 'you are silly',
            timestamp: DateTime(2026, 3, 4, 11),
          ),
        ]);
      return repository;
    }

    Future<void> pumpModeration(
      WidgetTester tester,
      FakeChatRepository repository,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: ModerationScreen(
            moderator: moderator,
            repository: repository,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
    }

    testWidgets('the queue shows what was reported',
        (WidgetTester tester) async {
      await pumpModeration(tester, repositoryWithReports());

      expect(find.text('2 waiting for a decision.'), findsOneWidget);
      expect(find.text('“buy followers now”'), findsOneWidget);
      expect(find.text('@Spammer · General'), findsOneWidget);
      expect(find.text('Reported by u2'), findsOneWidget);
    });

    testWidgets('a report can be dismissed', (WidgetTester tester) async {
      final FakeChatRepository repository = repositoryWithReports();
      await pumpModeration(tester, repository);

      await tester.tap(find.text('Dismiss').first);
      await tester.pumpAndSettle();

      expect(repository.resolvedReports, contains('r1:dismissed'));
      expect(repository.deletedMessages, isEmpty);
    });

    testWidgets('a reported message can be removed',
        (WidgetTester tester) async {
      final FakeChatRepository repository = repositoryWithReports();
      await pumpModeration(tester, repository);

      await tester.tap(find.text('Remove').first);
      await tester.pumpAndSettle();
      expect(find.text('Remove this message?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Remove'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.deletedMessages, contains('m1'));
      expect(repository.resolvedReports, contains('r1:removed'));
    });

    testWidgets('a reported reply is removed from its thread',
        (WidgetTester tester) async {
      final FakeChatRepository repository = FakeChatRepository()
        ..reports.add(
          ChatReport(
            id: 'r3',
            roomId: ChatRoom.generalId,
            messageId: 'reply1',
            parentId: 'm1',
            reporterId: 'u2',
            authorId: 'u3',
            authorName: 'Reply writer',
            text: 'offending reply',
            timestamp: DateTime(2026, 3, 4, 12),
          ),
        );
      await pumpModeration(tester, repository);

      await tester.tap(find.text('Remove').first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Remove'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.deletedMessages, isEmpty);
      expect(repository.deletedReplies, <String>['reply1']);
    });

    testWidgets('the author of a report can be muted',
        (WidgetTester tester) async {
      final FakeChatRepository repository = repositoryWithReports();
      await pumpModeration(tester, repository);

      await tester.tap(find.text('Mute').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mute 24 hours'));
      await tester.pumpAndSettle();
      expect(find.text('Mute @Spammer?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Mute'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.mutedUsers, contains('u3'));
    });
  });

  testWidgets('a muted student sees why the composer is closed',
      (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository();
    final UserProfile muted = UserProfile(
      uid: 'u1',
      username: 'Riya',
      email: 'riya@example.com',
      chatBannedUntil: DateTime.now().add(const Duration(days: 1)),
    );

    await pumpChat(tester, repository, profile: muted);

    expect(find.textContaining('Muted until'), findsOneWidget);
  });

  testWidgets('the room shows the newest message', (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository(
      rooms: <ChatRoom>[const ChatRoom.general()],
    );
    repository.seed(ChatRoom.generalId, <ChatMessage>[
      _message(id: 'm1', text: 'Does anybody have the Unit 2 notes?'),
      _message(
          id: 'm2', text: 'I uploaded them in the library.', username: 'Dev'),
    ]);

    await pumpChat(tester, repository);

    expect(find.text('Does anybody have the Unit 2 notes?'), findsOneWidget);
    expect(find.text('I uploaded them in the library.'), findsOneWidget);
  });

  testWidgets('a blocked room explains the rules instead of a dead error',
      (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository()
      ..messageFailure = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing or insufficient permissions.',
      );

    await pumpChat(tester, repository);

    expect(find.text('The chat is not published yet'), findsOneWidget);
    expect(find.textContaining('firestore.rules'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    // The rail still offers the rooms, so the screen is not a dead end.
    expect(find.byType(ChatRoomRail), findsOneWidget);
  });

  testWidgets('the room rail offers the shared room and the own batch',
      (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository();

    await pumpChat(tester, repository);

    expect(find.byType(ChatRoomRail), findsOneWidget);
    expect(find.text('General'), findsOneWidget);
    expect(find.text('Civil Engineering · Sem 3'), findsOneWidget);
  });

  testWidgets('searching filters the loaded messages',
      (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository(
      rooms: <ChatRoom>[const ChatRoom.general()],
    );
    repository.seed(ChatRoom.generalId, <ChatMessage>[
      _message(id: 'm1', text: 'Does anybody have the Unit 2 notes?'),
      _message(id: 'm2', text: 'Exam starts on Monday.', username: 'Dev'),
    ]);

    await pumpChat(tester, repository);

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Monday');
    await tester.pumpAndSettle();

    expect(find.text('Exam starts on Monday.'), findsOneWidget);
    expect(find.text('Does anybody have the Unit 2 notes?'), findsNothing);
  });

  testWidgets('older messages can be loaded', (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository(
      rooms: <ChatRoom>[const ChatRoom.general()],
    );
    // A full page means there is more history behind it.
    repository.seed(ChatRoom.generalId, <ChatMessage>[
      for (int i = 0; i < 60; i++) _message(id: 'm$i', text: 'Message $i'),
    ]);
    repository.seedOlder(ChatRoom.generalId, <ChatMessage>[
      _message(id: 'old', text: 'A much older message'),
    ]);

    await pumpChat(tester, repository);

    expect(find.text('A much older message'), findsNothing);

    // The button sits at the top of the history, so scroll up to it.
    await tester.scrollUntilVisible(
      find.text('Load earlier messages'),
      400,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey<String>('chat-message-list')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Load earlier messages'));
    await tester.pumpAndSettle();

    expect(repository.olderLoads, 1);
    expect(find.text('A much older message'), findsOneWidget);
    expect(find.text('The newest message'), findsNothing);
  });

  testWidgets('a message can be sent', (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository(
      rooms: <ChatRoom>[const ChatRoom.general()],
    );

    await pumpChat(tester, repository);

    await tester.enterText(find.byType(TextField).last, 'Anyone free at 5?');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(repository.sentMessages, <String>['Anyone free at 5?']);
    expect(find.text('Anyone free at 5?'), findsOneWidget);
  });

  testWidgets('a reaction is sent to the backend', (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository(
      rooms: <ChatRoom>[const ChatRoom.general()],
    );
    repository.seed(ChatRoom.generalId, <ChatMessage>[
      _message(
        id: 'm1',
        text: 'Here are the notes.',
        reactions: <String, List<String>>{
          'like': <String>['u2'],
        },
      ),
    ]);

    await pumpChat(tester, repository);

    await tester.tap(find.text('👍'));
    await tester.pumpAndSettle();

    expect(repository.toggledReactions, <String>['like']);
  });

  testWidgets('a signed out student cannot post', (WidgetTester tester) async {
    final FakeChatRepository repository = FakeChatRepository(
      rooms: <ChatRoom>[const ChatRoom.general()],
    );

    await pumpChat(tester, repository, signedIn: false);

    expect(find.text('Sign in to join the conversation.'), findsOneWidget);
    expect(repository.sentMessages, isEmpty);
  });
}
