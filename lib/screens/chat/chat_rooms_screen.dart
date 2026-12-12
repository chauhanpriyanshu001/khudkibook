import 'dart:async';

import 'package:flutter/material.dart';

import 'package:khudkibook/models/chat_room.dart';
import 'package:khudkibook/screens/chat/chat_widgets.dart';
import 'package:khudkibook/services/chat_repository.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The room picker.
///
/// Before: the community tab was stuck in a single room, so a student could
/// neither find their own batch nor see who else was talking.
///
/// After: this screen lists every room — the shared one, the student's batch
/// and every other batch — with its last activity, and one tap switches.
class ChatRoomsScreen extends StatefulWidget {
  final List<ChatRoom> rooms;
  final String activeRoomId;
  final ChatRepository repository;

  const ChatRoomsScreen({
    super.key,
    required this.rooms,
    required this.activeRoomId,
    required this.repository,
  });

  @override
  State<ChatRoomsScreen> createState() => _ChatRoomsScreenState();
}

class _ChatRoomsScreenState extends State<ChatRoomsScreen> {
  StreamSubscription<List<ChatRoom>>? _subscription;
  List<ChatRoom> _live = <ChatRoom>[];

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.watchRooms().listen(
      (List<ChatRoom> rooms) {
        if (!mounted) return;
        setState(() => _live = rooms);
      },
      onError: (_) {
        // The list stays as it is — a failed refresh is not worth an error
        // screen, the rooms already on screen are still valid.
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// Live rooms win over the ones handed in, so the last activity shown is
  /// always the freshest.
  List<ChatRoom> get _merged {
    final Map<String, ChatRoom> merged = <String, ChatRoom>{};
    for (final ChatRoom room in widget.rooms) {
      merged[room.id] = room;
    }
    for (final ChatRoom room in _live) {
      merged[room.id] = room;
    }
    final List<ChatRoom> list = merged.values.toList();
    list.sort((ChatRoom a, ChatRoom b) {
      if (a.isGeneral != b.isGeneral) return a.isGeneral ? -1 : 1;
      final DateTime? at = a.lastTimestamp;
      final DateTime? bt = b.lastTimestamp;
      if (at == null && bt == null) return a.name.compareTo(b.name);
      if (at == null) return 1;
      if (bt == null) return -1;
      return bt.compareTo(at);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final List<ChatRoom> rooms = _merged;

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(title: Text('Rooms', style: context.tt.titleMedium)),
      body: rooms.isEmpty
          ? const AppEmptyState(
              icon: Icons.forum_outlined,
              title: 'No rooms yet',
              subtitle: 'Rooms appear here as soon as somebody starts one.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              itemCount: rooms.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (BuildContext context, int index) {
                final ChatRoom room = rooms[index];
                return _RoomTile(
                  room: room,
                  active: room.id == widget.activeRoomId,
                  onTap: () => Navigator.of(context).pop<ChatRoom>(room),
                );
              },
            ),
    );
  }
}

class _RoomTile extends StatelessWidget {
  final ChatRoom room;
  final bool active;
  final VoidCallback onTap;

  const _RoomTile({
    required this.room,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String preview = room.lastMessage.trim();

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      background: active ? context.cs.primary.withValues(alpha: 0.08) : null,
      borderColor: active ? context.cs.primary : null,
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: active
                  ? context.cs.primary.withValues(alpha: 0.16)
                  : context.surfaceAlt,
              borderRadius: AppRadius.all(AppRadius.md),
            ),
            child: AppIcon(
              room.isGeneral ? Icons.public_rounded : Icons.school_rounded,
              size: 20,
              color: active ? context.cs.primary : context.muted,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        room.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.titleSmall,
                      ),
                    ),
                    if (active) ...<Widget>[
                      const SizedBox(width: AppSpacing.sm),
                      const AppPill(label: 'Open', icon: Icons.check_rounded),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  preview.isEmpty
                      ? room.subtitle
                      : (room.lastMessageBy.isEmpty
                          ? preview
                          : '${room.lastMessageBy}: $preview'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodySmall!.copyWith(color: context.muted),
                ),
              ],
            ),
          ),
          if (room.lastTimestamp != null) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            Text(
              formatChatRelative(room.lastTimestamp),
              style: context.tt.labelSmall!.copyWith(color: context.muted),
            ),
          ],
        ],
      ),
    );
  }
}
