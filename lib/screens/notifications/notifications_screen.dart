import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:khudkibook/models/gtu_notification_event.dart';
import 'package:khudkibook/services/notification_inbox_service.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/gtu_notice_detail_sheet.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

class NotificationsScreen extends StatefulWidget {
  final bool embedded;
  final ScrollController? scrollController;

  const NotificationsScreen({
    super.key,
    this.embedded = false,
    this.scrollController,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationInboxService _service = NotificationInboxService();
  late Stream<List<GtuNotificationEvent>> _stream = _service.watch();

  Future<void> _refresh() async {
    setState(() => _stream = _service.watch());
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Notifications'),
        titleSpacing: widget.embedded ? AppSpacing.lg : null,
      ),
      body: StreamBuilder<List<GtuNotificationEvent>>(
        stream: _stream,
        builder: (BuildContext context, AsyncSnapshot<List<GtuNotificationEvent>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SkeletonList(count: 5);
          }
          if (snapshot.hasError) {
            return AppEmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load updates',
              subtitle: 'Check your connection and try again.',
              actionLabel: 'Retry',
              onAction: _refresh,
            );
          }
          final List<GtuNotificationEvent> events =
              snapshot.data ?? const <GtuNotificationEvent>[];
          if (events.isEmpty) {
            return AppEmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'No updates yet',
              subtitle:
                  'GTU results, circulars and exam alerts will appear here as '
                  'soon as they are published.',
              actionLabel: 'Refresh',
              onAction: _refresh,
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              controller: widget.scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                const SectionHeader(
                  title: 'GTU updates',
                  subtitle: 'Results, circulars and exam alerts',
                ),
                for (final GtuNotificationEvent event in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _NotificationCard(event: event),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final GtuNotificationEvent event;

  const _NotificationCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final DateTime? created = event.createdAt;
    final String when = created == null
        ? ''
        : DateFormat.yMMMd().add_jm().format(created.toLocal());

    return AppCard(
      onTap: () => showGtuNoticeDetails(context, event),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.cs.primary.withValues(alpha: 0.12),
            ),
            child: AppIcon(
              Icons.campaign_outlined,
              size: 20,
              color: context.cs.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  event.title.isEmpty ? 'GTU update' : event.title,
                  style: context.tt.titleSmall,
                ),
                if (event.body.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    event.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.bodySmall!.copyWith(color: context.muted),
                  ),
                ],
                if (when.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    when,
                    style: context.tt.labelSmall!.copyWith(color: context.muted),
                  ),
                ],
              ],
            ),
          ),
          AppIcon(
            Icons.chevron_right_rounded,
            size: 20,
            color: context.muted,
          ),
        ],
      ),
    );
  }
}
