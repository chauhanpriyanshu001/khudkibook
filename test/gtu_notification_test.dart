import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khudkibook/models/gtu_notification_event.dart';
import 'package:khudkibook/services/notification_inbox_service.dart';
import 'package:khudkibook/widgets/gtu_notice_detail_sheet.dart';

GtuNotificationEvent event({
  String id = 'gtu_demo',
  DateTime? createdAt,
}) {
  return GtuNotificationEvent(
    id: id,
    slug: 'gtu-demo',
    title: 'GTU Diploma Sem 4 result declared',
    body: 'Summer 2026 - 2 official circulars.',
    url: 'https://khudkibook.in/blog/gtu-demo',
    session: 'Summer 2026',
    resultKind: 'main',
    programs: const <String>['de'],
    branches: const <String>['it'],
    semesters: const <String>['4'],
    createdAt: createdAt,
  );
}

void main() {
  group('GtuNotificationEvent.fromMap', () {
    test('reads the document written by the web watcher', () {
      final DateTime published = DateTime.utc(2026, 9, 27, 12);
      final GtuNotificationEvent parsed = GtuNotificationEvent.fromMap(
        'gtu_result',
        <String, dynamic>{
          'slug': 'gtu-result-declaration-summer-2026',
          'title': 'GTU Diploma Sem 4 result declared',
          'body': 'Summer 2026 - 2 official circulars.',
          'url': 'https://khudkibook.in/blog/gtu-result',
          'session': 'Summer 2026',
          'resultKind': 'main',
          'audience': <String, dynamic>{
            'programs': <dynamic>['de'],
            'branches': <dynamic>['it'],
            'semesters': <dynamic>[4],
          },
          'createdAt': Timestamp.fromDate(published),
        },
      );

      expect(parsed.id, 'gtu_result');
      expect(parsed.slug, 'gtu-result-declaration-summer-2026');
      expect(parsed.title, 'GTU Diploma Sem 4 result declared');
      expect(parsed.programs, <String>['de']);
      expect(parsed.branches, <String>['it']);
      expect(parsed.createdAt!.toUtc(), published);
    });

    test('accepts ISO dates and survives missing fields', () {
      final GtuNotificationEvent parsed = GtuNotificationEvent.fromMap(
        'gtu_iso',
        <String, dynamic>{
          'createdAt': '2026-10-02T08:30:00.000Z',
          'audience': <String, dynamic>{
            'programs': <dynamic>['de', 7],
          },
        },
      );

      expect(parsed.createdAt, DateTime.utc(2026, 10, 2, 8, 30));
      expect(parsed.title, '');
      expect(parsed.programs, <String>['de']);
      expect(parsed.semesters, isEmpty);
    });
  });

  test('sorts notifications by newest first with undated ones last', () {
    final DateTime now = DateTime.utc(2026, 11, 23, 10);
    final List<GtuNotificationEvent> sorted = sortNotificationsByNewest(
      <GtuNotificationEvent>[
        event(id: 'old', createdAt: now.subtract(const Duration(days: 2))),
        event(id: 'undated'),
        event(id: 'new', createdAt: now),
      ],
    );

    expect(
      sorted.map((GtuNotificationEvent item) => item.id).toList(),
      <String>['new', 'old', 'undated'],
    );
  });

  testWidgets('the notice detail sheet keeps the update inside the app', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => showGtuNoticeDetails(context, event()),
              child: const Text('open notice'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open notice'));
    await tester.pumpAndSettle();

    expect(
      find.text('GTU Diploma Sem 4 result declared'),
      findsOneWidget,
    );
    expect(find.textContaining('2 official circulars'), findsOneWidget);
    expect(find.text('Applies to'), findsOneWidget);
    expect(find.text('Sem 4'), findsOneWidget);
    expect(find.text('Summer 2026'), findsWidgets);
  });
}
