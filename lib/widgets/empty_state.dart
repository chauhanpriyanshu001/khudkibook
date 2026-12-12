import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// Empty states explain *why* the screen is empty and always offer the next
/// step. A dead end is a design bug.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.actionIcon = Icons.refresh_rounded,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    context.cs.primary.withValues(alpha: 0.18),
                    context.cs.primary.withValues(alpha: 0.04),
                  ],
                ),
              ),
              child: AppIcon(icon, size: 44, color: context.cs.primary),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.tt.headlineSmall,
            ),
            if (subtitle != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: context.tt.bodyMedium!.copyWith(color: context.muted),
              ),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              FilledButton.icon(
                onPressed: onAction,
                icon: AppIcon(actionIcon),
                label: Text(actionLabel!),
              ),
            ],
            if (secondaryLabel != null && onSecondary != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: onSecondary,
                child: Text(secondaryLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state with a human-readable message and a retry affordance.
class AppErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final String title;

  const AppErrorState({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = 'Something went wrong',
  });

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: Icons.cloud_off_rounded,
      title: title,
      subtitle: _humanise(message),
      actionLabel: 'Try again',
      onAction: onRetry,
    );
  }

  /// Raw exception text is noise for a student. Translate the common cases.
  static String _humanise(String raw) {
    final String value = raw.toLowerCase();
    if (value.contains('socket') ||
        value.contains('network') ||
        value.contains('connection') ||
        value.contains('timeout')) {
      return 'You appear to be offline. Check your connection and try again — '
          'anything you already downloaded still works.';
    }
    if (value.contains('404') || value.contains('not found')) {
      return 'That material is not on the server yet. Try another semester or '
          'come back later.';
    }
    return 'We could not load this right now. Please try again.';
  }
}

/// Compact inline banner for non-blocking problems (e.g. stale cache).
class AppInlineNotice extends StatelessWidget {
  final String message;
  final IconData icon;
  final Color? color;

  const AppInlineNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? AppColors.warning;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: AppRadius.all(AppRadius.md),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          AppIcon(icon, size: 18, color: c),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(message, style: context.tt.bodySmall),
          ),
        ],
      ),
    );
  }
}
