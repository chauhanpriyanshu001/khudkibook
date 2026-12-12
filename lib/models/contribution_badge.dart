import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';

/// A badge a student can earn by contributing material.
///
/// Badges are kept on the profile document as their ids, so the list is tiny
/// and the rules can protect it from the student themselves.
class ContributionBadge {
  final String id;
  final String title;
  final String description;
  final IconData icon;

  /// How many approved uploads are needed. Zero for badges that are not
  /// counted that way.
  final int uploadsNeeded;

  /// How many points are needed. Zero for badges that are not counted that
  /// way.
  final int pointsNeeded;

  /// True when the badge is earned by being the first in a subject.
  final bool isSpecial;

  const ContributionBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.uploadsNeeded = 0,
    this.pointsNeeded = 0,
    this.isSpecial = false,
  });

  /// The badge is measured in approved uploads.
  bool get countsUploads => uploadsNeeded > 0;

  /// The badge is measured in points.
  bool get countsPoints => pointsNeeded > 0;

  /// How far along the student is, between 0 and 1.
  double progress({required int uploads, required int points}) {
    if (countsUploads) {
      if (uploadsNeeded <= 0) return 0;
      return (uploads / uploadsNeeded).clamp(0.0, 1.0);
    }
    if (countsPoints) {
      if (pointsNeeded <= 0) return 0;
      return (points / pointsNeeded).clamp(0.0, 1.0);
    }
    return 0;
  }

  /// What the student reads under the badge, e.g. "3 / 5 uploads".
  String requirement({required int uploads, required int points}) {
    if (countsUploads) return '$uploads / $uploadsNeeded uploads';
    if (countsPoints) return '$points / $pointsNeeded points';
    return 'Be the first in a subject';
  }
}

/// Every badge the app knows about.
///
/// The order is the order they are shown in, easiest first.
class ContributionBadges {
  const ContributionBadges._();

  /// Earned by the first approved upload.
  static const ContributionBadge firstUpload = ContributionBadge(
    id: 'first_upload',
    title: 'First Contribution',
    description: 'Your first material was accepted.',
    icon: Icons.rocket_launch_outlined,
    uploadsNeeded: 1,
  );

  /// Earned after five approved uploads.
  static const ContributionBadge risingStar = ContributionBadge(
    id: 'rising_star',
    title: 'Rising Star',
    description: 'Five uploads accepted by the community.',
    icon: Icons.star_outline_rounded,
    uploadsNeeded: 5,
  );

  /// Earned after twenty five approved uploads.
  static const ContributionBadge champion = ContributionBadge(
    id: 'champion',
    title: 'Champion',
    description: 'Twenty five uploads accepted. The library is yours.',
    icon: Icons.workspace_premium_outlined,
    uploadsNeeded: 25,
  );

  /// Earned by being the first to contribute in a subject.
  static const ContributionBadge subjectPioneer = ContributionBadge(
    id: 'subject_pioneer',
    title: 'Subject Pioneer',
    description: 'You were the first to share material for a subject.',
    icon: Icons.explore_outlined,
    isSpecial: true,
  );

  /// Earned after a hundred points.
  static const ContributionBadge century = ContributionBadge(
    id: 'century',
    title: 'Century',
    description: 'A hundred points earned.',
    icon: Icons.local_fire_department_outlined,
    pointsNeeded: 100,
  );

  /// Earned after five hundred points.
  static const ContributionBadge scholar = ContributionBadge(
    id: 'scholar',
    title: 'Scholar',
    description: 'Five hundred points earned.',
    icon: Icons.auto_stories_outlined,
    pointsNeeded: 500,
  );

  /// Every badge, easiest first.
  static const List<ContributionBadge> all = <ContributionBadge>[
    firstUpload,
    risingStar,
    champion,
    subjectPioneer,
    century,
    scholar,
  ];

  /// The badge with this id, if there is one.
  static ContributionBadge? byId(String id) {
    for (final ContributionBadge badge in all) {
      if (badge.id == id) return badge;
    }
    return null;
  }

  /// The badges a student has, newest first, with the locked ones kept in the
  /// order of [all].
  static List<ContributionBadge> order(Iterable<String> earnedIds) {
    final Set<String> earned = earnedIds.toSet();
    return all
        .where((ContributionBadge badge) => earned.contains(badge.id))
        .toList();
  }

  /// The badges that are still locked.
  static List<ContributionBadge> locked(Iterable<String> earnedIds) {
    final Set<String> earned = earnedIds.toSet();
    return all
        .where((ContributionBadge badge) => !earned.contains(badge.id))
        .toList();
  }

  /// The badges that a student with this record has earned but does not have
  /// yet. Only the count-based ones can be worked out without the history;
  /// the special one is decided by the review flow.
  static List<String> missing({
    required int uploads,
    required int points,
    required Iterable<String> earnedIds,
  }) {
    final Set<String> earned = earnedIds.toSet();
    final List<String> missing = <String>[];
    for (final ContributionBadge badge in all) {
      if (earned.contains(badge.id)) continue;
      if (badge.isSpecial) continue;
      if (badge.countsUploads && uploads >= badge.uploadsNeeded) {
        missing.add(badge.id);
      }
      if (badge.countsPoints && points >= badge.pointsNeeded) {
        missing.add(badge.id);
      }
    }
    return missing;
  }
}

/// The colour a badge is drawn in when it is earned.
Color badgeAccent(String badgeId) {
  switch (badgeId) {
    case 'first_upload':
      return AppColors.brand;
    case 'rising_star':
      return AppColors.amber;
    case 'champion':
      return AppColors.info;
    case 'subject_pioneer':
      return AppColors.success;
    case 'century':
      return AppColors.danger;
    case 'scholar':
      return AppColors.typeNotes;
    default:
      return AppColors.brand;
  }
}
