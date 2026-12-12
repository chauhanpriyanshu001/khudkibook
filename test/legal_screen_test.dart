import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:khudkibook/screens/legal/legal_documents.dart';
import 'package:khudkibook/screens/legal/legal_screen.dart';
import 'package:khudkibook/theme/app_theme.dart';

void main() {
  test('every legal document has readable content and a website link', () {
    expect(legalDocuments.length, 7);
    for (final LegalDocument document in legalDocuments) {
      expect(document.sections, isNotEmpty);
      expect(document.updated, isNotEmpty);
      expect(document.url, startsWith('https://khudkibook.in/'));
      for (final LegalSection section in document.sections) {
        expect(section.title, isNotEmpty);
        expect(section.paragraphs, isNotEmpty);
      }
      expect(legalDocumentFor(document.id).title, document.title);
    }
  });

  testWidgets('the legal hub lists the policies', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const LegalScreen(),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    expect(find.text('Legal & policies'), findsOneWidget);
    expect(find.text('Terms & Conditions'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('DMCA Policy'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
  });

  testWidgets('a policy can be opened from the hub', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const LegalScreen(),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    await tester.tap(find.text('Terms & Conditions'));
    await tester.pumpAndSettle();

    expect(find.text('1. Acceptance of Terms'), findsOneWidget);
    expect(find.text('The fine print, made simple'), findsNothing);
  });

  testWidgets('the consent line opens the privacy policy',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: LegalConsentLine()),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();

    expect(find.text('Introduction'), findsOneWidget);
  });
}
