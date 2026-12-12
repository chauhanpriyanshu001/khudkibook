import 'package:cloud_firestore/cloud_firestore.dart';

class GtuNotificationEvent {
  final String id;
  final String slug;
  final String title;
  final String body;
  final String url;
  final String session;
  final String resultKind;
  final List<String> programs;
  final List<String> branches;
  final List<String> semesters;
  final DateTime? createdAt;

  const GtuNotificationEvent({
    required this.id,
    required this.slug,
    required this.title,
    required this.body,
    required this.url,
    required this.session,
    required this.resultKind,
    required this.programs,
    required this.branches,
    required this.semesters,
    required this.createdAt,
  });

  factory GtuNotificationEvent.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return GtuNotificationEvent.fromMap(
      doc.id,
      doc.data() ?? <String, dynamic>{},
    );
  }

  factory GtuNotificationEvent.fromMap(
    String id,
    Map<String, dynamic> data,
  ) {
    final Map<String, dynamic> audience =
        data['audience'] is Map<String, dynamic>
            ? data['audience'] as Map<String, dynamic>
            : <String, dynamic>{};

    return GtuNotificationEvent(
      id: id,
      slug: _string(data['slug']),
      title: _string(data['title']),
      body: _string(data['body']),
      url: _string(data['url']),
      session: _string(data['session']),
      resultKind: _string(data['resultKind']),
      programs: _strings(audience['programs']),
      branches: _strings(audience['branches']),
      semesters: _strings(audience['semesters']),
      createdAt: _date(data['createdAt']),
    );
  }

  static String _string(Object? value) => value is String ? value : '';

  static List<String> _strings(Object? value) {
    if (value is! List) return const <String>[];
    return value
        .whereType<String>()
        .toList(growable: false);
  }

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
