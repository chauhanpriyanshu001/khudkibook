import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';

/// What a reward is once it is earned.
enum RewardType {
  /// Something the app can hand over by itself, like a PDF pack.
  digital,

  /// Something a sponsor gives, like a voucher.
  sponsor;

  String get key {
    switch (this) {
      case RewardType.digital:
        return 'digital';
      case RewardType.sponsor:
        return 'sponsor';
    }
  }

  static RewardType fromKey(String? value) {
    return value == 'sponsor' ? RewardType.sponsor : RewardType.digital;
  }

  String get label {
    switch (this) {
      case RewardType.digital:
        return 'Digital';
      case RewardType.sponsor:
        return 'Sponsor';
    }
  }
}

/// Where a redemption request stands.
enum RedemptionStatus {
  /// Waiting for the team.
  requested,

  /// The student got it.
  fulfilled,

  /// Turned down — the points were given back.
  rejected;

  String get key {
    switch (this) {
      case RedemptionStatus.requested:
        return 'requested';
      case RedemptionStatus.fulfilled:
        return 'fulfilled';
      case RedemptionStatus.rejected:
        return 'rejected';
    }
  }

  static RedemptionStatus fromKey(String? value) {
    switch (value) {
      case 'fulfilled':
        return RedemptionStatus.fulfilled;
      case 'rejected':
        return RedemptionStatus.rejected;
    }
    return RedemptionStatus.requested;
  }

  String get label {
    switch (this) {
      case RedemptionStatus.requested:
        return 'Requested';
      case RedemptionStatus.fulfilled:
        return 'Fulfilled';
      case RedemptionStatus.rejected:
        return 'Rejected';
    }
  }

  Color get color {
    switch (this) {
      case RedemptionStatus.requested:
        return AppColors.warning;
      case RedemptionStatus.fulfilled:
        return AppColors.success;
      case RedemptionStatus.rejected:
        return AppColors.danger;
    }
  }
}

/// Something a student can trade their points for.
class Reward {
  final String id;
  final String title;
  final String description;
  final RewardType type;
  final int cost;
  final int stock;
  final bool active;

  /// The sponsor behind a sponsored reward. Empty for the digital ones.
  final String sponsorName;

  const Reward({
    required this.id,
    required this.title,
    required this.description,
    required this.cost,
    this.type = RewardType.digital,
    this.stock = 0,
    this.active = true,
    this.sponsorName = '',
  });

  factory Reward.fromMap(String id, Map<String, dynamic>? map) {
    final Map<String, dynamic> data = map ?? const <String, dynamic>{};
    return Reward(
      id: id,
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      type: RewardType.fromKey(data['type'] as String?),
      cost: (data['cost'] as num?)?.toInt() ?? 0,
      stock: (data['stock'] as num?)?.toInt() ?? 0,
      active: data['active'] as bool? ?? true,
      sponsorName: data['sponsorName'] as String? ?? '',
    );
  }

  factory Reward.fromFirestore(DocumentSnapshot doc) {
    return Reward.fromMap(doc.id, doc.data() as Map<String, dynamic>?);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'title': title,
      'description': description,
      'type': type.key,
      'cost': cost,
      'stock': stock,
      'active': active,
      'sponsorName': sponsorName,
    };
  }

  Reward copyWith({
    String? title,
    String? description,
    RewardType? type,
    int? cost,
    int? stock,
    bool? active,
    String? sponsorName,
  }) {
    return Reward(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      cost: cost ?? this.cost,
      stock: stock ?? this.stock,
      active: active ?? this.active,
      sponsorName: sponsorName ?? this.sponsorName,
    );
  }

  /// Whether the reward can still be asked for.
  bool get isAvailable => active && stock >= 0 && cost > 0 && title.isNotEmpty;

  IconData get icon {
    switch (type) {
      case RewardType.digital:
        return Icons.card_giftcard_outlined;
      case RewardType.sponsor:
        return Icons.local_cafe_outlined;
    }
  }

  /// The catalogue the moderator console writes when it seeds the rewards
  /// collection. It mirrors the web admin's default tiers: the two digital
  /// ones are live, the sponsor ones wait until a sponsor is found.
  static const List<Reward> seedCatalogue = <Reward>[
    Reward(
      id: '',
      title: 'Certificate of Contribution',
      description: 'Official Khudkibook certificate recognising your '
          'contribution — shareable on LinkedIn.',
      cost: 100,
      type: RewardType.digital,
      sponsorName: 'Khudkibook',
    ),
    Reward(
      id: '',
      title: 'Verified Contributor Badge',
      description: 'Verified badge on your profile and every material you '
          'shared.',
      cost: 50,
      type: RewardType.digital,
      sponsorName: 'Khudkibook',
    ),
    Reward(
      id: '',
      title: 'Udemy Course Coupon',
      description: 'A free coupon for a popular development/design course on '
          'Udemy.',
      cost: 250,
      type: RewardType.sponsor,
      active: false,
    ),
    Reward(
      id: '',
      title: 'Testbook Pass - 1 Month',
      description: 'One month of unlimited practice tests via Testbook.',
      cost: 500,
      type: RewardType.sponsor,
      active: false,
    ),
    Reward(
      id: '',
      title: 'Amazon Gift Voucher (Rs.100)',
      description: 'Rs.100 Amazon pay e-voucher delivered to your email.',
      cost: 1000,
      type: RewardType.sponsor,
      active: false,
    ),
    Reward(
      id: '',
      title: 'Top Contributor Merch',
      description: 'Limited Khudkibook contributor tee for the monthly top-3.',
      cost: 1500,
      type: RewardType.sponsor,
      active: false,
    ),
  ];

  /// The rewards the app offers until the team writes its own list in the
  /// `rewards` collection.
  static const List<Reward> catalogue = <Reward>[
    Reward(
      id: 'priority_review',
      title: 'Priority review',
      description: 'Your next upload is looked at first.',
      cost: 25,
      type: RewardType.digital,
    ),
    Reward(
      id: 'study_pack',
      title: 'Study pack',
      description: 'A printable pack of the notes you contributed.',
      cost: 40,
      type: RewardType.digital,
    ),
    Reward(
      id: 'coffee',
      title: 'Coffee voucher',
      description: 'A voucher for the campus café.',
      cost: 60,
      type: RewardType.sponsor,
    ),
    Reward(
      id: 'printed_notes',
      title: 'Printed notes',
      description: 'One set of your uploaded notes, printed.',
      cost: 150,
      type: RewardType.sponsor,
    ),
    Reward(
      id: 'exam_guide',
      title: 'Exam guide',
      description: 'The full preparation guide, digital edition.',
      cost: 200,
      type: RewardType.digital,
    ),
  ];
}

/// A student's request for a reward.
class RedemptionRequest {
  final String id;
  final String uid;
  final String userName;
  final String rewardId;
  final String rewardTitle;
  final int cost;
  final RedemptionStatus status;
  final DateTime? createdAt;
  final DateTime? handledAt;
  final String handledBy;
  final String note;
  final bool stockReserved;

  RedemptionRequest({
    required this.id,
    required this.uid,
    this.userName = '',
    required this.rewardId,
    required this.rewardTitle,
    required this.cost,
    this.status = RedemptionStatus.requested,
    this.createdAt,
    this.handledAt,
    this.handledBy = '',
    this.note = '',
    this.stockReserved = false,
  });

  factory RedemptionRequest.fromMap(String id, Map<String, dynamic>? map) {
    final Map<String, dynamic> data = map ?? const <String, dynamic>{};
    return RedemptionRequest(
      id: id,
      uid: data['uid'] as String? ?? '',
      userName: data['userName'] as String? ??
          data['displayName'] as String? ??
          '',
      rewardId: data['rewardId'] as String? ?? '',
      rewardTitle: data['rewardTitle'] as String? ?? '',
      cost: (data['cost'] as num?)?.toInt() ?? 0,
      status: RedemptionStatus.fromKey(data['status'] as String?),
      createdAt: _date(data['createdAt']),
      handledAt: _date(data['handledAt']),
      handledBy: data['handledBy'] as String? ?? '',
      note: data['note'] as String? ?? data['code'] as String? ?? '',
      stockReserved: data['stockReserved'] == true,
    );
  }

  factory RedemptionRequest.fromFirestore(DocumentSnapshot doc) {
    return RedemptionRequest.fromMap(
      doc.id,
      doc.data() as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'userName': userName,
      'rewardId': rewardId,
      'rewardTitle': rewardTitle,
      'cost': cost,
      'status': status.key,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
      'handledAt': handledAt,
      'handledBy': handledBy,
      'note': note,
      'stockReserved': stockReserved,
    };
  }

  bool get isWaiting => status == RedemptionStatus.requested;

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
