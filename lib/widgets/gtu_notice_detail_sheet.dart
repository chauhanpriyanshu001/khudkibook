import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:khudkibook/models/gtu_notification_event.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/ui.dart';

void showGtuNoticeDetails(BuildContext context, GtuNotificationEvent event) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) => _GtuNoticeDetailSheet(event: event),
  );
}

class _GtuNoticeDetailSheet extends StatelessWidget {
  final GtuNotificationEvent event;

  const _GtuNoticeDetailSheet({required this.event});

  @override
  Widget build(BuildContext context) {
    final DateTime? created = event.createdAt;
    final String when = created == null
        ? ''
        : DateFormat.yMMMd().add_jm().format(created.toLocal());
    final List<String> tags = <String>[
      if (event.session.isNotEmpty) event.session,
      if (event.resultKind.isNotEmpty) event.resultKind,
    ];
    final List<String> audience = <String>[
      ...event.programs,
      ...event.branches,
      ...event.semesters.map((String semester) => 'Sem $semester'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: context.cs.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxl + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.outlineSoft,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    event.title.isEmpty ? 'GTU update' : event.title,
                    style: context.tt.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            if (when.isNotEmpty || tags.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  if (when.isNotEmpty)
                    _DetailChip(label: when, icon: Icons.schedule_rounded),
                  for (final String tag in tags)
                    _DetailChip(label: tag, icon: Icons.label_outlined),
                ],
              ),
            ],
            if (event.body.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                elevated: false,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  event.body,
                  style: context.tt.bodyMedium,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Applies to', style: context.tt.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: audience.isEmpty
                  ? <Widget>[const _DetailChip(label: 'All students')]
                  : <Widget>[
                      for (final String item in audience)
                        _DetailChip(label: item),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final String label;
  final IconData? icon;

  const _DetailChip({required this.label, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: context.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: context.muted),
            const SizedBox(width: 4),
          ],
          Text(label, style: context.tt.labelSmall),
        ],
      ),
    );
  }
}
