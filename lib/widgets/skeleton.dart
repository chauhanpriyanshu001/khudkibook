import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';

/// A single, shared shimmer clock for the whole app.
///
/// Every skeleton used to own an `AnimationController`. A subject grid with
/// six placeholder tiles meant six tickers, six rebuilds and six chances to
/// miss a frame. Now one ticker drives a [ValueNotifier] and every skeleton
/// simply listens to it — and it only runs while at least one skeleton is
/// actually on screen.
class ShimmerClock {
  ShimmerClock._();

  static final ShimmerClock instance = ShimmerClock._();

  /// 0 → 1 → 0 loop, shared by every skeleton.
  final ValueNotifier<double> phase = ValueNotifier<double>(0);

  Ticker? _ticker;
  int _listeners = 0;

  void _attach() {
    _listeners += 1;
    if (_listeners == 1) {
      _ticker ??= Ticker(_onTick)..start();
    }
  }

  void _detach() {
    _listeners -= 1;
    if (_listeners <= 0) {
      _listeners = 0;
      _ticker?.stop();
    }
  }

  void _onTick(Duration elapsed) {
    const int period = 1200;
    final int ms = elapsed.inMilliseconds % period;
    phase.value = ms / period;
  }
}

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

class _SkeletonState extends State<Skeleton> {
  @override
  void initState() {
    super.initState();
    ShimmerClock.instance._attach();
  }

  @override
  void dispose() {
    ShimmerClock.instance._detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color base = context.skeletonBase;
    final Color highlight = context.skeletonHighlight;

    // Respect "reduce motion": show a static block instead of shimmering.
    if (MediaQuery.maybeOf(context)?.disableAnimations == true) {
      return _block(base);
    }

    return ExcludeSemantics(
      child: ValueListenableBuilder<double>(
        valueListenable: ShimmerClock.instance.phase,
        builder: (BuildContext context, double t, Widget? child) {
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

  Widget _block(Color base) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(widget.borderRadius),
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
        color: context.cs.surface,
        borderRadius: AppRadius.all(AppRadius.lg),
        border: Border.all(color: context.outlineSoft),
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
            color: context.cs.surface,
            borderRadius: AppRadius.all(AppRadius.lg),
            border: Border.all(color: context.outlineSoft),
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
