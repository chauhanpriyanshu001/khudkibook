import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/contribution_badge.dart';
import 'package:khudkibook/models/reward.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/ui.dart';

/// The hero of the contribution tab: points, uploads and badges in one line.
class ContributionPointsHeader extends StatelessWidget {
  final int points;
  final int uploads;
  final int badges;

  const ContributionPointsHeader({
    super.key,
    required this.points,
    required this.uploads,
    required this.badges,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.brandGradient,
        ),
        borderRadius: AppRadius.all(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '$points',
                style: context.tt.displayMedium!.copyWith(color: Colors.white),
              ),
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  points == 1 ? 'point' : 'points',
                  style: context.tt.labelMedium!.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              _HeaderStat(
                icon: Icons.upload_file_rounded,
                value: '$uploads',
                label: uploads == 1 ? 'upload' : 'uploads',
              ),
              const SizedBox(width: AppSpacing.xl),
              _HeaderStat(
                icon: Icons.workspace_premium_outlined,
                value: '$badges',
                label: badges == 1 ? 'badge' : 'badges',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppIcon(icon, size: 15, color: Colors.white.withValues(alpha: 0.9)),
        const SizedBox(width: AppSpacing.xs + 1),
        Text(
          value,
          style: context.tt.titleSmall!.copyWith(color: Colors.white),
        ),
        const SizedBox(width: AppSpacing.xs + 1),
        Text(
          label,
          style: context.tt.labelSmall!.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}

/// The status of an upload, in the colours the app uses everywhere else.
class ContributionStatusPill extends StatelessWidget {
  final ContributionStatus status;

  const ContributionStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return AppPill(
      label: status.label,
      icon: status.icon,
      color: status.color,
    );
  }
}

/// One upload, as the student sees it in "My uploads".
class ContributionCard extends StatelessWidget {
  final Contribution contribution;
  final Widget? actions;

  const ContributionCard({
    super.key,
    required this.contribution,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final bool rejected = contribution.isRejected;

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
                      contribution.subjectLabel.isEmpty
                          ? contribution.type.label
                          : contribution.subjectLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          context.tt.bodySmall!.copyWith(color: context.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ContributionStatusPill(status: contribution.status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              if (contribution.year.isNotEmpty)
                AppPill(label: contribution.year, color: context.muted),
              if (contribution.year.isNotEmpty &&
                  contribution.fileName.isNotEmpty)
                const SizedBox(width: AppSpacing.sm),
              if (contribution.fileName.isNotEmpty)
                Expanded(
                  child: Text(
                    contribution.readableSize.isEmpty
                        ? contribution.fileName
                        : '${contribution.fileName} · ${contribution.readableSize}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        context.tt.labelSmall!.copyWith(color: context.muted),
                  ),
                ),
              if (contribution.isApproved && contribution.pointsAwarded > 0)
                AppPill(
                  label: '+${contribution.pointsAwarded} pts',
                  icon: Icons.star_rounded,
                  color: AppColors.amber,
                ),
            ],
          ),
          if (rejected && contribution.rejectionNote.isNotEmpty) ...<Widget>[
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
          if (actions != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            actions!,
          ],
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

/// One badge, earned or still locked.
class BadgeTile extends StatelessWidget {
  final ContributionBadge badge;
  final bool earned;
  final int uploads;
  final int points;

  const BadgeTile({
    super.key,
    required this.badge,
    required this.earned,
    required this.uploads,
    required this.points,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = badgeAccent(badge.id);
    final double progress = badge.progress(uploads: uploads, points: points);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: earned
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        accent.withValues(alpha: 0.9),
                        accent.withValues(alpha: 0.55),
                      ],
                    )
                  : null,
              color: earned ? null : context.surfaceAlt,
              border: earned ? null : Border.all(color: context.outlineSoft),
            ),
            child: Center(
              child: AppIcon(
                earned ? badge.icon : Icons.lock_outline_rounded,
                size: 20,
                color: earned ? Colors.white : context.muted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  badge.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  badge.description,
                  style: context.tt.bodySmall!.copyWith(color: context.muted),
                ),
                if (!earned) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: AppRadius.all(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      backgroundColor: context.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    badge.requirement(uploads: uploads, points: points),
                    style:
                        context.tt.labelSmall!.copyWith(color: context.muted),
                  ),
                ],
              ],
            ),
          ),
          if (earned)
            const Padding(
              padding: EdgeInsets.only(left: AppSpacing.sm),
              child: AppPill(
                label: 'Earned',
                icon: Icons.check_rounded,
                color: AppColors.success,
              ),
            ),
        ],
      ),
    );
  }
}

/// One reward on offer.
class RewardCard extends StatelessWidget {
  final Reward reward;
  final int points;
  final bool busy;
  final VoidCallback onRedeem;

  const RewardCard({
    super.key,
    required this.reward,
    required this.points,
    required this.busy,
    required this.onRedeem,
  });

  @override
  Widget build(BuildContext context) {
    final bool affordable = points >= reward.cost;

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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reward.description,
                      style:
                          context.tt.bodySmall!.copyWith(color: context.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              AppPill(
                label: '${reward.cost} points',
                icon: Icons.star_rounded,
                color: AppColors.amber,
              ),
              const SizedBox(width: AppSpacing.sm),
              AppPill(label: reward.type.label, color: context.muted),
              const Spacer(),
              FilledButton(
                onPressed: (busy || !affordable || !reward.isAvailable)
                    ? null
                    : onRedeem,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(affordable ? 'Redeem' : 'Need ${reward.cost}'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One reward request of the student.
class RedemptionTile extends StatelessWidget {
  final RedemptionRequest request;

  const RedemptionTile({super.key, required this.request});

  String get _note => request.note.trim();

  bool get _isVoucher {
    final String title = request.rewardTitle.toLowerCase();
    return title.contains('amazon') ||
        title.contains('gift') ||
        title.contains('voucher') ||
        title.contains('coupon');
  }

  String get _noteLabel {
    if (request.status == RedemptionStatus.rejected) return 'Admin note';
    return _isVoucher ? 'Gift card code' : 'Fulfilment note';
  }

  Future<void> _copyNote(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: _note));
    if (!context.mounted) return;
    showAppSnack(
      context,
      'Copied to clipboard',
      icon: Icons.copy_all_outlined,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showNote =
        _note.isNotEmpty && request.status != RedemptionStatus.requested;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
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
                      request.rewardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${request.cost} points',
                      style:
                          context.tt.labelSmall!.copyWith(color: context.muted),
                    ),
                  ],
                ),
              ),
              AppPill(
                label: request.status.label,
                color: request.status.color,
              ),
            ],
          ),
          if (showNote)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.08),
                  borderRadius: AppRadius.all(AppRadius.md),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _noteLabel,
                            style: context.tt.labelSmall!.copyWith(
                              color: AppColors.success,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _note,
                            style: context.tt.bodyMedium!.copyWith(
                              letterSpacing: _isVoucher ? 1.1 : 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy code',
                      icon: const Icon(Icons.copy_all_outlined, size: 18),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: () => _copyNote(context),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
