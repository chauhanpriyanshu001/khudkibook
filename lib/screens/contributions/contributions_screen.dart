import 'package:flutter/material.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/contribution_badge.dart';
import 'package:khudkibook/models/reward.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/contributions/contribution_review_screen.dart';
import 'package:khudkibook/screens/contributions/contribution_upload_screen.dart';
import 'package:khudkibook/screens/contributions/contribution_widgets.dart';
import 'package:khudkibook/services/auth_service.dart';
import 'package:khudkibook/services/contributions_repository.dart';
import 'package:khudkibook/services/contributions_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The contribution tab: what the student has uploaded, what they have
/// earned and what they can trade their points for.
///
/// The screen is one tab of the app shell, but it holds three of its own —
/// uploads, rewards and badges — so a student never has to leave the place
/// to see the whole story of their contribution.
class ContributionsScreen extends StatefulWidget {
  const ContributionsScreen({
    super.key,
    this.embedded = false,
    this.scrollController,
    this.repository,
    this.profile,
  });

  /// True when the screen lives inside the app shell.
  final bool embedded;

  /// The scroll controller of the shell, so tapping the tab again scrolls to
  /// the top.
  final ScrollController? scrollController;

  /// Injected in tests; the screen creates a Firestore one otherwise.
  final ContributionsRepository? repository;

  /// The signed-in student. Loaded from the profile when it is not given.
  final UserProfile? profile;

  @override
  State<ContributionsScreen> createState() => _ContributionsScreenState();
}

class _ContributionsScreenState extends State<ContributionsScreen>
    with SingleTickerProviderStateMixin {
  late final ContributionsRepository _repository =
      widget.repository ?? ContributionsService();

  late final ScrollController _uploadsController =
      widget.scrollController ?? ScrollController();
  final ScrollController _rewardsController = ScrollController();
  final ScrollController _badgesController = ScrollController();

  late final TabController _tabs = TabController(length: 3, vsync: this);

  UserProfile? _profile;
  bool _loadingProfile = true;

  Stream<List<Contribution>>? _contributions;
  Stream<ContributionStats>? _stats;
  Stream<List<RedemptionRequest>>? _redemptions;
  Stream<List<Reward>>? _rewards;

  /// The reward the student asked for, so the row can show a spinner.
  final Set<String> _busy = <String>{};

  @override
  void initState() {
    super.initState();
    final UserProfile? given = widget.profile;
    if (given != null) {
      _profile = given;
      _loadingProfile = false;
      _startStreams(given.uid);
    } else {
      _loadProfile();
    }
    _rewards = _repository.watchRewards();
  }

  @override
  void dispose() {
    _tabs.dispose();
    if (widget.scrollController == null) _uploadsController.dispose();
    _rewardsController.dispose();
    _badgesController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    UserProfile? profile;
    try {
      profile = await AuthService().getCurrentUserProfile();
    } catch (_) {
      profile = null;
    }
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _loadingProfile = false;
    });
    if (profile != null) _startStreams(profile.uid);
  }

  void _startStreams(String uid) {
    _contributions = _repository.watchMyContributions(uid);
    _stats = _repository.watchStats(uid);
    _redemptions = _repository.watchMyRedemptions(uid);
  }

  void _retry() {
    final UserProfile? profile = _profile;
    if (profile == null) {
      _loadProfile();
      return;
    }
    setState(() {
      _startStreams(profile.uid);
      _rewards = _repository.watchRewards();
    });
    if (_uploadsController.hasClients) _uploadsController.jumpTo(0);
  }

  Future<void> _redeem(Reward reward) async {
    final UserProfile? profile = _profile;
    if (profile == null || _busy.contains(reward.id)) return;

    final bool confirmed = await showConfirmSheet(
      context,
      title: 'Redeem ${reward.title}?',
      message: '${reward.cost} points leave your account. The team will get '
          'back to you on how to collect it.',
      confirmLabel: 'Redeem',
      icon: Icons.card_giftcard_outlined,
    ) ??
        false;
    if (!confirmed || !mounted) return;

    setState(() => _busy.add(reward.id));
    try {
      await _repository.redeem(reward, uid: profile.uid);
      if (!mounted) return;
      showAppSnack(
        context,
        '${reward.title} requested. We will let you know when it is ready.',
        icon: Icons.card_giftcard_outlined,
        accent: AppColors.success,
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        error is ContributionException
            ? error.message
            : 'Could not redeem that reward.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(reward.id));
    }
  }

  void _openUpload() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContributionUploadScreen(
          repository: _repository,
          profile: _profile,
        ),
      ),
    );
  }

  void _openReview() {
    final UserProfile? profile = _profile;
    if (profile == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContributionReviewScreen(
          moderator: profile,
          repository: _repository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final UserProfile? profile = _profile;

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Contribute'),
        titleSpacing: widget.embedded ? AppSpacing.lg : null,
        actions: <Widget>[
          if (profile?.isAdmin ?? false)
            IconButton(
              icon: const AppIcon(Icons.admin_panel_settings_outlined),
              tooltip: 'Moderation',
              onPressed: _openReview,
            ),
        ],
      ),
      body: _loadingProfile
          ? const SkeletonList(count: 4)
          : profile == null
              ? const AppEmptyState(
                  icon: Icons.cloud_upload_outlined,
                  title: 'Sign in to contribute',
                  subtitle: 'Sign in and you can share your notes with the '
                      'whole college.',
                )
              : StreamBuilder<ContributionStats>(
                  stream: _stats,
                  builder: (
                    BuildContext context,
                    AsyncSnapshot<ContributionStats> snapshot,
                  ) {
                    final ContributionStats stats =
                        snapshot.data ?? ContributionStats.empty;
                    return Column(
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.sm,
                            AppSpacing.lg,
                            AppSpacing.md,
                          ),
                          child: ContributionPointsHeader(
                            points: stats.points,
                            uploads: stats.uploads,
                            badges: stats.badges.length,
                          ),
                        ),
                        _ContributionsTabBar(controller: _tabs),
                        Expanded(
                          child: TabBarView(
                            controller: _tabs,
                            children: <Widget>[
                              _UploadsTab(
                                stream: _contributions,
                                controller: _uploadsController,
                                onRetry: _retry,
                                onUpload: _openUpload,
                              ),
                              _RewardsTab(
                                stream: _rewards,
                                redemptions: _redemptions,
                                controller: _rewardsController,
                                points: stats.points,
                                busy: _busy,
                                onRedeem: _redeem,
                                onRetry: _retry,
                              ),
                              _BadgesTab(
                                stats: stats,
                                controller: _badgesController,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
      floatingActionButton: profile == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _openUpload,
              icon: const AppIcon(Icons.upload_file_rounded),
              label: const Text('Upload'),
              backgroundColor: context.cs.primary,
              foregroundColor: Colors.white,
            ),
    );
  }
}

class _ContributionsTabBar extends StatelessWidget {
  const _ContributionsTabBar({required this.controller});

  final TabController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.surfaceAlt,
        borderRadius: AppRadius.all(AppRadius.pill),
      ),
      child: TabBar(
        controller: controller,
        indicator: BoxDecoration(
          color: context.cs.surface,
          borderRadius: AppRadius.all(AppRadius.pill),
          boxShadow: context.shadow1,
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: context.cs.onSurface,
        unselectedLabelColor: context.muted,
        labelStyle: context.tt.labelLarge,
        unselectedLabelStyle: context.tt.labelMedium,
        tabs: const <Widget>[
          Tab(text: 'Uploads'),
          Tab(text: 'Rewards'),
          Tab(text: 'Badges'),
        ],
      ),
    );
  }
}

class _UploadsTab extends StatelessWidget {
  const _UploadsTab({
    required this.stream,
    required this.controller,
    required this.onRetry,
    required this.onUpload,
  });

  final Stream<List<Contribution>>? stream;
  final ScrollController controller;
  final VoidCallback onRetry;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Contribution>>(
      stream: stream,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<Contribution>> snapshot,
      ) {
        final Object? error = snapshot.error;
        if (error != null) {
          return AppErrorState(message: error.toString(), onRetry: onRetry);
        }
        final List<Contribution>? items = snapshot.data;
        if (items == null) {
          return const SkeletonList(count: 3);
        }
        if (items.isEmpty) {
          return AppEmptyState(
            icon: Icons.cloud_upload_outlined,
            title: 'Nothing uploaded yet',
            subtitle: 'Share your notes and the whole college can use them.',
            actionLabel: 'Upload material',
            actionIcon: Icons.upload_file_rounded,
            onAction: onUpload,
          );
        }

        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.huge,
          ),
          children: <Widget>[
            SectionHeader(
              title: 'My uploads',
              subtitle: items.length == 1
                  ? 'One file in the queue.'
                  : '${items.length} files in the queue.',
            ),
            for (final Contribution contribution in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: ContributionCard(contribution: contribution),
              ),
          ],
        );
      },
    );
  }
}

class _RewardsTab extends StatelessWidget {
  const _RewardsTab({
    required this.stream,
    required this.redemptions,
    required this.controller,
    required this.points,
    required this.busy,
    required this.onRedeem,
    required this.onRetry,
  });

  final Stream<List<Reward>>? stream;
  final Stream<List<RedemptionRequest>>? redemptions;
  final ScrollController controller;
  final int points;
  final Set<String> busy;
  final ValueChanged<Reward> onRedeem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Reward>>(
      stream: stream,
      builder: (BuildContext context, AsyncSnapshot<List<Reward>> snapshot) {
        final Object? error = snapshot.error;
        if (error != null) {
          return AppErrorState(message: error.toString(), onRetry: onRetry);
        }
        final List<Reward>? rewards = snapshot.data;
        if (rewards == null) return const SkeletonList(count: 3);

        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.huge,
          ),
          children: <Widget>[
            SectionHeader(
              title: 'Rewards',
              subtitle: '$points points to spend.',
            ),
            for (final Reward reward in rewards)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RewardCard(
                  reward: reward,
                  points: points,
                  busy: busy.contains(reward.id),
                  onRedeem: () => onRedeem(reward),
                ),
              ),
            _MyRedemptions(stream: redemptions),
          ],
        );
      },
    );
  }
}

class _MyRedemptions extends StatelessWidget {
  const _MyRedemptions({required this.stream});

  final Stream<List<RedemptionRequest>>? stream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RedemptionRequest>>(
      stream: stream,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<RedemptionRequest>> snapshot,
      ) {
        final List<RedemptionRequest>? items = snapshot.data;
        if (items == null || items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: AppSpacing.md),
            const SectionHeader(
              title: 'My requests',
              subtitle: 'Where your redeemed rewards stand.',
            ),
            for (final RedemptionRequest request in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RedemptionTile(request: request),
              ),
          ],
        );
      },
    );
  }
}

class _BadgesTab extends StatelessWidget {
  const _BadgesTab({required this.stats, required this.controller});

  final ContributionStats stats;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final List<ContributionBadge> earned =
        ContributionBadges.order(stats.badges);
    final List<ContributionBadge> locked =
        ContributionBadges.locked(stats.badges);

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      children: <Widget>[
        SectionHeader(
          title: 'Badges',
          subtitle: earned.isEmpty
              ? 'Your first badge is one upload away.'
              : '${earned.length} of ${ContributionBadges.all.length} earned.',
        ),
        if (earned.isNotEmpty) ...<Widget>[
          for (final ContributionBadge badge in earned)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: BadgeTile(
                badge: badge,
                earned: true,
                uploads: stats.uploads,
                points: stats.points,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (locked.isNotEmpty)
          const SectionHeader(
            title: 'Still to earn',
            subtitle: 'Every upload brings the next one closer.',
          ),
        for (final ContributionBadge badge in locked)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: BadgeTile(
              badge: badge,
              earned: false,
              uploads: stats.uploads,
              points: stats.points,
            ),
          ),
      ],
    );
  }
}
