import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/reward.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/screens/contributions/contribution_widgets.dart';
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

/// The moderator console for the contribution system.
///
/// It mirrors the web admin panel:
/// * counters for pending, approved, rejected and the points awarded,
/// * the pending queue with a PDF preview, approve and reject,
/// * the approved and rejected history,
/// * the rewards catalogue (add, edit, retire, delete, seed defaults),
/// * every reward request, with fulfil and reject actions.
class ContributionReviewScreen extends StatefulWidget {
  const ContributionReviewScreen({
    super.key,
    required this.moderator,
    this.repository,
  });

  final UserProfile moderator;

  /// Injected in tests; the screen creates a Firestore one otherwise.
  final ContributionsRepository? repository;

  @override
  State<ContributionReviewScreen> createState() =>
      _ContributionReviewScreenState();
}

class _ContributionReviewScreenState extends State<ContributionReviewScreen>
    with SingleTickerProviderStateMixin {
  late final ContributionsRepository _repository =
      widget.repository ?? ContributionsService();

  late final TabController _tabs = TabController(length: 5, vsync: this);

  late Stream<List<Contribution>> _contributions =
      _repository.watchAllContributions();
  late Stream<List<Reward>> _rewards = _repository.watchAllRewards();
  late Stream<List<RedemptionRequest>> _redemptions =
      _repository.watchAllRedemptions();

  /// The rows whose action is in flight.
  final Set<String> _busy = <String>{};
  bool _seeding = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _contributions = _repository.watchAllContributions();
      _rewards = _repository.watchAllRewards();
      _redemptions = _repository.watchAllRedemptions();
    });
  }

  Future<void> _approve(Contribution contribution) async {
    if (_busy.contains(contribution.id)) return;
    setState(() => _busy.add(contribution.id));
    try {
      final int today = await _repository.approvalsToday(contribution.uid);
      if (!mounted) return;
      if (today >= ContributionsService.dailyApprovalCap) {
        final bool proceed = await showConfirmSheet(
              context,
              title: 'Approve anyway?',
              message:
                  '${_studentName(contribution)} already has $today approvals '
                  'today. The daily cap is '
                  '${ContributionsService.dailyApprovalCap}.',
              confirmLabel: 'Approve',
              icon: Icons.warning_amber_rounded,
            ) ??
            false;
        if (!proceed || !mounted) return;
      }

      final int points = ContributionsService.pointsFor(contribution.type);
      await _repository.review(
        contribution.id,
        approve: true,
        adminId: widget.moderator.uid,
        points: points,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        'Approved. $points points added.',
        icon: Icons.check_circle_outline_rounded,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not approve that upload.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(contribution.id));
    }
  }

  Future<void> _reject(Contribution contribution) async {
    if (_busy.contains(contribution.id)) return;
    final String? note = await _askForText(
      title: 'Turn down this upload?',
      hint: 'The student reads this reason, so write it for them.',
      confirmLabel: 'Turn down',
      destructive: true,
    );
    if (note == null || !mounted) return;

    setState(() => _busy.add(contribution.id));
    try {
      await _repository.review(
        contribution.id,
        approve: false,
        adminId: widget.moderator.uid,
        note: note,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        'Turned down. The student can send a better file.',
        icon: Icons.cancel_outlined,
        accent: AppColors.warning,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not turn that upload down.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(contribution.id));
    }
  }

  Future<void> _preview(Contribution contribution) async {
    if (contribution.downloadUrl.isEmpty) {
      showAppSnack(
        context,
        'This upload has no file link yet.',
        icon: Icons.link_off_rounded,
        accent: AppColors.warning,
      );
      return;
    }
    if (_busy.contains(contribution.id)) return;
    setState(() => _busy.add(contribution.id));
    try {
      final dir = await getTemporaryDirectory();
      final String path =
          '${dir.path}/contribution_${contribution.id}.pdf';
      await Dio().download(
        contribution.downloadUrl,
        path,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (int? status) => status != null && status < 400,
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfReaderScreen(
            title: contribution.title.isEmpty
                ? 'Contribution'
                : contribution.title,
            filePath: path,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not open that file.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(contribution.id));
    }
  }

  Future<void> _handleRequest(
    RedemptionRequest request, {
    required bool fulfil,
  }) async {
    if (_busy.contains(request.id)) return;
    final String? note = await _askForText(
      title: fulfil ? 'Give this reward' : 'Turn down this request',
      hint: fulfil
          ? 'Paste the voucher code, or write how it was delivered. The '
              'student sees this.'
          : 'Tell the student why. The points go back on their account.',
      confirmLabel: fulfil ? 'Mark as given' : 'Turn down',
      destructive: !fulfil,
    );
    if (note == null || !mounted) return;
    if (fulfil && note.isEmpty) {
      showAppSnack(
        context,
        'Add the code or a delivery note before marking it given.',
        icon: Icons.info_outline_rounded,
        accent: AppColors.warning,
      );
      return;
    }

    setState(() => _busy.add(request.id));
    try {
      await _repository.handleRedemption(
        request.id,
        fulfil: fulfil,
        adminId: widget.moderator.uid,
        note: note,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        fulfil
            ? 'Marked as given.'
            : 'Turned down. The points are back on the account.',
        icon: fulfil
            ? Icons.check_circle_outline_rounded
            : Icons.undo_rounded,
        accent: fulfil ? AppColors.success : AppColors.warning,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not answer that request.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(request.id));
    }
  }

  Future<void> _addReward() async {
    final Reward? reward = await showModalBottomSheet<Reward>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => const _RewardEditorSheet(),
    );
    if (reward == null || !mounted) return;
    try {
      await _repository.createReward(reward);
      if (!mounted) return;
      showAppSnack(
        context,
        'Reward added.',
        icon: Icons.add_circle_outline_rounded,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not add that reward.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _editReward(Reward reward) async {
    final Reward? edited = await showModalBottomSheet<Reward>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => _RewardEditorSheet(reward: reward),
    );
    if (edited == null || !mounted) return;
    try {
      await _repository.updateReward(edited);
      if (!mounted) return;
      showAppSnack(
        context,
        'Reward saved.',
        icon: Icons.check_circle_outline_rounded,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not save that reward.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    }
  }

  Future<void> _toggleReward(Reward reward) async {
    if (_busy.contains(reward.id)) return;
    setState(() => _busy.add(reward.id));
    try {
      await _repository.updateReward(
        reward.copyWith(active: !reward.active),
      );
      if (!mounted) return;
      showAppSnack(
        context,
        reward.active ? 'Reward retired.' : 'Reward is live again.',
        icon: reward.active
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not change that reward.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(reward.id));
    }
  }

  Future<void> _deleteReward(Reward reward) async {
    final bool confirmed = await showConfirmSheet(
          context,
          title: 'Delete this reward?',
          message: 'Students will no longer see "${reward.title}" in the '
              'rewards list. Requests already made are not touched.',
          confirmLabel: 'Delete',
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _busy.add(reward.id));
    try {
      await _repository.deleteReward(reward.id);
      if (!mounted) return;
      showAppSnack(
        context,
        'Reward deleted.',
        icon: Icons.delete_outline_rounded,
        accent: AppColors.warning,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not delete that reward.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _busy.remove(reward.id));
    }
  }

  Future<void> _seedRewards() async {
    if (_seeding) return;
    final bool confirmed = await showConfirmSheet(
          context,
          title: 'Seed the default catalogue?',
          message: 'The default rewards are added. Rewards with the same title '
              'are skipped, so it is safe to run again.',
          confirmLabel: 'Seed',
          icon: Icons.auto_awesome_outlined,
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _seeding = true);
    try {
      final int added = await _repository.seedDefaultRewards();
      if (!mounted) return;
      showAppSnack(
        context,
        added == 0
            ? 'Nothing to add — the catalogue is already seeded.'
            : 'Seeded $added rewards.',
        icon: Icons.auto_awesome_outlined,
        accent: AppColors.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not seed the catalogue.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  /// A sheet that asks for a line of text. Returns null when cancelled.
  Future<String?> _askForText({
    required String title,
    required String hint,
    required String confirmLabel,
    bool destructive = false,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (BuildContext sheetContext) => _TextPromptSheet(
        title: title,
        hint: hint,
        confirmLabel: confirmLabel,
        destructive: destructive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        title: const Text('Moderation'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: context.cs.onSurface,
            unselectedLabelColor: context.muted,
            tabs: const <Widget>[
              Tab(text: 'Pending'),
              Tab(text: 'Approved'),
              Tab(text: 'Rejected'),
              Tab(text: 'Rewards'),
              Tab(text: 'Redemptions'),
            ],
          ),
        ),
      ),
      body: StreamBuilder<List<Contribution>>(
        stream: _contributions,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<Contribution>> snapshot,
        ) {
          final List<Contribution>? contributions = snapshot.data;
          final Object? error = snapshot.error;
          return Column(
            children: <Widget>[
              _AdminStats(contributions: contributions),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: <Widget>[
                    _ContributionQueue(
                      contributions: contributions,
                      error: error,
                      status: ContributionStatus.pending,
                      busy: _busy,
                      onRetry: _retry,
                      onApprove: _approve,
                      onReject: _reject,
                      onPreview: _preview,
                    ),
                    _ContributionQueue(
                      contributions: contributions,
                      error: error,
                      status: ContributionStatus.approved,
                      busy: _busy,
                      onRetry: _retry,
                      onApprove: _approve,
                      onReject: _reject,
                      onPreview: _preview,
                    ),
                    _ContributionQueue(
                      contributions: contributions,
                      error: error,
                      status: ContributionStatus.rejected,
                      busy: _busy,
                      onRetry: _retry,
                      onApprove: _approve,
                      onReject: _reject,
                      onPreview: _preview,
                    ),
                    _RewardsAdmin(
                      stream: _rewards,
                      busy: _busy,
                      seeding: _seeding,
                      onRetry: _retry,
                      onAdd: _addReward,
                      onEdit: _editReward,
                      onToggle: _toggleReward,
                      onDelete: _deleteReward,
                      onSeed: _seedRewards,
                    ),
                    _RedemptionsAdmin(
                      stream: _redemptions,
                      busy: _busy,
                      onRetry: _retry,
                      onFulfil: (RedemptionRequest request) =>
                          _handleRequest(request, fulfil: true),
                      onReject: (RedemptionRequest request) =>
                          _handleRequest(request, fulfil: false),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _studentName(Contribution contribution) {
    if (contribution.displayName.isNotEmpty) return contribution.displayName;
    if (contribution.email.isNotEmpty) return contribution.email;
    return 'This student';
  }
}

class _AdminStats extends StatelessWidget {
  const _AdminStats({required this.contributions});

  final List<Contribution>? contributions;

  @override
  Widget build(BuildContext context) {
    final List<Contribution> items =
        contributions ?? const <Contribution>[];
    final int pending = items
        .where((Contribution c) => c.status == ContributionStatus.pending)
        .length;
    final int approved = items
        .where((Contribution c) => c.status == ContributionStatus.approved)
        .length;
    final int rejected = items
        .where((Contribution c) => c.status == ContributionStatus.rejected)
        .length;
    final int points = items.fold<int>(
      0,
      (int sum, Contribution c) => sum + c.pointsAwarded,
    );

    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        children: <Widget>[
          _StatTile(
            label: 'Pending',
            value: '$pending',
            icon: Icons.schedule_rounded,
            color: AppColors.warning,
          ),
          _StatTile(
            label: 'Approved',
            value: '$approved',
            icon: Icons.check_circle_outline_rounded,
            color: AppColors.success,
          ),
          _StatTile(
            label: 'Rejected',
            value: '$rejected',
            icon: Icons.cancel_outlined,
            color: AppColors.danger,
          ),
          _StatTile(
            label: 'Points',
            value: '$points',
            icon: Icons.star_rounded,
            color: AppColors.amber,
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 116,
      margin: const EdgeInsets.only(right: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.surfaceAlt,
        borderRadius: AppRadius.all(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Row(
            children: <Widget>[
              AppIcon(icon, size: 16, color: color),
              const SizedBox(width: AppSpacing.xs + 1),
              Text(
                label,
                style: context.tt.labelSmall!.copyWith(color: context.muted),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + 1),
          Text(value, style: context.tt.titleLarge),
        ],
      ),
    );
  }
}

class _ContributionQueue extends StatelessWidget {
  const _ContributionQueue({
    required this.contributions,
    required this.error,
    required this.status,
    required this.busy,
    required this.onRetry,
    required this.onApprove,
    required this.onReject,
    required this.onPreview,
  });

  final List<Contribution>? contributions;
  final Object? error;
  final ContributionStatus status;
  final Set<String> busy;
  final VoidCallback onRetry;
  final ValueChanged<Contribution> onApprove;
  final ValueChanged<Contribution> onReject;
  final ValueChanged<Contribution> onPreview;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return AppErrorState(message: error.toString(), onRetry: onRetry);
    }
    if (contributions == null) return const SkeletonList(count: 3);

    final List<Contribution> items = contributions!
        .where((Contribution c) => c.status == status)
        .toList();
    if (items.isEmpty) {
      return AppEmptyState(
        icon: _emptyIcon(status),
        title: _emptyTitle(status),
        subtitle: _emptySubtitle(status),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      children: <Widget>[
        SectionHeader(
          title: _sectionTitle(status),
          subtitle:
              items.length == 1 ? 'One upload.' : '${items.length} uploads.',
        ),
        for (final Contribution contribution in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _AdminContributionCard(
              contribution: contribution,
              busy: busy.contains(contribution.id),
              onApprove: status == ContributionStatus.pending
                  ? () => onApprove(contribution)
                  : null,
              onReject: status == ContributionStatus.pending
                  ? () => onReject(contribution)
                  : null,
              onPreview: () => onPreview(contribution),
            ),
          ),
      ],
    );
  }

  IconData _emptyIcon(ContributionStatus status) {
    switch (status) {
      case ContributionStatus.pending:
        return Icons.inbox_outlined;
      case ContributionStatus.approved:
        return Icons.check_circle_outline_rounded;
      case ContributionStatus.rejected:
        return Icons.cancel_outlined;
    }
  }

  String _emptyTitle(ContributionStatus status) {
    switch (status) {
      case ContributionStatus.pending:
        return 'Nothing to review';
      case ContributionStatus.approved:
        return 'No approved uploads yet';
      case ContributionStatus.rejected:
        return 'No rejected uploads';
    }
  }

  String _emptySubtitle(ContributionStatus status) {
    switch (status) {
      case ContributionStatus.pending:
        return 'New uploads will show up here.';
      case ContributionStatus.approved:
        return 'Approved material appears here.';
      case ContributionStatus.rejected:
        return 'Turned down uploads appear here.';
    }
  }

  String _sectionTitle(ContributionStatus status) {
    switch (status) {
      case ContributionStatus.pending:
        return 'Waiting';
      case ContributionStatus.approved:
        return 'Approved';
      case ContributionStatus.rejected:
        return 'Rejected';
    }
  }
}

class _AdminContributionCard extends StatelessWidget {
  const _AdminContributionCard({
    required this.contribution,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onPreview,
  });

  final Contribution contribution;
  final bool busy;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final DateFormat date = DateFormat('d MMM yyyy · h:mm a');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GradientIconTile(
                icon: contribution.type.icon,
                color: AppColors.forType(_typeKey(contribution.type)),
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      contribution.title.isEmpty
                          ? contribution.type.label
                          : contribution.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contribution.type.label,
                      style: context.tt.labelSmall!.copyWith(
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ContributionStatusPill(status: contribution.status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _MetaLine(
            icon: Icons.person_outline_rounded,
            text: _studentLine(contribution),
          ),
          _MetaLine(
            icon: Icons.menu_book_outlined,
            text: _subjectLine(contribution),
          ),
          _MetaLine(
            icon: Icons.schedule_rounded,
            text: _submittedLine(contribution, date),
          ),
          if (contribution.fileName.isNotEmpty)
            _MetaLine(
              icon: Icons.picture_as_pdf_outlined,
              text: contribution.readableSize.isEmpty
                  ? contribution.fileName
                  : '${contribution.fileName} · ${contribution.readableSize}',
            ),
          if (contribution.description.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              contribution.description,
              style: context.tt.bodySmall!.copyWith(color: context.muted),
            ),
          ],
          if (contribution.isRejected &&
              contribution.rejectionNote.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.08),
                borderRadius: AppRadius.all(AppRadius.sm),
              ),
              child: Text(
                contribution.rejectionNote,
                style: context.tt.bodySmall!.copyWith(
                  color: AppColors.danger,
                ),
              ),
            ),
          ],
          if (contribution.isApproved &&
              contribution.pointsAwarded > 0) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            AppPill(
              label: '+${contribution.pointsAwarded} pts',
              icon: Icons.star_rounded,
              color: AppColors.amber,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.end,
            children: <Widget>[
              TextButton.icon(
                onPressed: busy ? null : onPreview,
                icon: const AppIcon(Icons.visibility_outlined, size: 16),
                label: const Text('Preview'),
              ),
              if (contribution.downloadUrl.isNotEmpty)
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () => _copyLink(context, contribution.downloadUrl),
                  icon: const AppIcon(Icons.link_rounded, size: 16),
                  label: const Text('Copy link'),
                ),
              if (onReject != null)
                TextButton(
                  onPressed: busy ? null : onReject,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                  ),
                  child: const Text('Turn down'),
                ),
              if (onApprove != null)
                FilledButton(
                  onPressed: busy ? null : onApprove,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Approve'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _studentLine(Contribution contribution) {
    final List<String> parts = <String>[
      if (contribution.displayName.isNotEmpty) contribution.displayName,
      if (contribution.college.isNotEmpty) contribution.college,
      if (contribution.email.isNotEmpty) contribution.email,
    ];
    return parts.isEmpty ? 'Unknown student' : parts.join(' · ');
  }

  String _subjectLine(Contribution contribution) {
    final List<String> parts = <String>[
      if (contribution.subjectLabel.isNotEmpty) contribution.subjectLabel,
      if (contribution.branch.isNotEmpty) contribution.branch,
      if (contribution.sem.isNotEmpty) 'Sem ${contribution.sem}',
    ];
    return parts.isEmpty ? 'No subject' : parts.join(' · ');
  }

  String _submittedLine(Contribution contribution, DateFormat date) {
    final List<String> parts = <String>[
      if (contribution.year.isNotEmpty) 'Year ${contribution.year}',
      if (contribution.submittedAt != null)
        'Sent ${date.format(contribution.submittedAt!)}',
    ];
    return parts.isEmpty ? 'No date' : parts.join(' · ');
  }

  Future<void> _copyLink(BuildContext context, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    showAppSnack(
      context,
      'Link copied. Open it in a browser to check the file.',
      icon: Icons.link_rounded,
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AppIcon(icon, size: 14, color: context.muted),
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          Expanded(
            child: Text(
              text,
              style: context.tt.labelSmall!.copyWith(color: context.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardsAdmin extends StatelessWidget {
  const _RewardsAdmin({
    required this.stream,
    required this.busy,
    required this.seeding,
    required this.onRetry,
    required this.onAdd,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
    required this.onSeed,
  });

  final Stream<List<Reward>> stream;
  final Set<String> busy;
  final bool seeding;
  final VoidCallback onRetry;
  final VoidCallback onAdd;
  final ValueChanged<Reward> onEdit;
  final ValueChanged<Reward> onToggle;
  final ValueChanged<Reward> onDelete;
  final VoidCallback onSeed;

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
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.huge,
          ),
          children: <Widget>[
            const SectionHeader(
              title: 'Rewards',
              subtitle: 'What students can trade their points for.',
            ),
            Row(
              children: <Widget>[
                FilledButton.icon(
                  onPressed: onAdd,
                  icon: const AppIcon(Icons.add_rounded, size: 18),
                  label: const Text('Add reward'),
                ),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: seeding ? null : onSeed,
                  icon: const AppIcon(Icons.auto_awesome_outlined, size: 16),
                  label: Text(seeding ? 'Seeding…' : 'Seed defaults'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (rewards.isEmpty)
              const AppEmptyState(
                icon: Icons.card_giftcard_outlined,
                title: 'No rewards yet',
                subtitle: 'Add one, or seed the default catalogue.',
              )
            else
              for (final Reward reward in rewards)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _AdminRewardCard(
                    reward: reward,
                    busy: busy.contains(reward.id),
                    onEdit: () => onEdit(reward),
                    onToggle: () => onToggle(reward),
                    onDelete: () => onDelete(reward),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _AdminRewardCard extends StatelessWidget {
  const _AdminRewardCard({
    required this.reward,
    required this.busy,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final Reward reward;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GradientIconTile(icon: reward.icon, color: AppColors.amber),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      reward.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reward.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.bodySmall!.copyWith(
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppPill(
                label: reward.active ? 'Active' : 'Retired',
                color: reward.active ? AppColors.success : context.muted,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              AppPill(
                label: '${reward.cost} points',
                icon: Icons.star_rounded,
                color: AppColors.amber,
              ),
              AppPill(label: reward.type.label, color: context.muted),
              AppPill(
                label: reward.stock < 0
                    ? 'Out of stock'
                    : reward.stock > 0
                        ? 'Stock ${reward.stock}'
                        : 'Unlimited',
                color: context.muted,
              ),
              if (reward.sponsorName.isNotEmpty)
                AppPill(
                  label: reward.sponsorName,
                  icon: Icons.handshake_outlined,
                  color: AppColors.info,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.end,
            children: <Widget>[
              TextButton.icon(
                onPressed: busy ? null : onEdit,
                icon: const AppIcon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
              ),
              TextButton.icon(
                onPressed: busy ? null : onToggle,
                icon: AppIcon(
                  reward.active
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 16,
                ),
                label: Text(reward.active ? 'Retire' : 'Activate'),
              ),
              TextButton.icon(
                onPressed: busy ? null : onDelete,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.danger,
                ),
                icon: const AppIcon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RedemptionsAdmin extends StatelessWidget {
  const _RedemptionsAdmin({
    required this.stream,
    required this.busy,
    required this.onRetry,
    required this.onFulfil,
    required this.onReject,
  });

  final Stream<List<RedemptionRequest>> stream;
  final Set<String> busy;
  final VoidCallback onRetry;
  final ValueChanged<RedemptionRequest> onFulfil;
  final ValueChanged<RedemptionRequest> onReject;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RedemptionRequest>>(
      stream: stream,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<RedemptionRequest>> snapshot,
      ) {
        final Object? error = snapshot.error;
        if (error != null) {
          return AppErrorState(message: error.toString(), onRetry: onRetry);
        }
        final List<RedemptionRequest>? items = snapshot.data;
        if (items == null) return const SkeletonList(count: 2);

        if (items.isEmpty) {
          return const AppEmptyState(
            icon: Icons.card_giftcard_outlined,
            title: 'No reward requests',
            subtitle: 'When a student asks for a reward it shows up here.',
          );
        }

        final DateFormat date = DateFormat('d MMM yyyy · h:mm a');

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.huge,
          ),
          children: <Widget>[
            const SectionHeader(
              title: 'Reward requests',
              subtitle: 'Give the reward, or turn it down — the points go back.',
            ),
            for (final RedemptionRequest request in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: _AdminRedemptionCard(
                  request: request,
                  busy: busy.contains(request.id),
                  date: date,
                  onFulfil: request.isWaiting
                      ? () => onFulfil(request)
                      : null,
                  onReject: request.isWaiting
                      ? () => onReject(request)
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AdminRedemptionCard extends StatelessWidget {
  const _AdminRedemptionCard({
    required this.request,
    required this.busy,
    required this.date,
    required this.onFulfil,
    required this.onReject,
  });

  final RedemptionRequest request;
  final bool busy;
  final DateFormat date;
  final VoidCallback? onFulfil;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final String who = request.userName.isEmpty ? request.uid : request.userName;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const GradientIconTile(
                icon: Icons.card_giftcard_outlined,
                color: AppColors.amber,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      request.rewardTitle.isEmpty
                          ? 'Reward'
                          : request.rewardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      who,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.bodySmall!.copyWith(
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppPill(
                label: request.status.label,
                color: request.status.color,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              AppPill(
                label: '${request.cost} points',
                icon: Icons.star_rounded,
                color: AppColors.amber,
              ),
              if (request.createdAt != null)
                AppPill(
                  label: date.format(request.createdAt!),
                  icon: Icons.schedule_rounded,
                  color: context.muted,
                ),
            ],
          ),
          if (request.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: context.surfaceAlt,
                borderRadius: AppRadius.all(AppRadius.sm),
              ),
              child: Text(
                request.note,
                style: context.tt.bodySmall!.copyWith(color: context.muted),
              ),
            ),
          ],
          if (onFulfil != null || onReject != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                if (onReject != null)
                  TextButton(
                    onPressed: busy ? null : onReject,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: const Text('Turn down'),
                  ),
                const Spacer(),
                if (onFulfil != null)
                  FilledButton(
                    onPressed: busy ? null : onFulfil,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Given'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RewardEditorSheet extends StatefulWidget {
  const _RewardEditorSheet({this.reward});

  final Reward? reward;

  @override
  State<_RewardEditorSheet> createState() => _RewardEditorSheetState();
}

class _RewardEditorSheetState extends State<_RewardEditorSheet> {
  late final TextEditingController _title =
      TextEditingController(text: widget.reward?.title ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.reward?.description ?? '');
  late final TextEditingController _cost = TextEditingController(
    text: widget.reward == null ? '' : '${widget.reward!.cost}',
  );
  late final TextEditingController _stock = TextEditingController(
    text: widget.reward == null || widget.reward!.stock == 0
        ? ''
        : '${widget.reward!.stock}',
  );
  late final TextEditingController _sponsor =
      TextEditingController(text: widget.reward?.sponsorName ?? '');

  late RewardType _type = widget.reward?.type ?? RewardType.digital;
  late bool _active = widget.reward?.active ?? true;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _cost.dispose();
    _stock.dispose();
    _sponsor.dispose();
    super.dispose();
  }

  void _save() {
    final String title = _title.text.trim();
    final int? cost = int.tryParse(_cost.text.trim());
    if (title.isEmpty) {
      setState(() => _error = 'Give the reward a title.');
      return;
    }
    if (cost == null || cost <= 0) {
      setState(() => _error = 'Point cost must be a positive number.');
      return;
    }
    final int stock = int.tryParse(_stock.text.trim()) ?? 0;

    Navigator.of(context).pop(
      Reward(
        id: widget.reward?.id ?? '',
        title: title,
        description: _description.text.trim(),
        type: _type,
        cost: cost,
        stock: stock,
        active: _active,
        sponsorName: _sponsor.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.xl,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.reward == null ? 'Add reward' : 'Edit reward',
              style: context.tt.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _description,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _cost,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Point cost',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    controller: _stock,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Stock (empty = unlimited)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<RewardType>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: 'Type',
                border: OutlineInputBorder(),
              ),
              items: const <DropdownMenuItem<RewardType>>[
                DropdownMenuItem<RewardType>(
                  value: RewardType.digital,
                  child: Text('Digital'),
                ),
                DropdownMenuItem<RewardType>(
                  value: RewardType.sponsor,
                  child: Text('Sponsor'),
                ),
              ],
              onChanged: (RewardType? value) {
                if (value == null) return;
                setState(() => _type = value);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _sponsor,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Sponsor name (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              subtitle: const Text('Students can see and redeem it.'),
              value: _active,
              onChanged: (bool value) => setState(() => _active = value),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: context.tt.bodySmall!.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _save,
                  child: Text(
                    widget.reward == null ? 'Add reward' : 'Save',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TextPromptSheet extends StatefulWidget {
  const _TextPromptSheet({
    required this.title,
    required this.hint,
    required this.confirmLabel,
    required this.destructive,
  });

  final String title;
  final String hint;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_TextPromptSheet> createState() => _TextPromptSheetState();
}

class _TextPromptSheetState extends State<_TextPromptSheet> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.xl,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.title, style: context.tt.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Text(
            widget.hint,
            style: context.tt.bodySmall!.copyWith(color: context.muted),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Write it here',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: widget.destructive
                      ? AppColors.danger
                      : context.cs.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  Navigator.of(context).pop(_controller.text.trim());
                },
                child: Text(widget.confirmLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The type of a contribution in the vocabulary of the library.
String _typeKey(ContributionType type) {
  switch (type) {
    case ContributionType.notes:
      return 'notes';
    case ContributionType.practical:
      return 'book';
    case ContributionType.pyq:
      return 'paper';
    case ContributionType.paperSolution:
      return 'syllabus';
  }
}
