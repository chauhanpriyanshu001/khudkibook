import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';

/// Shared, token-driven building blocks. Screens compose these instead of
/// re-inventing padding, radii and colours every time.

/// Section heading with an optional trailing action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: context.tt.titleMedium),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle!,
                    style: context.tt.bodySmall!.copyWith(color: context.muted),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Rounded, outlined surface used for most content blocks.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? background;
  final Color? borderColor;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.background,
    this.borderColor,
    this.radius = AppRadius.lg,
  });

  @override
  Widget build(BuildContext context) {
    final BorderRadius br = AppRadius.all(radius);
    return Material(
      color: background ?? context.cs.surface,
      borderRadius: br,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: br,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: br,
            border: Border.all(color: borderColor ?? context.outlineSoft),
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// Small status/metadata pill.
class AppPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final bool filled;

  const AppPill({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color c = color ?? context.cs.primary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: 0.12),
        borderRadius: AppRadius.all(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: filled ? Colors.white : c),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: context.tt.labelSmall!.copyWith(
              color: filled ? Colors.white : c,
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontally scrolling semester selector.
///
/// Moves semester switching from a buried screen to a one-tap control that is
/// always in reach (Fitts's law), and makes the current choice visible at all
/// times (visibility of system status).
class SemesterSelector extends StatelessWidget {
  final List<String> semesters;
  final String selected;
  final ValueChanged<String> onSelected;

  const SemesterSelector({
    super.key,
    required this.semesters,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (semesters.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.page,
        itemCount: semesters.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (BuildContext context, int index) {
          final String sem = semesters[index];
          final bool isSelected = sem == selected;
          return Semantics(
            selected: isSelected,
            button: true,
            label: 'Semester $sem',
            child: AnimatedContainer(
              duration: AppMotion.adaptive(context, AppMotion.fast),
              curve: AppMotion.curve,
              decoration: BoxDecoration(
                color: isSelected ? context.cs.primary : context.surfaceAlt,
                borderRadius: AppRadius.all(AppRadius.pill),
                border: Border.all(
                  color: isSelected ? context.cs.primary : context.outlineSoft,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: AppRadius.all(AppRadius.pill),
                  onTap: () => onSelected(sem),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    child: Center(
                      child: Text(
                        'Sem $sem',
                        style: context.tt.labelMedium!.copyWith(
                          color: isSelected
                              ? context.cs.onPrimary
                              : context.muted,
                        ),
                      ),
                    ),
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

/// Gradient cover used when a subject has no artwork.
class GradientCover extends StatelessWidget {
  final String seed;
  final IconData icon;
  final double? size;
  final double radius;

  const GradientCover({
    super.key,
    required this.seed,
    this.icon = Icons.auto_stories_rounded,
    this.size,
    this.radius = AppRadius.md,
  });

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = AppColors.coverGradientFor(seed);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: AppRadius.all(radius),
      ),
      child: Center(
        child: Icon(
          icon,
          color: Colors.white.withValues(alpha: 0.92),
          size: (size ?? 64) * 0.42,
        ),
      ),
    );
  }
}

/// Consistent inline feedback. Replaces ad-hoc red/green SnackBars.
void showAppSnack(
  BuildContext context,
  String message, {
  IconData icon = Icons.info_outline_rounded,
  Color? accent,
  SnackBarAction? action,
}) {
  final Color c = accent ?? AppColors.brandSoft;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: <Widget>[
            Icon(icon, color: c, size: 20),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(message)),
          ],
        ),
        action: action,
      ),
    );
}
