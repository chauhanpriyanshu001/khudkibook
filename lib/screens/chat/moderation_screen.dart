import 'package:flutter/material.dart';

import 'package:khudkibook/models/chat_report.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/chat/chat_screen.dart';
import 'package:khudkibook/screens/chat/chat_widgets.dart';
import 'package:khudkibook/services/chat_repository.dart';
import 'package:khudkibook/services/chat_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The moderator queue: every message a student flagged, newest first.
///
/// A moderator can read the evidence (the text is copied into the report so
/// it survives the removal), open the room, remove the message, mute its
/// author, or dismiss a false alarm.
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({
    super.key,
    required this.moderator,
    this.repository,
  });

  final UserProfile moderator;

  /// Injected in tests; the screen creates a Firestore one otherwise.
  final ChatRepository? repository;

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  late final ChatRepository _repository =
      widget.repository ?? ChatService();

  late Stream<List<ChatReport>> _stream = _repository.watchReports();
  bool _openOnly = true;

  /// Reports whose action is in flight, so the buttons cannot double-fire.
  final Set<String> _busy = <String>{};

  void _retry() {
    setState(() => _stream = _repository.watchReports());
  }

  Future<void> _resolve(ChatReport report, {required bool removed}) async {
    if (_busy.contains(report.id)) return;
    if (removed) {
      final bool confirmed = await showConfirmSheet(
            context,
            title: 'Remove this message?',
            message: 'It will disappear for everybody. The report stays in '
                'this queue as a record.',
            confirmLabel: 'Remove',
          ) ??
          false;
      if (!confirmed || !mounted) return;
    }
    setState(() => _busy.add(report.id));
    try {
      if (removed) {
        if (report.parentId != null) {
          await _repository.deleteReply(
            roomId: report.roomId,
            messageId: report.parentId!,
            replyId: report.messageId,
            user: widget.moderator,
          );
        } else {
          await _repository.deleteMessage(
            roomId: report.roomId,
            messageId: report.messageId,
            user: widget.moderator,
          );
        }
      }
      await _repository.resolveReport(
        reportId: report.id,
        by: widget.moderator.uid,
        removed: removed,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        removed
            ? 'Could not remove that message.'
            : 'Could not close that report.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(report.id));
    }
  }

  Future<void> _mute(ChatReport report, Duration duration) async {
    if (report.authorId.isEmpty || _busy.contains(report.id)) return;
    final bool confirmed = await confirmMuteUser(
      context,
      report.authorName.isEmpty ? 'this student' : report.authorName,
      duration,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy.add(report.id));
    try {
      await _repository.muteUser(uid: report.authorId, duration: duration);
      if (!mounted) return;
      showAppSnack(
        context,
        'Muted for ${duration.inDays >= 1 ? '${duration.inDays} days' : '24 hours'}.',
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
    } finally {
      if (mounted) setState(() => _busy.remove(report.id));
    }
  }

  void _openRoom(ChatReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          repository: _repository,
          profile: widget.moderator,
          roomId: report.roomId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(title: const Text('Moderation')),
      body: StreamBuilder<List<ChatReport>>(
        stream: _stream,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<ChatReport>> snapshot,
        ) {
          final Object? error = snapshot.error;
          if (error != null) {
            return ChatErrorState(error: error, onRetry: _retry);
          }
          final List<ChatReport>? all = snapshot.data;
          if (all == null) return const SkeletonList(count: 4);

          final List<ChatReport> reports = _openOnly
              ? all.where((ChatReport report) => report.isOpen).toList()
              : all;
          final int open = all.where((ChatReport r) => r.isOpen).length;

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              SectionHeader(
                title: 'Reported messages',
                subtitle: open == 0
                    ? 'Nothing waiting for you.'
                    : '$open waiting for a decision.',
                actionLabel: _openOnly ? 'Show all' : 'Show open',
                onAction: () => setState(() => _openOnly = !_openOnly),
              ),
              if (reports.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.xl),
                  child: AppEmptyState(
                    icon: Icons.verified_user_outlined,
                    title: 'Nothing to review',
                    subtitle: 'When a student flags a message it shows up here.',
                  ),
                )
              else
                for (final ChatReport report in reports)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: _ReportCard(
                      report: report,
                      busy: _busy.contains(report.id),
                      onRemove: () => _resolve(report, removed: true),
                      onDismiss: () => _resolve(report, removed: false),
                      onMute24h: () => _mute(report, const Duration(hours: 24)),
                      onMute7d: () => _mute(report, const Duration(days: 7)),
                      onOpen: () => _openRoom(report),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.busy,
    required this.onRemove,
    required this.onDismiss,
    required this.onMute24h,
    required this.onMute7d,
    required this.onOpen,
  });

  final ChatReport report;
  final bool busy;
  final VoidCallback onRemove;
  final VoidCallback onDismiss;
  final VoidCallback onMute24h;
  final VoidCallback onMute7d;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final bool open = report.isOpen;
    final String status = open
        ? 'Waiting'
        : report.action == 'removed'
            ? 'Removed'
            : 'Dismissed';
    final Color statusColor = open
        ? AppColors.warning
        : report.action == 'removed'
            ? AppColors.danger
            : context.muted;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: AppRadius.all(AppRadius.pill),
                ),
                child: Text(
                  status,
                  style: context.tt.labelSmall!.copyWith(color: statusColor),
                ),
              ),
              const Spacer(),
              if (report.timestamp != null)
                Text(
                  formatChatTime(report.timestamp!),
                  style: context.tt.labelSmall!.copyWith(color: context.muted),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            report.hasEvidence ? '“${report.text}”' : 'Message text unavailable',
            style: context.tt.bodyMedium!.copyWith(
              color: context.cs.onSurface,
              fontStyle:
                  report.hasEvidence ? FontStyle.normal : FontStyle.italic,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            <String>[
              if (report.authorName.isNotEmpty) '@${report.authorName}',
              report.roomLabel,
            ].join(' · '),
            style: context.tt.labelSmall!.copyWith(color: context.muted),
          ),
          Text(
            'Reported by ${report.reporterId}',
            style: context.tt.labelSmall!.copyWith(color: context.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: busy || !open ? null : onDismiss,
                child: const Text('Dismiss'),
              ),
              TextButton(
                onPressed: onOpen,
                child: const Text('Open room'),
              ),
              const Spacer(),
              if (open && report.authorId.isNotEmpty)
                PopupMenuButton<Duration>(
                  enabled: !busy,
                  tooltip: 'Mute the author',
                  onSelected: (Duration duration) {
                    if (duration.inDays >= 1) {
                      onMute7d();
                    } else {
                      onMute24h();
                    }
                  },
                  itemBuilder: (BuildContext context) =>
                      const <PopupMenuEntry<Duration>>[
                    PopupMenuItem<Duration>(
                      value: Duration(hours: 24),
                      child: Text('Mute 24 hours'),
                    ),
                    PopupMenuItem<Duration>(
                      value: Duration(days: 7),
                      child: Text('Mute 7 days'),
                    ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      'Mute',
                      style: context.tt.labelLarge!.copyWith(
                        color: context.cs.primary,
                      ),
                    ),
                  ),
                ),
              if (open)
                FilledButton(
                  onPressed: busy ? null : onRemove,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Remove'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
