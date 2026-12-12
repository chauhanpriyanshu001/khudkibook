import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/reward.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/contributions/contribution_review_screen.dart';
import 'package:khudkibook/services/contributions_repository.dart';
import 'package:khudkibook/theme/app_theme.dart';

class FakeAdminRepository implements ContributionsRepository {
  List<Contribution> uploads = <Contribution>[];
  List<Reward> rewards = <Reward>[];
  List<RedemptionRequest> redemptions = <RedemptionRequest>[];
  final List<String> reviewed = <String>[];
  final List<String> createdRewards = <String>[];
  final List<String> handled = <String>[];

  @override
  Stream<List<Contribution>> watchMyContributions(String uid) async* {
    yield uploads;
  }

  @override
  Stream<List<Contribution>> watchPendingContributions() async* {
    yield uploads.where((Contribution c) => c.isPending).toList();
  }

  @override
  Stream<List<Contribution>> watchAllContributions() async* {
    yield uploads;
  }

  @override
  Stream<List<Contribution>> watchApprovedForSubject(String subjectCode) async* {
    yield uploads
        .where((Contribution c) =>
            c.isApproved && c.subjectCode == subjectCode)
        .toList();
  }

  @override
  Future<String> downloadUrlFor(Contribution contribution) async =>
      contribution.downloadUrl;

  @override
  Stream<List<Reward>> watchRewards() async* {
    yield rewards;
  }

  @override
  Stream<List<Reward>> watchAllRewards() async* {
    yield rewards;
  }

  @override
  Stream<List<RedemptionRequest>> watchMyRedemptions(String uid) async* {
    yield redemptions;
  }

  @override
  Stream<List<RedemptionRequest>> watchRedemptionRequests() async* {
    yield redemptions;
  }

  @override
  Stream<List<RedemptionRequest>> watchAllRedemptions() async* {
    yield redemptions;
  }

  @override
  Stream<ContributionStats> watchStats(String uid) async* {
    yield ContributionStats.empty;
  }

  @override
  Future<int> approvalsToday(String uid) async => 0;

  @override
  Future<Contribution> submit(
    ContributionDraft draft, {
    required String uid,
    required String displayName,
    required String email,
    required String college,
  }) async {
    return Contribution(id: 'new', uid: uid);
  }

  @override
  Future<void> review(
    String contributionId, {
    required bool approve,
    required String adminId,
    int points = 20,
    String note = '',
  }) async {
    reviewed.add('$contributionId:${approve ? 'approve' : 'reject'}');
  }

  @override
  Future<void> redeem(Reward reward, {required String uid}) async {}

  @override
  Future<void> handleRedemption(
    String requestId, {
    required bool fulfil,
    required String adminId,
    String note = '',
  }) async {
    handled.add('$requestId:${fulfil ? 'fulfil' : 'reject'}:$note');
  }

  @override
  Future<void> createReward(Reward reward) async {
    createdRewards.add(reward.title);
  }

  @override
  Future<void> updateReward(Reward reward) async {}

  @override
  Future<void> deleteReward(String rewardId) async {}

  @override
  Future<int> seedDefaultRewards() async => 0;
}

UserProfile moderator() {
  return UserProfile(
    uid: 'admin',
    username: 'Moderator',
    email: 'admin@gtu.ac.in',
    isAdmin: true,
  );
}

Contribution pending() {
  return Contribution.fromMap('c1', <String, dynamic>{
    'uid': 'alice',
    'displayName': 'Alice',
    'email': 'alice@gtu.ac.in',
    'college': 'Government Engineering College',
    'subjectCode': '3161301',
    'subjectName': 'Programming in C',
    'branch': 'Computer Engineering',
    'sem': '3',
    'type': 'notes',
    'title': 'Unit 1 notes',
    'year': '2025',
    'fileName': 'notes.pdf',
    'fileSize': 1024 * 1024,
    'status': 'pending',
  });
}

Future<void> pumpReview(
  WidgetTester tester,
  FakeAdminRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: ContributionReviewScreen(
        moderator: moderator(),
        repository: repository,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
}

void main() {
  testWidgets('the console shows every moderation queue and the counters',
      (WidgetTester tester) async {
    final FakeAdminRepository repository = FakeAdminRepository()
      ..uploads = <Contribution>[
        pending(),
        Contribution.fromMap('c2', <String, dynamic>{
          'uid': 'bob',
          'title': 'Approved notes',
          'status': 'approved',
          'pointsAwarded': 20,
        }),
        Contribution.fromMap('c3', <String, dynamic>{
          'uid': 'carol',
          'title': 'Rejected notes',
          'status': 'rejected',
        }),
      ];

    await pumpReview(tester, repository);

    expect(find.text('Pending'), findsWidgets);
    expect(find.text('Approved'), findsWidgets);
    expect(find.text('Rejected'), findsWidgets);
    expect(find.text('Rewards'), findsOneWidget);
    expect(find.text('Redemptions'), findsOneWidget);
    expect(find.text('Unit 1 notes'), findsOneWidget);
  });

  testWidgets('a moderator can approve a waiting upload',
      (WidgetTester tester) async {
    final FakeAdminRepository repository = FakeAdminRepository()
      ..uploads = <Contribution>[pending()];

    await pumpReview(tester, repository);

    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();

    expect(repository.reviewed, contains('c1:approve'));
  });

  testWidgets('the rewards tab can add a reward', (WidgetTester tester) async {
    final FakeAdminRepository repository = FakeAdminRepository();

    await pumpReview(tester, repository);
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    expect(find.text('Add reward'), findsOneWidget);
    expect(find.text('Seed defaults'), findsOneWidget);
  });

  testWidgets('the redemptions tab shows who asked and what they want',
      (WidgetTester tester) async {
    final FakeAdminRepository repository = FakeAdminRepository()
      ..redemptions = <RedemptionRequest>[
        RedemptionRequest(
          id: 'r1',
          uid: 'alice',
          userName: 'Alice',
          rewardId: 'coffee',
          rewardTitle: 'Coffee voucher',
          cost: 60,
        ),
      ];

    await pumpReview(tester, repository);
    await tester.tap(find.text('Redemptions'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee voucher'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Given'), findsOneWidget);
  });

  testWidgets('marking a redemption as given disposes the prompt safely',
      (WidgetTester tester) async {
    final FakeAdminRepository repository = FakeAdminRepository()
      ..redemptions = <RedemptionRequest>[
        RedemptionRequest(
          id: 'r1',
          uid: 'alice',
          userName: 'Alice',
          rewardId: 'coffee',
          rewardTitle: 'Coffee voucher',
          cost: 60,
        ),
      ];

    await pumpReview(tester, repository);
    await tester.tap(find.text('Redemptions'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Given'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as given'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Code ABC123');
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as given'));
    await tester.pumpAndSettle();

    expect(repository.handled, contains('r1:fulfil:Code ABC123'));
  });
}
