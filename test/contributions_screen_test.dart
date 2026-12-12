import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/reward.dart';
import 'package:khudkibook/models/user_model.dart';
import 'package:khudkibook/screens/contributions/contributions_screen.dart';
import 'package:khudkibook/services/contributions_repository.dart';
import 'package:khudkibook/theme/app_theme.dart';

/// An in-memory stand-in for the backend, in the style of the chat tests.
class FakeContributionsRepository implements ContributionsRepository {
  List<Contribution> uploads = <Contribution>[];
  List<Reward> rewards = <Reward>[];
  List<RedemptionRequest> redemptions = <RedemptionRequest>[];
  ContributionStats stats = const ContributionStats();
  final List<String> redeemed = <String>[];
  bool fail = false;

  @override
  Stream<List<Contribution>> watchMyContributions(String uid) async* {
    if (fail) throw StateError('offline');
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
    yield stats;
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
    return Contribution(
      id: 'new',
      uid: uid,
      title: draft.title,
    );
  }

  @override
  Future<void> review(
    String contributionId, {
    required bool approve,
    required String adminId,
    int points = 20,
    String note = '',
  }) async {}

  @override
  Future<void> redeem(Reward reward, {required String uid}) async {
    redeemed.add(reward.id);
  }

  @override
  Future<void> handleRedemption(
    String requestId, {
    required bool fulfil,
    required String adminId,
    String note = '',
  }) async {}

  @override
  Future<void> createReward(Reward reward) async {
    rewards.add(reward);
  }

  @override
  Future<void> updateReward(Reward reward) async {
    final int index = rewards.indexWhere((Reward r) => r.id == reward.id);
    if (index >= 0) rewards[index] = reward;
  }

  @override
  Future<void> deleteReward(String rewardId) async {
    rewards.removeWhere((Reward r) => r.id == rewardId);
  }

  @override
  Future<int> seedDefaultRewards() async {
    int added = 0;
    for (final Reward reward in Reward.seedCatalogue) {
      if (rewards.any((Reward r) => r.title == reward.title)) continue;
      rewards.add(reward);
      added++;
    }
    return added;
  }
}

UserProfile student({bool isAdmin = false}) {
  return UserProfile(
    uid: 'alice',
    username: 'Alice',
    email: 'alice@gtu.ac.in',
    branch: 'Computer Engineering',
    branchSlug: 'computer-engineering',
    semester: '3',
    isAdmin: isAdmin,
  );
}

Contribution upload({
  String title = 'Unit 1 notes',
  String status = 'pending',
  String note = '',
}) {
  return Contribution.fromMap('c1', <String, dynamic>{
    'uid': 'alice',
    'displayName': 'Alice',
    'subjectCode': '3161301',
    'subjectName': 'Programming in C',
    'type': 'notes',
    'title': title,
    'fileName': 'notes.pdf',
    'fileSize': 1024 * 1024,
    'status': status,
    'rejectionNote': note,
  });
}

Future<void> pumpContributions(
  WidgetTester tester,
  FakeContributionsRepository repository, {
  UserProfile? profile,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: ContributionsScreen(
        repository: repository,
        profile: profile ?? student(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
}

void main() {
  testWidgets('the tab shows the points, the uploads and the badges',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..stats = const ContributionStats(
        points: 120,
        uploads: 6,
        badges: <String>['first_upload', 'rising_star'],
      );

    await pumpContributions(tester, repository);

    expect(find.text('120'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('points'), findsOneWidget);
  });

  testWidgets('an upload shows what it is and where it stands',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..uploads = <Contribution>[upload()];

    await pumpContributions(tester, repository);

    expect(find.text('Unit 1 notes'), findsOneWidget);
    expect(find.text('3161301 · Programming in C'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
  });

  testWidgets('a rejected upload shows the reason',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..uploads = <Contribution>[
        upload(
          status: 'rejected',
          note: 'The file is a scan without the pages.',
        ),
      ];

    await pumpContributions(tester, repository);

    expect(find.text('Rejected'), findsOneWidget);
    expect(
      find.text('The file is a scan without the pages.'),
      findsOneWidget,
    );
  });

  testWidgets('an empty list asks for an upload', (WidgetTester tester) async {
    await pumpContributions(tester, FakeContributionsRepository());

    expect(find.text('Nothing uploaded yet'), findsOneWidget);
    expect(find.text('Upload material'), findsOneWidget);
  });

  testWidgets('the badges tab shows what is earned and what is not',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..stats = const ContributionStats(
        points: 120,
        uploads: 6,
        badges: <String>['first_upload'],
      );

    await pumpContributions(tester, repository);
    await tester.tap(find.text('Badges'));
    await tester.pumpAndSettle();

    expect(find.text('First Contribution'), findsOneWidget);
    expect(find.text('Earned'), findsOneWidget);
    expect(find.text('Rising Star'), findsOneWidget);
    expect(find.text('6 / 5 uploads'), findsOneWidget);
  });

  testWidgets('a reward that is too dear cannot be taken',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..stats = const ContributionStats(points: 10)
      ..rewards = const <Reward>[
        Reward(
          id: 'coffee',
          title: 'Coffee voucher',
          description: 'A voucher for the campus café.',
          cost: 60,
        ),
      ];

    await pumpContributions(tester, repository);
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee voucher'), findsOneWidget);
    expect(find.text('Need 60'), findsOneWidget);
  });

  testWidgets('a fulfilled gift card shows its coupon code',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..stats = const ContributionStats(points: 0)
      ..redemptions = <RedemptionRequest>[
        RedemptionRequest(
          id: 'r1',
          uid: 'alice',
          rewardId: 'amazon',
          rewardTitle: 'Amazon Gift Voucher (Rs.100)',
          cost: 1000,
          status: RedemptionStatus.fulfilled,
          note: 'AMZ-1234-5678',
        ),
      ];

    await pumpContributions(tester, repository);
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    expect(find.text('Gift card code'), findsOneWidget);
    expect(find.text('AMZ-1234-5678'), findsOneWidget);
    expect(find.byTooltip('Copy code'), findsOneWidget);
  });

  testWidgets('a reward can be redeemed when the points are there',
      (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..stats = const ContributionStats(points: 100)
      ..rewards = const <Reward>[
        Reward(
          id: 'coffee',
          title: 'Coffee voucher',
          description: 'A voucher for the campus café.',
          cost: 60,
        ),
      ];

    await pumpContributions(tester, repository);
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Redeem'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Redeem').last);
    await tester.pumpAndSettle();

    expect(repository.redeemed, <String>['coffee']);
  });

  testWidgets('a moderator gets the review button',
      (WidgetTester tester) async {
    await pumpContributions(
      tester,
      FakeContributionsRepository(),
      profile: student(isAdmin: true),
    );

    expect(find.byIcon(Icons.admin_panel_settings_outlined), findsOneWidget);
  });

  testWidgets('a student does not get the review button',
      (WidgetTester tester) async {
    await pumpContributions(tester, FakeContributionsRepository());

    expect(find.byIcon(Icons.admin_panel_settings_outlined), findsNothing);
  });

  testWidgets('a broken stream shows a way out', (WidgetTester tester) async {
    final FakeContributionsRepository repository = FakeContributionsRepository()
      ..fail = true;

    await pumpContributions(tester, repository);

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
