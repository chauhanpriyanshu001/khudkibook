import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/chat/chat_rooms_screen.dart';
import 'package:khudkibook/screens/chat/chat_thread_screen.dart';
import 'package:khudkibook/screens/chat/chat_widgets.dart';
import 'package:khudkibook/screens/chat/moderation_screen.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/chat_moderation.dart';
import 'package:khudkibook/services/chat_repository.dart';
import 'package:khudkibook/services/chat_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The community chat of one room.
///
/// Before: the chat was hard-wired to a single `general_chat` room, a message
/// had no reactions, no thread and no way to be reported, and the list stopped
/// at the newest 100 messages with no way to go further back.
///
/// After: the student picks a room (their own batch or the shared one), can
/// react, reply in a thread, report or remove a message, search what is
/// loaded and page back through the history.
class ChatScreen extends StatefulWidget {
  final bool embedded;

  /// Opens straight into this room. Empty → the student's own batch room.
  final String? roomId;

  /// Branch details of the signed-in student, used to build the batch room.
  final String branch;
  final String branchSlug;
  final String semester;

  /// Injected in tests; the app uses the Firestore backed [ChatService].
  final ChatRepository? repository;

  /// The signed-in student. When null the screen asks [AuthService] for it.
  final UserProfile? profile;

  const ChatScreen({
    super.key,
    this.embedded = false,
    this.roomId,
    this.branch = '',
    this.branchSlug = '',
    this.semester = '1',
    this.repository,
    this.profile,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  /// How many messages the live stream keeps in the room list.
  static const int _pageSize = 60;

  /// How many older messages one "load earlier" step fetches.
  static const int _olderPageSize = 40;

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _composerController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocus = FocusNode();

  late final ChatRepository _repository = widget.repository ?? ChatService();

  UserProfile? _userProfile;
  bool _sending = false;
  bool _searching = false;
  String _query = '';

  /// Rooms that exist in Firestore.
  List<ChatRoom> _rooms = <ChatRoom>[];
  ChatRoom? _activeRoom;
  AppState? _appState;
  String? _autoRoomId;

  /// The newest page of messages, straight from the live stream.
  ChatMessagePage? _page;

  /// Everything before that page, loaded page by page.
  List<ChatMessage> _older = <ChatMessage>[];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _loadingOlder = false;

  /// The last failure of the room list and of the message stream. They are
  /// kept apart: a broken room list must not hide a room that still works.
  Object? _roomsError;
  Object? _messagesError;

  /// Whether there is more history behind the oldest loaded message.
  bool _hasMore = false;

  StreamSubscription<List<ChatRoom>>? _roomsSub;
  StreamSubscription<ChatMessagePage>? _messagesSub;

  @override
  void initState() {
    super.initState();
    try {
      _appState = context.read<AppState>();
    } catch (_) {
      _appState = null;
    }
    _autoRoomId = _batchRoom().id;
    if (widget.profile != null) {
      _userProfile = widget.profile;
    } else {
      _loadUser();
    }
    _watchRooms();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      _appState = context.watch<AppState>();
    } catch (_) {
      _appState = null;
    }
    final String batchId = _batchRoom().id;
    final String? previous = _autoRoomId;
    _autoRoomId = batchId;
    if (previous == null || previous == batchId) return;
    if (widget.roomId != null && widget.roomId!.isNotEmpty) return;
    if (_activeRoom?.id == previous) _activateRoom(_batchRoom());
  }

  @override
  void dispose() {
    _roomsSub?.cancel();
    _messagesSub?.cancel();
    _searchController.dispose();
    _composerController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    UserProfile? profile;
    try {
      profile = await AuthService().getCurrentUserProfile();
    } catch (_) {
      // No Firebase session (or no app) — the student simply is not signed in.
      profile = null;
    }
    if (!mounted) return;
    setState(() => _userProfile = profile);
  }

  // -------------------------------------------------------------------------
  // Rooms
  // -------------------------------------------------------------------------

  /// The room of the batch the student is following.
  ChatRoom _batchRoom() {
    final AppState? state = _appState;
    return ChatRoom.batch(
      branchSlug: (state?.branchSlug.isNotEmpty ?? false)
          ? state!.branchSlug
          : widget.branchSlug,
      branchName:
          (state?.branch.isNotEmpty ?? false) ? state!.branch : widget.branch,
      semester: (state?.semester.isNotEmpty ?? false)
          ? state!.semester
          : widget.semester,
    );
  }

  void _watchRooms() {
    _roomsSub?.cancel();
    _roomsSub = _repository.watchRooms().listen(
      (List<ChatRoom> rooms) {
        if (!mounted) return;
        setState(() {
          _rooms = rooms;
          _roomsError = null;
        });
        _selectInitialRoom(rooms);
      },
      onError: (Object error) {
        debugPrint('Chat: room list failed: $error');
        if (!mounted) return;
        setState(() => _roomsError = error);
        // The rail still knows the shared room and the student's batch, so
        // open the batch room and let the message stream speak for itself.
        _selectInitialRoom(const <ChatRoom>[]);
      },
    );
  }

  void _selectInitialRoom(List<ChatRoom> rooms) {
    if (_activeRoom != null) return;

    final String? wanted = widget.roomId;
    if (wanted != null && wanted.isNotEmpty) {
      final ChatRoom? match = rooms.cast<ChatRoom?>().firstWhere(
            (ChatRoom? room) => room?.id == wanted,
            orElse: () => null,
          );
      _activateRoom(match ?? ChatRoom(id: wanted, name: 'Room'));
      return;
    }

    final ChatRoom batch = _batchRoom();
    _autoRoomId = batch.id;
    _activateRoom(batch);
  }

  /// Rooms offered in the rail: the shared room, the student's batch, then
  /// every other batch that already has a conversation.
  List<ChatRoom> _railRooms() {
    final List<ChatRoom> list = <ChatRoom>[];
    list.add(const ChatRoom.general());
    final ChatRoom batch = _batchRoom();
    if (!list.any((ChatRoom room) => room.id == batch.id)) list.add(batch);
    for (final ChatRoom room in _rooms) {
      if (room.isGeneral) continue;
      if (list.any((ChatRoom existing) => existing.id == room.id)) continue;
      list.add(room);
    }
    return list;
  }

  void _activateRoom(ChatRoom room) {
    if (_activeRoom?.id == room.id && _messagesSub != null) return;
    setState(() {
      _activeRoom = room;
      _older = <ChatMessage>[];
      _page = null;
      _cursor = null;
      _query = '';
      _searchController.clear();
    });
    unawaited(_repository.ensureRoom(room).catchError((Object error) {
      debugPrint('Chat: could not open room ${room.id}: $error');
    }));
    _subscribeToMessages(room.id);
  }

  // -------------------------------------------------------------------------
  // Messages
  // -------------------------------------------------------------------------

  void _subscribeToMessages(String roomId) {
    _messagesSub?.cancel();
    _messagesSub = _repository.watchMessages(roomId, limit: _pageSize).listen(
      (ChatMessagePage page) {
        if (!mounted) return;
        setState(() {
          _page = page;
          _messagesError = null;
          if (page.cursor != null && _older.isEmpty) _cursor = page.cursor;
          _hasMore = page.messages.length >= _pageSize;
        });
      },
      onError: (Object error) {
        debugPrint('Chat: messages of $roomId failed: $error');
        if (!mounted) return;
        setState(() => _messagesError = error);
      },
    );
  }

  /// Re-opens the live streams after a failure.
  void _retry() {
    final ChatRoom? room = _activeRoom;
    setState(() {
      _messagesError = null;
      _roomsError = null;
      _page = null;
    });
    if (room == null) {
      _selectInitialRoom(const <ChatRoom>[]);
    } else {
      _subscribeToMessages(room.id);
    }
    _watchRooms();
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder) return;
    final String? activeRoomId = _activeRoom?.id;
    final String roomId = activeRoomId ?? ChatRoom.generalId;
    setState(() => _loadingOlder = true);
    try {
      final ChatMessagePage page = await _repository.loadOlderMessages(
        roomId,
        cursor: _cursor,
        limit: _olderPageSize,
      );
      if (!mounted ||
          (activeRoomId != null && _activeRoom?.id != activeRoomId)) {
        return;
      }
      setState(() {
        final Set<String> known = <String>{
          ..._older.map((ChatMessage m) => m.id),
          ...?_page?.messages.map((ChatMessage m) => m.id),
        };
        final List<ChatMessage> fresh = page.messages
            .where((ChatMessage m) => known.add(m.id))
            .toList(growable: false);
        _older = <ChatMessage>[..._older, ...fresh];
        if (page.cursor != null) _cursor = page.cursor;
        _hasMore = page.messages.isNotEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not load older messages.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  /// Every loaded message, oldest first.
  List<ChatMessage> get _allMessages {
    final Map<String, ChatMessage> byId = <String, ChatMessage>{};
    final Map<String, int> order = <String, int>{};
    void remember(ChatMessage message) {
      if (byId.containsKey(message.id)) return;
      byId[message.id] = message;
      order[message.id] = order.length;
    }

    for (final ChatMessage message in _older.reversed) {
      remember(message);
    }
    for (final ChatMessage message
        in (_page?.messages ?? const <ChatMessage>[]).reversed) {
      remember(message);
    }
    final List<ChatMessage> messages = byId.values.toList()
      ..sort((ChatMessage a, ChatMessage b) {
        final int byTime = a.timestamp.compareTo(b.timestamp);
        if (byTime != 0) return byTime;
        return order[a.id]!.compareTo(order[b.id]!);
      });
    return messages;
  }

  /// The messages that match the search box.
  List<ChatMessage> get _visibleMessages {
    final List<ChatMessage> all = _allMessages;
    final String needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return all;
    return all
        .where(
          (ChatMessage message) =>
              message.text.toLowerCase().contains(needle) ||
              message.username.toLowerCase().contains(needle),
        )
        .toList();
  }

  // -------------------------------------------------------------------------
  // Actions
  // -------------------------------------------------------------------------

  Future<void> _send(String text) async {
    final ChatRoom? room = _activeRoom;
    final UserProfile? profile = _userProfile;
    if (room == null || profile == null || _sending) return;

    setState(() => _sending = true);
    try {
      await _repository.sendMessage(
        roomId: room.id,
        user: profile,
        text: text,
      );
      _scrollToBottom();
    } on ChatBlockedException catch (blocked) {
      if (!mounted) return;
      if (_composerController.text.isEmpty) _composerController.text = text;
      showAppSnack(
        context,
        blocked.message,
        icon: Icons.block_rounded,
        accent: AppColors.danger,
      );
    } catch (_) {
      if (!mounted) return;
      if (_composerController.text.isEmpty) _composerController.text = text;
      showAppSnack(
        context,
        'Could not send that message. Check your connection.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _toggleReaction(ChatMessage message, String key) async {
    final UserProfile? profile = _userProfile;
    final ChatRoom? room = _activeRoom;
    if (profile == null || room == null) return;
    try {
      await _repository.toggleReaction(
        roomId: room.id,
        messageId: message.id,
        uid: profile.uid,
        emoji: key,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not save that reaction.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _mute(ChatMessage message, Duration duration) async {
    final UserProfile? profile = _userProfile;
    if (profile == null) return;
    final bool confirmed =
        await confirmMuteUser(context, message.username, duration);
    if (!confirmed || !mounted) return;
    try {
      await _repository.muteUser(uid: message.userId, duration: duration);
      if (!mounted) return;
      showAppSnack(
        context,
        'Muted @${message.username}.',
        icon: Icons.volume_off_rounded,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not mute that student.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _report(ChatMessage message) async {
    final UserProfile? profile = _userProfile;
    final ChatRoom? room = _activeRoom;
    if (profile == null || room == null) return;
    try {
      await _repository.reportMessage(
        roomId: room.id,
        messageId: message.id,
        reporterId: profile.uid,
        text: message.text,
        authorId: message.userId,
        authorName: message.username,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        'Reported. A moderator will take a look.',
        icon: Icons.flag_rounded,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not report that message.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _delete(ChatMessage message) async {
    final UserProfile? profile = _userProfile;
    final ChatRoom? room = _activeRoom;
    if (profile == null || room == null) return;
    final bool confirmed = await confirmRemoveMessage(context);
    if (!confirmed || !mounted) return;
    try {
      await _repository.deleteMessage(
        roomId: room.id,
        messageId: message.id,
        user: profile,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not remove that message.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  void _openThread(ChatMessage message) {
    final ChatRoom? room = _activeRoom;
    if (room == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatThreadScreen(
          room: room,
          message: message,
          repository: _repository,
        ),
      ),
    );
  }

  Future<void> _openRooms() async {
    final ChatRoom? room = await Navigator.of(context).push<ChatRoom>(
      MaterialPageRoute<ChatRoom>(
        builder: (_) => ChatRoomsScreen(
          rooms: _railRooms(),
          activeRoomId: _activeRoom?.id ?? ChatRoom.generalId,
          repository: _repository,
        ),
      ),
    );
    if (room != null) _activateRoom(room);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: AppMotion.base,
          curve: AppMotion.curve,
        );
      }
    });
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _query = '';
        _searchController.clear();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      }
    });
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final ChatRoom room = _activeRoom ?? const ChatRoom.general();
    final bool signedIn = _userProfile != null;
    final DateTime? mutedUntil = _userProfile?.chatBannedUntil;
    final bool muted = mutedUntil != null && mutedUntil.isAfter(DateTime.now());
    final String? mutedHint =
        muted ? 'Muted until ${formatChatTime(mutedUntil)}' : null;

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        titleSpacing: widget.embedded ? AppSpacing.lg : null,
        title: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: context.brandGradient,
                ),
                borderRadius: AppRadius.all(AppRadius.sm),
              ),
              child: const AppIcon(
                Icons.forum_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    room.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.titleMedium,
                  ),
                  Text(
                    room.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        context.tt.labelSmall!.copyWith(color: context.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            icon: AppIcon(
              _searching ? Icons.search_off_rounded : Icons.search_rounded,
            ),
            tooltip: _searching ? 'Close search' : 'Search messages',
            onPressed: _toggleSearch,
          ),
          IconButton(
            icon: const AppIcon(Icons.forum_outlined),
            tooltip: 'All rooms',
            onPressed: _openRooms,
          ),
          if (_userProfile?.isAdmin ?? false)
            IconButton(
              icon: const AppIcon(Icons.admin_panel_settings_outlined),
              tooltip: 'Moderation queue',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ModerationScreen(
                      moderator: _userProfile!,
                      repository: _repository,
                    ),
                  ),
                );
              },
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Column(
        children: <Widget>[
          ChatRoomRail(
            rooms: _railRooms(),
            activeRoomId: room.id,
            onSelected: _activateRoom,
          ),
          if (_roomsError != null)
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: AppInlineNotice(
                message: 'The other rooms could not be listed right now. '
                    'Your own room still works.',
                icon: Icons.cloud_off_rounded,
                color: AppColors.warning,
              ),
            ),
          if (_searching) _buildSearchField(context),
          if (!signedIn) _buildSignInBanner(context),
          Expanded(child: _buildMessageList(context, room)),
          ChatComposer(
            enabled: signedIn && !muted,
            sending: _sending,
            disabledHint: mutedHint,
            controller: _composerController,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        onChanged: (String value) => setState(() => _query = value),
        style: context.tt.bodyMedium,
        decoration: InputDecoration(
          hintText: 'Search this room',
          prefixIcon: const AppIcon(Icons.search_rounded, size: 18),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const AppIcon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
          counterText: '',
          filled: true,
          fillColor: context.surfaceAlt,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          border: OutlineInputBorder(
            borderRadius: AppRadius.all(AppRadius.pill),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.all(AppRadius.pill),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.all(AppRadius.pill),
            borderSide: BorderSide(
              color: context.cs.primary.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignInBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brandSoft.withValues(alpha: 0.12),
        borderRadius: AppRadius.all(AppRadius.md),
      ),
      child: Row(
        children: <Widget>[
          const AppIcon(
            Icons.login_rounded,
            size: 18,
            color: AppColors.brandSoft,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Sign in to join the conversation.',
              style:
                  context.tt.bodySmall!.copyWith(color: context.cs.onSurface),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList(BuildContext context, ChatRoom room) {
    final Object? error = _messagesError;
    if (error != null) return ChatErrorState(error: error, onRetry: _retry);

    if (_page == null) return const _ChatSkeleton();

    final List<ChatMessage> messages = _visibleMessages;
    final bool searching = _query.trim().isNotEmpty;

    if (messages.isEmpty) {
      if (searching) {
        return AppEmptyState(
          icon: Icons.search_off_rounded,
          title: 'No matches',
          subtitle: _hasMore
              ? 'Nothing in the loaded messages matches “$_query”. '
                  'Load earlier messages to search further back.'
              : 'Nothing in this room matches “$_query”.',
          actionLabel: _hasMore ? 'Load earlier messages' : null,
          actionIcon: Icons.history_rounded,
          onAction: _hasMore ? _loadOlder : null,
        );
      }
      return const AppEmptyState(
        icon: Icons.forum_outlined,
        title: 'No messages yet',
        subtitle: 'Be the first to say hi — ask a doubt, share a shortcut '
            'or post an answer.',
      );
    }

    final UserProfile? profile = _userProfile;
    final bool isAdmin = profile?.isAdmin ?? false;

    return ListView.builder(
      key: const ValueKey<String>('chat-message-list'),
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      itemCount: messages.length + 1,
      itemBuilder: (BuildContext context, int index) {
        // The last item sits at the top of the reversed list.
        if (index == messages.length) {
          return _buildLoadOlder(context);
        }
        final ChatMessage message = messages[messages.length - 1 - index];
        final bool isMine = message.isMine(profile?.uid);
        return RepaintBoundary(
          child: ChatBubble(
            message: message,
            isMine: isMine,
            currentUid: profile?.uid,
            onOpenThread:
                message.replyCount > 0 ? () => _openThread(message) : null,
            onReaction: (String key) => _toggleReaction(message, key),
            onLongPress: () => showChatMessageActions(
              context,
              message: message,
              isMine: isMine,
              isAdmin: isAdmin,
              onReply: () => _openThread(message),
              onReact: (String key) => _toggleReaction(message, key),
              onCopy: () async {
                await copyChatText(message.text);
                if (!context.mounted) return;
                showAppSnack(
                  context,
                  'Copied to clipboard.',
                  icon: Icons.copy_rounded,
                );
              },
              onReport: () => _report(message),
              onDelete: () => _delete(message),
              onMute: isAdmin ? (Duration d) => _mute(message, d) : null,
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoadOlder(BuildContext context) {
    if (!_hasMore) return const SizedBox.shrink();
    if (_loadingOlder) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Center(
        child: TextButton.icon(
          onPressed: _loadOlder,
          icon: const AppIcon(Icons.history_rounded, size: 16),
          label: const Text('Load earlier messages'),
        ),
      ),
    );
  }
}

class _ChatSkeleton extends StatelessWidget {
  const _ChatSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      itemBuilder: (BuildContext context, int index) {
        final bool isRight = index.isEven;
        return Align(
          alignment: isRight ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.lg),
            width: MediaQuery.sizeOf(context).width * 0.55,
            decoration: BoxDecoration(
              color: context.cs.surface,
              borderRadius: AppRadius.all(AppRadius.lg),
            ),
            child: const Skeleton(
              width: double.infinity,
              height: 14,
              borderRadius: 6,
            ),
          ),
        );
      },
    );
  }
}
