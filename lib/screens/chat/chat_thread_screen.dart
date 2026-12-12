import 'dart:async';

import 'package:flutter/material.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/chat/chat_widgets.dart';
import 'package:khudkibook/services/chat_moderation.dart';
import 'package:khudkibook/services/chat_repository.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The thread hanging off one message.
///
/// Replies live in a subcollection of the message, so opening a thread reads
/// exactly the replies of that message — the room list never has to fetch
/// them all.
class ChatThreadScreen extends StatefulWidget {
  final ChatRoom room;
  final ChatMessage message;
  final ChatRepository repository;

  /// The signed-in student. When null the screen asks [AuthService] for it.
  final UserProfile? profile;

  const ChatThreadScreen({
    super.key,
    required this.room,
    required this.message,
    required this.repository,
    this.profile,
  });

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final TextEditingController _composerController = TextEditingController();
  StreamSubscription<List<ChatMessage>>? _subscription;
  List<ChatMessage> _replies = <ChatMessage>[];
  UserProfile? _profile;
  bool _sending = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (widget.profile != null) {
      _profile = widget.profile;
    } else {
      _loadProfile();
    }
    _watchReplies();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _composerController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final UserProfile? profile = await loadChatProfile();
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  void _watchReplies() {
    _subscription?.cancel();
    _subscription = widget.repository
        .watchReplies(widget.room.id, widget.message.id)
        .listen(
      (List<ChatMessage> replies) {
        if (!mounted) return;
        setState(() {
          _replies = replies;
          _error = null;
        });
      },
      onError: (Object error) {
        debugPrint('Chat thread: replies failed: $error');
        if (!mounted) return;
        setState(() => _error = error);
      },
    );
  }

  Future<void> _send(String text) async {
    final UserProfile? profile = _profile;
    if (profile == null || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.repository.sendReply(
        roomId: widget.room.id,
        messageId: widget.message.id,
        user: profile,
        text: text,
      );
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
        'Could not post that reply.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteReply(ChatMessage reply) async {
    final UserProfile? profile = _profile;
    if (profile == null) return;
    final bool confirmed = await confirmRemoveMessage(context);
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.deleteReply(
        roomId: widget.room.id,
        messageId: widget.message.id,
        replyId: reply.id,
        user: profile,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not remove that reply.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _reportReply(ChatMessage reply) async {
    final UserProfile? profile = _profile;
    if (profile == null) return;
    try {
      await widget.repository.reportMessage(
        roomId: widget.room.id,
        messageId: reply.id,
        parentId: widget.message.id,
        reporterId: profile.uid,
        text: reply.text,
        authorId: reply.userId,
        authorName: reply.username,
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
        'Could not report that reply.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _mute(ChatMessage reply, Duration duration) async {
    final UserProfile? profile = _profile;
    if (profile == null) return;
    final bool confirmed =
        await confirmMuteUser(context, reply.username, duration);
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.muteUser(uid: reply.userId, duration: duration);
      if (!mounted) return;
      showAppSnack(
        context,
        'Muted @${reply.username}.',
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

  @override
  Widget build(BuildContext context) {
    final bool signedIn = _profile != null;
    final DateTime? mutedUntil = _profile?.chatBannedUntil;
    final bool muted =
        mutedUntil != null && mutedUntil.isAfter(DateTime.now());
    final String? mutedHint =
        muted ? 'Muted until ${formatChatTime(mutedUntil)}' : null;

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Thread', style: context.tt.titleMedium),
            Text(
              widget.room.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSmall!.copyWith(color: context.muted),
            ),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(child: _buildBody(context)),
          ChatComposer(
            enabled: signedIn && !muted,
            sending: _sending,
            controller: _composerController,
            disabledHint: mutedHint,
            hint: 'Reply to this thread…',
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final Object? error = _error;
    if (error != null) {
      return ChatErrorState(error: error, onRetry: _watchReplies);
    }

    final UserProfile? profile = _profile;
    final bool isAdmin = profile?.isAdmin ?? false;
    final int count = _replies.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      children: <Widget>[
        _buildParent(context),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: <Widget>[
            const AppIcon(Icons.forum_outlined, size: 15),
            const SizedBox(width: AppSpacing.xs + 2),
            Text(
              count == 1 ? '1 reply' : '$count replies',
              style: context.tt.labelMedium!.copyWith(color: context.muted),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (count == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(
              child: Text(
                'No replies yet. Be the first to answer.',
                textAlign: TextAlign.center,
                style: context.tt.bodySmall!.copyWith(color: context.muted),
              ),
            ),
          )
        else
          for (final ChatMessage reply in _replies)
            ChatBubble(
              message: reply,
              isMine: reply.isMine(profile?.uid),
              currentUid: profile?.uid,
              showAuthor: true,
              onLongPress: () => showChatMessageActions(
                context,
                message: reply,
                isMine: reply.isMine(profile?.uid),
                isAdmin: isAdmin,
                showReply: false,
                showReact: false,
                onReply: () {},
                onReact: (_) {},
                onCopy: () async {
                  await copyChatText(reply.text);
                  if (!context.mounted) return;
                  showAppSnack(
                    context,
                    'Copied to clipboard.',
                    icon: Icons.copy_rounded,
                  );
                },
                onReport: () => _reportReply(reply),
                onDelete: () => _deleteReply(reply),
                onMute: isAdmin ? (Duration d) => _mute(reply, d) : null,
              ),
            ),
      ],
    );
  }

  Widget _buildParent(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: AppRadius.all(AppRadius.lg),
        border: Border.all(color: context.outlineSoft, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AppIcon(Icons.push_pin_outlined, size: 14),
              const SizedBox(width: AppSpacing.xs + 2),
              Text(
                'Original message',
                style: context.tt.labelMedium!.copyWith(color: context.muted),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            widget.message.displayText,
            style: context.tt.bodyMedium!.copyWith(
              color: context.cs.onSurface,
              fontStyle: widget.message.isDeleted
                  ? FontStyle.italic
                  : FontStyle.normal,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${widget.message.username} · ${formatChatTime(widget.message.timestamp)}',
            style: context.tt.labelSmall!.copyWith(color: context.muted),
          ),
        ],
      ),
    );
  }
}
