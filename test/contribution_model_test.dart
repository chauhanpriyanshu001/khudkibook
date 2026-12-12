import 'package:flutter_test/flutter_test.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/contribution_badge.dart';
import 'package:khudkibook/models/reward.dart';

void main() {
  group('ContributionStatus', () {
    test('reads the word written in the database', () {
      expect(
          ContributionStatus.fromKey('approved'), ContributionStatus.approved);
      expect(
          ContributionStatus.fromKey('rejected'), ContributionStatus.rejected);
      expect(ContributionStatus.fromKey('pending'), ContributionStatus.pending);
      expect(ContributionStatus.fromKey(null), ContributionStatus.pending);
      expect(ContributionStatus.fromKey('something else'),
          ContributionStatus.pending);
    });

    test('every status has a label and a key', () {
      for (final ContributionStatus status in ContributionStatus.values) {
        expect(status.label, isNotEmpty);
        expect(status.key, isNotEmpty);
      }
    });
  });

  group('ContributionType', () {
    test('reads the word written in the database', () {
      expect(ContributionType.fromKey('notes'), ContributionType.notes);
      expect(ContributionType.fromKey('practical'), ContributionType.practical);
      expect(ContributionType.fromKey('pyq'), ContributionType.pyq);
      expect(ContributionType.fromKey('paper-solution'),
          ContributionType.paperSolution);
      expect(ContributionType.fromKey(null), ContributionType.notes);
    });
  });

  group('Contribution', () {
    Contribution build({String status = 'pending'}) {
      return Contribution.fromMap('c1', <String, dynamic>{
        'uid': 'alice',
        'displayName': 'Alice',
        'subjectCode': '3161301',
        'subjectName': 'Programming in C',
        'branch': 'Computer Engineering',
        'sem': '3',
        'type': 'notes',
        'title': 'Unit 1 notes',
        'year': '2025',
        'description': 'Unit 1 and 2',
        'fileName': 'notes.pdf',
        'fileSize': 2 * 1024 * 1024,
        'status': status,
        'pointsAwarded': 20,
      });
    }

    test('keeps what the student wrote', () {
      final Contribution contribution = build();
      expect(contribution.id, 'c1');
      expect(contribution.uid, 'alice');
      expect(contribution.title, 'Unit 1 notes');
      expect(contribution.type, ContributionType.notes);
      expect(contribution.subjectLabel, '3161301 · Programming in C');
      expect(contribution.readableSize, '2.0 MB');
    });

    test('knows where it stands', () {
      expect(build(status: 'pending').isPending, isTrue);
      expect(build(status: 'approved').isApproved, isTrue);
      expect(build(status: 'rejected').isRejected, isTrue);
      expect(build(status: 'approved').needsReview, isFalse);
    });

    test('survives an empty document', () {
      final Contribution contribution =
          Contribution.fromMap('c2', <String, dynamic>{});
      expect(contribution.title, '');
      expect(contribution.status, ContributionStatus.pending);
      expect(contribution.pointsAwarded, 0);
    });

    test('reads the fields written by the web panel', () {
      final Contribution contribution =
          Contribution.fromMap('c3', <String, dynamic>{
        'status': 'approved',
        'academicYear': '2026',
        'createdAt': 1764000000000,
        'filePath': 'contributions/abc/notes.pdf',
      });
      expect(contribution.year, '2026');
      expect(contribution.filePath, 'contributions/abc/notes.pdf');
      expect(
        contribution.publishedAt,
        DateTime.fromMillisecondsSinceEpoch(1764000000000),
      );
    });

    test('app uploads write both timestamp fields', () {
      final Map<String, dynamic> map =
          Contribution(id: 'c4', uid: 'alice').toMap();
      expect(map, containsPair('submittedAt', isNotNull));
      expect(map, containsPair('createdAt', isNotNull));
    });
  });

  group('ContributionBadges', () {
    test('every badge has an id and a title', () {
      for (final ContributionBadge badge in ContributionBadges.all) {
        expect(badge.id, isNotEmpty);
        expect(badge.title, isNotEmpty);
        expect(badge.description, isNotEmpty);
      }
    });

    test('the ids are different', () {
      final Set<String> ids =
          ContributionBadges.all.map((ContributionBadge b) => b.id).toSet();
      expect(ids.length, ContributionBadges.all.length);
    });

    test('counts the badges a student has earned', () {
      expect(
        ContributionBadges.missing(
          uploads: 1,
          points: 0,
          earnedIds: const <String>[],
        ),
        contains('first_upload'),
      );
      expect(
        ContributionBadges.missing(
          uploads: 5,
          points: 0,
          earnedIds: const <String>[],
        ),
        contains('rising_star'),
      );
      expect(
        ContributionBadges.missing(
          uploads: 100,
          points: 600,
          earnedIds: const <String>['first_upload'],
        ),
        containsAll(<String>['rising_star', 'champion', 'century', 'scholar']),
      );
    });

    test('does not give a badge that is already earned', () {
      expect(
        ContributionBadges.missing(
          uploads: 5,
          points: 0,
          earnedIds: const <String>['first_upload', 'rising_star'],
        ),
        isNot(contains('first_upload')),
      );
      expect(
        ContributionBadges.missing(
          uploads: 5,
          points: 0,
          earnedIds: const <String>['first_upload', 'rising_star'],
        ),
        isNot(contains('rising_star')),
      );
    });

    test('the special badge is decided by the review, not by a number', () {
      expect(
        ContributionBadges.missing(
          uploads: 99,
          points: 999,
          earnedIds: const <String>[],
        ),
        isNot(contains('subject_pioneer')),
      );
    });

    test('shows the earned and the locked badges apart', () {
      final List<ContributionBadge> earned =
          ContributionBadges.order(const <String>['first_upload']);
      final List<ContributionBadge> locked =
          ContributionBadges.locked(const <String>['first_upload']);
      expect(earned.single.id, 'first_upload');
      expect(locked.map((ContributionBadge b) => b.id),
          isNot(contains('first_upload')));
    });

    test('shows how far along a student is', () {
      expect(
        ContributionBadges.risingStar.progress(uploads: 2, points: 0),
        closeTo(0.4, 0.001),
      );
      expect(
        ContributionBadges.risingStar.progress(uploads: 9, points: 0),
        1.0,
      );
      expect(
        ContributionBadges.century.requirement(uploads: 0, points: 40),
        '40 / 100 points',
      );
    });
  });

  group('Reward', () {
    test('reads what the team wrote', () {
      final Reward reward = Reward.fromMap('coffee', <String, dynamic>{
        'title': 'Coffee voucher',
        'description': 'A voucher for the campus café.',
        'type': 'sponsor',
        'cost': 60,
        'stock': 3,
        'active': true,
      });
      expect(reward.title, 'Coffee voucher');
      expect(reward.type, RewardType.sponsor);
      expect(reward.cost, 60);
      expect(reward.isAvailable, isTrue);
    });

    test('an empty reward is not available', () {
      expect(Reward.fromMap('x', <String, dynamic>{}).isAvailable, isFalse);
    });

    test('zero stock is unlimited and negative stock is sold out', () {
      final Reward unlimited = Reward.fromMap('x', <String, dynamic>{
        'title': 'Digital pack',
        'cost': 10,
        'stock': 0,
        'active': true,
      });
      final Reward soldOut = unlimited.copyWith(stock: -1);
      expect(unlimited.isAvailable, isTrue);
      expect(soldOut.isAvailable, isFalse);
    });

    test('the catalogue has something to offer', () {
      expect(Reward.catalogue, isNotEmpty);
      for (final Reward reward in Reward.catalogue) {
        expect(reward.cost, greaterThan(0));
        expect(reward.title, isNotEmpty);
      }
    });
  });

  group('RedemptionRequest', () {
    test('knows where it stands', () {
      final RedemptionRequest request = RedemptionRequest.fromMap(
        'r1',
        <String, dynamic>{
          'uid': 'alice',
          'rewardId': 'coffee',
          'rewardTitle': 'Coffee voucher',
          'cost': 60,
          'status': 'requested',
        },
      );
      expect(request.isWaiting, isTrue);
      expect(request.status, RedemptionStatus.requested);
      expect(request.status.label, 'Requested');
    });

    test('remembers whether the reward had finite stock', () {
      final RedemptionRequest request = RedemptionRequest.fromMap(
        'r1',
        <String, dynamic>{
          'uid': 'alice',
          'rewardId': 'coffee',
          'rewardTitle': 'Coffee voucher',
          'cost': 60,
          'stockReserved': true,
        },
      );
      expect(request.stockReserved, isTrue);
      expect(request.toMap()['stockReserved'], isTrue);
    });

    test('reads the voucher code written by the admin', () {
      final RedemptionRequest request = RedemptionRequest.fromMap(
        'r1',
        <String, dynamic>{
          'uid': 'alice',
          'rewardId': 'amazon',
          'rewardTitle': 'Amazon Gift Voucher (Rs.100)',
          'status': 'fulfilled',
          'code': 'AMZ-1234-5678',
        },
      );
      expect(request.note, 'AMZ-1234-5678');
      expect(request.toMap()['note'], 'AMZ-1234-5678');
    });

    test('reads the state written in the database', () {
      expect(RedemptionStatus.fromKey('fulfilled'), RedemptionStatus.fulfilled);
      expect(RedemptionStatus.fromKey('rejected'), RedemptionStatus.rejected);
      expect(RedemptionStatus.fromKey(null), RedemptionStatus.requested);
    });
  });
}
