import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/widget/theme.dart';

/// Shimmering placeholder. Skeletons mirror the shape of the real content so
/// the layout does not jump when data arrives.
class Skeleton extends StatefulWidget {
  final double? width;
  final double? height;
  final double borderRadius;

  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
  });

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color base = MyTheme.skeletonBase(context);
    final Color highlight = MyTheme.skeletonHighlight(context);

    // Respect "reduce motion": show a static block instead of shimmering.
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final double t = _controller.value;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: <Color>[
                  base,
                  Color.lerp(base, highlight, t)!,
                  base,
                ],
                stops: const <double>[0.25, 0.5, 0.75],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Row placeholder matching a material list tile.
class SkeletonMaterialCard extends StatelessWidget {
  const SkeletonMaterialCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: AppRadius.all(AppRadius.lg),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: const Row(
        children: <Widget>[
          Skeleton(width: 48, height: 48, borderRadius: 14),
          SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Skeleton(width: double.infinity, height: 16),
                SizedBox(height: AppSpacing.sm),
                Skeleton(width: 140, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int count;

  const SkeletonList({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      itemBuilder: (_, __) => const SkeletonMaterialCard(),
    );
  }
}

/// Grid placeholder matching the home subject grid.
class SkeletonSubjectGrid extends StatelessWidget {
  final int count;

  const SkeletonSubjectGrid({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    // Hosted inside a SliverToBoxAdapter on Home, so it must size itself to
    // its own content instead of stretching to an unbounded height.
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: count,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.78,
      ),
      itemBuilder: (BuildContext context, int index) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: AppRadius.all(AppRadius.lg),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Skeleton(
                  width: double.infinity,
                  height: double.infinity,
                  borderRadius: 14,
                ),
              ),
              SizedBox(height: AppSpacing.md),
              Skeleton(width: double.infinity, height: 13),
              SizedBox(height: AppSpacing.sm),
              Skeleton(width: 70, height: 11),
            ],
          ),
        );
      },
    );
  }
}
