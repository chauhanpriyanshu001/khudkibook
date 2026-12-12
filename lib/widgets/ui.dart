import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// Shared, token-driven building blocks. Screens compose these instead of
/// re-inventing padding, radii and colours every time.

/// Entrance animation used for lists and grids.
///
/// A short fade + rise, staggered by index, so content feels like it arrives
/// rather than snapping in. Capped at 8 steps so long lists never feel slow,
/// and disabled entirely when the OS asks for reduced motion.
///
/// Only one implicit animation runs per item and it stops as soon as it
/// finishes — nothing here ticks forever.
class AppEntrance extends StatelessWidget {
  final int index;
  final Widget child;
  final double offset;
  final int max;

  const AppEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 16,
    this.max = 8,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;
    final int step = index > max ? max : index;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 220 + step * 45),
      curve: AppMotion.curve,
      builder: (BuildContext context, double t, Widget? c) {
        if (t == 1) return c!;
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * offset),
            child: c,
          ),
        );
      },
      child: child,
    );
  }
}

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
                  const SizedBox(height: 2),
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
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Rounded, outlined surface used for most content blocks.
///
/// Tappable cards lift slightly while held and settle back with a springy
/// curve. It is a small thing, but it is the difference between a UI that
/// answers you and one that feels dead.
class AppCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? background;
  final Color? borderColor;
  final double radius;
  final bool elevated;
  final double pressScale;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.background,
    this.borderColor,
    this.radius = AppRadius.lg,
    this.elevated = false,
    this.pressScale = 0.975,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final BorderRadius br = AppRadius.all(widget.radius);
    final bool reduced = MediaQuery.maybeDisableAnimationsOf(context) == true;

    final Widget card = Material(
      color: widget.background ?? context.cs.surface,
      borderRadius: br,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: widget.onTap,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        borderRadius: br,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: br,
            border: Border.all(
              color: widget.borderColor ?? context.outlineSoft,
            ),
            boxShadow: widget.elevated ? context.shadow1 : null,
          ),
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );

    if (reduced) return card;

    return AnimatedScale(
      scale: _pressed ? widget.pressScale : 1,
      duration: AppMotion.fast,
      curve: AppMotion.curvePress,
      child: card,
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
        horizontal: AppSpacing.sm + 2,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: 0.12),
        borderRadius: AppRadius.all(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            AppIcon(icon, size: 13, color: filled ? Colors.white : c),
            const SizedBox(width: AppSpacing.xs + 1),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSmall!.copyWith(
                color: filled ? Colors.white : c,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A gradient tile holding a single glyph.
///
/// Used everywhere a type or category needs a visual identity. The gradient
/// is derived from the accent colour so the whole app stays in one family.
class GradientIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double radius;
  final IconData? trailing;

  const GradientIconTile({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.radius = AppRadius.md,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: AppRadius.all(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            color.withValues(alpha: 0.26),
            color.withValues(alpha: 0.10),
          ],
        ),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Stack(
        children: <Widget>[
          Center(
            child: AppIcon(
              icon,
              size: size * 0.46,
              color: color,
            ),
          ),
          if (trailing != null)
            Positioned(
              right: 3,
              bottom: 3,
              child: AppIcon(
                trailing,
                size: size * 0.24,
                color: color.withValues(alpha: 0.7),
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
  final EdgeInsetsGeometry padding;

  const SemesterSelector({
    super.key,
    required this.semesters,
    required this.selected,
    required this.onSelected,
    this.padding = AppSpacing.page,
  });

  @override
  Widget build(BuildContext context) {
    if (semesters.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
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
                boxShadow: isSelected ? context.shadow1 : null,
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
                          color:
                              isSelected ? context.cs.onPrimary : context.muted,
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
///
/// The soft highlight and outlined glyph give covers a bit of depth instead of
/// a flat block of colour. The gradient is deterministic per seed so a subject
/// always looks the same.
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
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadius.all(radius),
              gradient: RadialGradient(
                center: const Alignment(-0.7, -0.8),
                radius: 1.1,
                colors: <Color>[
                  Colors.white.withValues(alpha: 0.24),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Center(
            child: AppIcon(
              icon,
              color: Colors.white.withValues(alpha: 0.94),
              size: (size ?? 64) * 0.42,
            ),
          ),
        ],
      ),
    );
  }
}

/// A compact metric readout — used in the hero and in stat strips.
class AppStat extends StatelessWidget {
  final String value;
  final String label;
  final IconData? icon;
  final Color? valueColor;

  const AppStat({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              AppIcon(icon, size: 15, color: valueColor ?? context.cs.primary),
              const SizedBox(width: AppSpacing.xs + 1),
            ],
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleMedium!.copyWith(
                  color: valueColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tt.labelSmall!.copyWith(color: context.muted),
        ),
      ],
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
  Duration duration = const Duration(seconds: 4),
}) {
  final Color c = accent ?? AppColors.brandSoft;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        showCloseIcon: true,
        closeIconColor: Colors.white,
        content: Row(
          children: <Widget>[
            AppIcon(icon, color: c, size: 20),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(message)),
          ],
        ),
        action: action,
      ),
    );
}
