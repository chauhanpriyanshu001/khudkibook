import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:khudkibook/models/gtu_notification_event.dart';

List<GtuNotificationEvent> sortNotificationsByNewest(
  Iterable<GtuNotificationEvent> events,
) {
  final List<GtuNotificationEvent> sorted = events.toList(growable: false);
  sorted.sort((GtuNotificationEvent a, GtuNotificationEvent b) {
    final DateTime left =
        a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final DateTime right =
        b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return right.compareTo(left);
  });
  return sorted;
}

class NotificationInboxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String collectionName = 'notification_events';

  Stream<List<GtuNotificationEvent>> watch({int limit = 100}) {
    return _firestore
        .collection(collectionName)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snapshot) {
      return sortNotificationsByNewest(
        snapshot.docs.map(GtuNotificationEvent.fromFirestore),
      );
    });
  }
}
