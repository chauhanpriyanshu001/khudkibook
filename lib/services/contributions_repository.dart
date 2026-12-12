import 'package:khudkibook/models/contribution.dart';
import 'package:khudkibook/models/reward.dart';

/// What a student has earned so far.
class ContributionStats {
  final int points;
  final int uploads;
  final List<String> badges;

  const ContributionStats({
    this.points = 0,
    this.uploads = 0,
    this.badges = const <String>[],
  });

  static const ContributionStats empty = ContributionStats();
}

/// Everything the contribution screens need from the backend.
///
/// The interface keeps the screens testable without a Firebase project — the
/// same pattern the chat uses.
abstract class ContributionsRepository {
  /// The uploads of one student, newest first.
  Stream<List<Contribution>> watchMyContributions(String uid);

  /// Every upload that is still waiting for a moderator, newest first.
  Stream<List<Contribution>> watchPendingContributions();

  /// Every upload, newest first. Used by the moderator console so the pending,
  /// approved and rejected queues and the counters all read one stream.
  Stream<List<Contribution>> watchAllContributions();

  /// Approved uploads for one subject, for the app's subject material list.
  /// Defaults to empty so existing test doubles keep working.
  Stream<List<Contribution>> watchApprovedForSubject(String subjectCode) =>
      Stream<List<Contribution>>.value(<Contribution>[]);

  /// A URL the reader can open. Older web documents store only a storage path,
  /// so the concrete service resolves it on demand.
  Future<String> downloadUrlFor(Contribution contribution) async =>
      contribution.downloadUrl;

  /// The rewards on offer. Falls back to the built-in catalogue when the
  /// collection is empty.
  Stream<List<Reward>> watchRewards();

  /// Every reward, including the retired ones. The student screen only sees
  /// the active ones; the moderator console manages all of them.
  Stream<List<Reward>> watchAllRewards();

  /// The reward requests of one student, newest first.
  Stream<List<RedemptionRequest>> watchMyRedemptions(String uid);

  /// Every reward request that is still waiting, newest first.
  Stream<List<RedemptionRequest>> watchRedemptionRequests();

  /// Every reward request, whatever its state, newest first.
  Stream<List<RedemptionRequest>> watchAllRedemptions();

  /// The points, the upload count and the badges of one student.
  Stream<ContributionStats> watchStats(String uid);

  /// How many uploads of this student were approved today. The moderator
  /// console warns before it goes past the daily cap.
  Future<int> approvalsToday(String uid);

  /// Sends the file and the description of an upload to the server.
  Future<Contribution> submit(
    ContributionDraft draft, {
    required String uid,
    required String displayName,
    required String email,
    required String college,
  });

  /// A moderator decides about an upload. Approving awards the points and
  /// the badges; rejecting keeps the reason for the student.
  Future<void> review(
    String contributionId, {
    required bool approve,
    required String adminId,
    int points,
    String note,
  });

  /// A student asks for a reward. The points are held as soon as the request
  /// is made and given back if the request is turned down.
  Future<void> redeem(Reward reward, {required String uid});

  /// A moderator answers a reward request. [note] carries the voucher code
  /// when the reward is given.
  Future<void> handleRedemption(
    String requestId, {
    required bool fulfil,
    required String adminId,
    String note,
  });

  /// Adds a reward to the catalogue.
  Future<void> createReward(Reward reward);

  /// Saves an edited reward — including flipping it between active and
  /// retired.
  Future<void> updateReward(Reward reward);

  /// Removes a reward from the catalogue.
  Future<void> deleteReward(String rewardId);

  /// Writes the default catalogue into an empty rewards collection. Rewards
  /// that already exist (by title) are skipped. Returns how many were added.
  Future<int> seedDefaultRewards();
}
