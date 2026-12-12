import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:khudkibook/models/chat_message.dart';
import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';

/// Shared building blocks of the community chat.
///
/// The room view, the thread view and the room list all need the same bubble,
/// the same reaction chips and the same composer. Keeping them here means a
/// message looks and behaves identically wherever it shows up.

// ---------------------------------------------------------------------------
// Time
// ---------------------------------------------------------------------------

/// `14:05` today, `3 Mar` for anything older.
String formatChatTime(DateTime time) {
  final DateTime now = DateTime.now();
  final bool sameDay =
      time.year == now.year && time.month == now.month && time.day == now.day;
  if (sameDay) {
    final String hour = time.hour.toString().padLeft(2, '0');
    final String minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${time.day} ${months[time.month - 1]}';
}

/// `just now`, `12 min`, `3 h`, `2 d` — for room activity.
String formatChatRelative(DateTime? time) {
  if (time == null) return '';
  final Duration diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min';
  if (diff.inHours < 24) return '${diff.inHours} h';
  if (diff.inDays < 7) return '${diff.inDays} d';
  return formatChatTime(time);
}

// ---------------------------------------------------------------------------
// Bubble
// ---------------------------------------------------------------------------

/// A chat message with its reactions and its thread entry point.
class ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;
  final String? currentUid;
  final bool showAuthor;
  final VoidCallback? onOpenThread;
  final ValueChanged<String>? onReaction;
  final VoidCallback? onLongPress;

  const ChatBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.currentUid,
    this.showAuthor = true,
    this.onOpenThread,
    this.onReaction,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final double maxWidth = MediaQuery.sizeOf(context).width * 0.78;
    final List<String> reactionKeys = message.sortedReactionKeys;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment:
            isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment:
                isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Flexible(
                child: GestureDetector(
                  onLongPress: onLongPress,
                  onTap: onOpenThread,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      gradient: isMine
                          ? LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: context.brandGradient,
                            )
                          : null,
                      color: isMine ? null : context.cs.surface,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(AppRadius.lg),
                        topRight: const Radius.circular(AppRadius.lg),
                        bottomLeft: Radius.circular(isMine ? AppRadius.lg : 6),
                        bottomRight: Radius.circular(isMine ? 6 : AppRadius.lg),
                      ),
                      border: isMine
                          ? null
                          : Border.all(color: context.outlineSoft, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (!isMine && showAuthor)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              message.username,
                              style: context.tt.labelMedium!.copyWith(
                                color: context.cs.primary,
                              ),
                            ),
                          ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                message.displayText,
                                style: context.tt.bodyMedium!.copyWith(
                                  color:
                                      isMine ? Colors.white : context.cs.onSurface,
                                  fontStyle: message.isDeleted
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              formatChatTime(message.timestamp),
                              style: context.tt.labelSmall!.copyWith(
                                fontSize: 10,
                                color: isMine
                                    ? Colors.white.withValues(alpha: 0.7)
                                    : context.muted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (reactionKeys.isNotEmpty || message.replyCount > 0)
            Padding(
              padding: EdgeInsets.only(
                top: AppSpacing.xs,
                left: isMine ? 0 : AppSpacing.xs,
                right: isMine ? AppSpacing.xs : 0,
              ),
              child: ChatReactionBar(
                message: message,
                currentUid: currentUid,
                onReaction: onReaction,
                onOpenThread: onOpenThread,
              ),
            ),
        ],
      ),
    );
  }
}

/// The reaction chips and the "N replies" entry point under a bubble.
class ChatReactionBar extends StatelessWidget {
  final ChatMessage message;
  final String? currentUid;
  final ValueChanged<String>? onReaction;
  final VoidCallback? onOpenThread;

  const ChatReactionBar({
    super.key,
    required this.message,
    this.currentUid,
    this.onReaction,
    this.onOpenThread,
  });

  @override
  Widget build(BuildContext context) {
    final List<String> keys = message.sortedReactionKeys;
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final String key in keys)
          _ReactionChip(
            emoji: ChatMessage.reactionEmojis[key] ?? key,
            count: message.reactionCount(key),
            active: message.hasReacted(key, currentUid ?? ''),
            onTap: onReaction == null
                ? null
                : () => onReaction!(key),
          ),
        if (message.replyCount > 0)
          _ThreadChip(
            count: message.replyCount,
            onTap: onOpenThread,
          ),
      ],
    );
  }
}

class _ReactionChip extends StatelessWidget {
  final String emoji;
  final int count;
  final bool active;
  final VoidCallback? onTap;

  const _ReactionChip({
    required this.emoji,
    required this.count,
    required this.active,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: '$count reactions $emoji',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.all(AppRadius.pill),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 2,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: active
                  ? context.cs.primary.withValues(alpha: 0.14)
                  : context.surfaceAlt,
              borderRadius: AppRadius.all(AppRadius.pill),
              border: Border.all(
                color: active ? context.cs.primary : context.outlineSoft,
                width: active ? 1 : 0.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(emoji, style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                Text(
                  '$count',
                  style: context.tt.labelSmall!.copyWith(
                    color: active ? context.cs.primary : context.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThreadChip extends StatelessWidget {
  final int count;
  final VoidCallback? onTap;

  const _ThreadChip({required this.count, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$count replies',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.all(AppRadius.pill),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 2,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: context.surfaceAlt,
              borderRadius: AppRadius.all(AppRadius.pill),
              border: Border.all(color: context.outlineSoft, width: 0.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const AppIcon(
                  Icons.reply_rounded,
                  size: 12,
                ),
                const SizedBox(width: 4),
                Text(
                  count == 1 ? '1 reply' : '$count replies',
                  style: context.tt.labelSmall!.copyWith(color: context.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Composer
// ---------------------------------------------------------------------------

/// The message input row.
class ChatComposer extends StatefulWidget {
  final bool enabled;
  final bool sending;
  final String hint;

  /// Shown instead of the hint when the composer is closed — "Muted until …"
  /// instead of "Sign in to chat".
  final String? disabledHint;

  final ValueChanged<String> onSend;

  /// Lets the screen own the text, so a message that could not be sent can
  /// be put back into the field instead of being lost.
  final TextEditingController? controller;

  const ChatComposer({
    super.key,
    required this.enabled,
    required this.sending,
    required this.onSend,
    this.hint = 'Type a message…',
    this.disabledHint,
    this.controller,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.sending) return;
    final String text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: context.cs.surface,
        border: Border(
          top: BorderSide(color: context.outlineSoft, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: widget.enabled,
                maxLines: 4,
                minLines: 1,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                style: context.tt.bodyMedium,
                decoration: InputDecoration(
                  hintText: widget.enabled
                      ? widget.hint
                      : widget.disabledHint ?? 'Sign in to chat',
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
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            ChatSendButton(
              enabled: widget.enabled && !widget.sending,
              onTap: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// The circular send button.
class ChatSendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const ChatSendButton({super.key, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Send message',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.all(AppRadius.pill),
          onTap: enabled ? onTap : null,
          child: AnimatedContainer(
            duration: AppMotion.adaptive(context, AppMotion.fast),
            curve: AppMotion.curve,
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: enabled
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: context.brandGradient,
                    )
                  : null,
              color: enabled ? null : context.surfaceAlt,
              borderRadius: AppRadius.all(AppRadius.pill),
              boxShadow: enabled ? context.shadow1 : null,
            ),
            child: AppIcon(
              Icons.send_rounded,
              size: 19,
              color: enabled ? Colors.white : context.muted,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Room rail
// ---------------------------------------------------------------------------

/// Horizontally scrolling room switcher.
class ChatRoomRail extends StatelessWidget {
  final List<ChatRoom> rooms;
  final String activeRoomId;
  final ValueChanged<ChatRoom> onSelected;

  const ChatRoomRail({
    super.key,
    required this.rooms,
    required this.activeRoomId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (rooms.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: context.canvas,
        border: Border(
          bottom: BorderSide(color: context.outlineSoft, width: 0.5),
        ),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        itemCount: rooms.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (BuildContext context, int index) {
          final ChatRoom room = rooms[index];
          final bool selected = room.id == activeRoomId;
          return Semantics(
            selected: selected,
            button: true,
            label: room.name,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: AppRadius.all(AppRadius.pill),
                onTap: () => onSelected(room),
                child: AnimatedContainer(
                  duration: AppMotion.adaptive(context, AppMotion.fast),
                  curve: AppMotion.curve,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? context.cs.primary : context.surfaceAlt,
                    borderRadius: AppRadius.all(AppRadius.pill),
                    border: Border.all(
                      color: selected ? context.cs.primary : context.outlineSoft,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AppIcon(
                        room.isGeneral
                            ? Icons.public_rounded
                            : Icons.school_rounded,
                        size: 14,
                        color: selected ? context.cs.onPrimary : context.muted,
                      ),
                      const SizedBox(width: AppSpacing.xs + 2),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Text(
                          room.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelMedium!.copyWith(
                            color: selected ? context.cs.onPrimary : context.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Message actions
// ---------------------------------------------------------------------------

/// The long-press menu of a message.
///
/// Reply, react, copy, report and remove — the last one only for the author
/// and for moderators.
Future<void> showChatMessageActions(
  BuildContext context, {
  required ChatMessage message,
  required bool isMine,
  required bool isAdmin,
  required VoidCallback onReply,
  required ValueChanged<String> onReact,
  required VoidCallback onCopy,
  required VoidCallback onReport,
  required VoidCallback onDelete,
  ValueChanged<Duration>? onMute,
  bool showReply = true,
  bool showReact = true,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      return _ChatActionSheet(
        message: message,
        isMine: isMine,
        isAdmin: isAdmin,
        showReply: showReply,
        showReact: showReact,
        onReply: () {
          Navigator.of(sheetContext).pop();
          onReply();
        },
        onReact: (String key) {
          Navigator.of(sheetContext).pop();
          onReact(key);
        },
        onCopy: () {
          Navigator.of(sheetContext).pop();
          onCopy();
        },
        onReport: () {
          Navigator.of(sheetContext).pop();
          onReport();
        },
        onDelete: () {
          Navigator.of(sheetContext).pop();
          onDelete();
        },
        onMute: onMute == null
            ? null
            : (Duration duration) {
                Navigator.of(sheetContext).pop();
                onMute(duration);
              },
      );
    },
  );
}

class _ChatActionSheet extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;
  final bool isAdmin;
  final bool showReply;
  final bool showReact;
  final VoidCallback onReply;
  final ValueChanged<String> onReact;
  final VoidCallback onCopy;
  final VoidCallback onReport;
  final VoidCallback onDelete;
  final ValueChanged<Duration>? onMute;

  const _ChatActionSheet({
    required this.message,
    required this.isMine,
    required this.isAdmin,
    required this.onReply,
    required this.onReact,
    required this.onCopy,
    required this.onReport,
    required this.onDelete,
    this.onMute,
    this.showReply = true,
    this.showReact = true,
  });

  @override
  Widget build(BuildContext context) {
    final bool canDelete = isMine || isAdmin;
    final ValueChanged<Duration>? mute = onMute;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Container(
          decoration: BoxDecoration(
            color: context.cs.surface,
            borderRadius: AppRadius.all(AppRadius.xl),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Message by ${message.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.titleSmall,
                      ),
                    ),
                    AppIcon(
                      Icons.close_rounded,
                      size: 18,
                      color: context.muted,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: context.outlineSoft),
              if (showReply)
                _ActionRow(
                  icon: Icons.reply_rounded,
                  label: 'Reply',
                  onTap: onReply,
                ),
              if (showReact)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: <Widget>[
                      Text(
                        'React',
                        style: context.tt.bodyMedium!.copyWith(
                          color: context.cs.onSurface,
                        ),
                      ),
                      const Spacer(),
                      for (final MapEntry<String, String> entry
                          in ChatMessage.reactionEmojis.entries)
                        Padding(
                          padding: const EdgeInsets.only(left: AppSpacing.xs),
                          child: _EmojiButton(
                            emoji: entry.value,
                            onTap: () => onReact(entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
              _ActionRow(
                icon: Icons.copy_rounded,
                label: 'Copy text',
                onTap: onCopy,
              ),
              _ActionRow(
                icon: Icons.flag_outlined,
                label: 'Report',
                onTap: onReport,
              ),
              if (isAdmin && !isMine && mute != null) ...[
                _ActionRow(
                  icon: Icons.volume_off_rounded,
                  label: 'Mute for 24 hours',
                  onTap: () => mute(const Duration(hours: 24)),
                ),
                _ActionRow(
                  icon: Icons.volume_off_rounded,
                  label: 'Mute for 7 days',
                  onTap: () => mute(const Duration(days: 7)),
                ),
              ],
              if (canDelete)
                _ActionRow(
                  icon: Icons.delete_outline_rounded,
                  label: 'Remove',
                  color: AppColors.danger,
                  onTap: onDelete,
                ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? context.cs.onSurface;
    return InkWell(
      borderRadius: AppRadius.all(AppRadius.md),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            AppIcon(icon, size: 18, color: c),
            const SizedBox(width: AppSpacing.md),
            Text(
              label,
              style: context.tt.bodyMedium!.copyWith(color: c),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmojiButton extends StatelessWidget {
  final String emoji;
  final VoidCallback onTap;

  const _EmojiButton({required this.emoji, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.all(AppRadius.pill),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.surfaceAlt,
            borderRadius: AppRadius.all(AppRadius.pill),
            border: Border.all(color: context.outlineSoft, width: 0.5),
          ),
          child: Text(emoji, style: const TextStyle(fontSize: 17)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Copies the text of a message to the clipboard.
Future<void> copyChatText(String text) =>
    Clipboard.setData(ClipboardData(text: text));

/// Asks before removing a message.
Future<bool> confirmRemoveMessage(BuildContext context) async {
  final bool? confirmed = await showConfirmSheet(
    context,
    title: 'Remove this message?',
    message:
        'It will disappear for everybody. Moderators can still see it in the '
        'reports list.',
    confirmLabel: 'Remove',
  );
  return confirmed ?? false;
}

/// Asks a moderator before muting a student.
Future<bool> confirmMuteUser(
  BuildContext context,
  String username,
  Duration duration,
) async {
  final String label = duration.inDays >= 1
      ? '${duration.inDays} days'
      : '24 hours';
  final bool? confirmed = await showConfirmSheet(
    context,
    title: 'Mute @$username?',
    message: 'They cannot post in the community chat for $label. You can '
        'still remove their messages.',
    confirmLabel: 'Mute',
  );
  return confirmed ?? false;
}

/// The signed-in student, or null when nobody is signed in.
///
/// Never throws: a missing Firebase app (tests, first launch before
/// initialisation) simply means "not signed in".
Future<UserProfile?> loadChatProfile() async {
  try {
    return await AuthService().getCurrentUserProfile();
  } catch (_) {
    return null;
  }
}

// ---------------------------------------------------------------------------
// Failures
// ---------------------------------------------------------------------------

/// Shown when a chat stream fails.
///
/// A bare "something went wrong" is useless in a data-driven screen: the
/// failure is almost always a rule, a missing database or a network drop, and
/// each has a different fix. This names the cause and offers a retry.
class ChatErrorState extends StatelessWidget {
  const ChatErrorState({
    super.key,
    required this.error,
    this.onRetry,
    this.retryLabel = 'Try again',
  });

  final Object error;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final _ChatProblem problem = _ChatProblem.of(error);
    return AppEmptyState(
      icon: problem.icon,
      title: problem.title,
      subtitle: kDebugMode ? '${problem.message}\n\n$error' : problem.message,
      actionLabel: onRetry == null ? null : retryLabel,
      actionIcon: Icons.refresh_rounded,
      onAction: onRetry,
    );
  }
}

class _ChatProblem {
  const _ChatProblem(this.icon, this.title, this.message);

  final IconData icon;
  final String title;
  final String message;

  static _ChatProblem of(Object error) {
    final String code = _code(error);
    if (code == 'permission-denied') {
      return const _ChatProblem(
        Icons.lock_outline_rounded,
        'The chat is not published yet',
        'Firestore is blocking the chat. Publish firestore.rules in the '
            'Firebase console — or run "firebase deploy --only '
            'firestore:rules" — then tap Try again.',
      );
    }
    if (code == 'not-found') {
      return const _ChatProblem(
        Icons.storage_rounded,
        'The chat database is not ready',
        'This Firebase project has no Firestore database yet. Create it in '
            'the Firebase console, then tap Try again.',
      );
    }
    if (code == 'failed-precondition') {
      return const _ChatProblem(
        Icons.rule_rounded,
        'The chat index is missing',
        'Firestore needs an index before it can sort the messages. Deploy '
            'firestore.indexes.json, then tap Try again.',
      );
    }
    if (code == 'unavailable' || code == 'deadline-exceeded') {
      return const _ChatProblem(
        Icons.cloud_off_rounded,
        'You appear to be offline',
        'The chat needs a connection to load messages. Check your internet '
            'and tap Try again.',
      );
    }
    if (code == 'unauthenticated') {
      return const _ChatProblem(
        Icons.login_rounded,
        'Please sign in again',
        'Your session expired. Sign in again to read the chat.',
      );
    }
    return const _ChatProblem(
      Icons.error_outline_rounded,
      'The chat could not load',
      'Something on the server side is not set up yet. Try again in a moment.',
    );
  }

  /// The Firebase error code of [error], or a best guess from its text.
  static String _code(Object error) {
    if (error is FirebaseException) return error.code;
    final String text = error.toString().toLowerCase();
    if (text.contains('permission')) return 'permission-denied';
    if (text.contains('not found') || text.contains('not-found')) {
      return 'not-found';
    }
    if (text.contains('index')) return 'failed-precondition';
    if (text.contains('network') ||
        text.contains('offline') ||
        text.contains('connection') ||
        text.contains('unavailable')) {
      return 'unavailable';
    }
    return '';
  }
}
