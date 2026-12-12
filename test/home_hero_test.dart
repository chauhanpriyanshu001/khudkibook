import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:khudkibook/screens/home/home_tab.dart';
import 'package:khudkibook/theme/app_theme.dart';

void main() {
  testWidgets(
    'the home hero does not overflow while the app bar collapses',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: CustomScrollView(
              slivers: <Widget>[
                HomeHeroAppBar(
                  branch: 'Civil Engineering',
                  semester: '3',
                  subjectCount: 24,
                  bookCount: 310,
                  paperCount: 96,
                ),
                SliverToBoxAdapter(
                  child: SizedBox(height: 1200, child: Text('content')),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();

      expect(tester.takeException(), isNull);

      // Fully expanded: the whole hero is on screen.
      expect(find.text('Civil Engineering'), findsOneWidget);
      expect(find.byType(HomeHeroStats), findsOneWidget);
      expect(find.text('Semester 3'), findsOneWidget);

      // The content is anchored to the bottom of the panel, so the artwork
      // has the top of the panel to itself.
      expect(
        tester.getTopLeft(find.byType(HomeHeroStats)).dy,
        greaterThan(150),
      );

      // Scroll through the whole collapse of the app bar, from fully expanded
      // down to the collapsed toolbar.
      final double maxExtent = tester.view.physicalSize.height;
      for (double offset = 0; offset < maxExtent; offset += 20) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -20),
          warnIfMissed: false,
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'overflow while scrolling at offset $offset',
        );
      }
    },
  );

  testWidgets(
    'the home hero does not overflow on a phone sized screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: CustomScrollView(
              slivers: <Widget>[
                HomeHeroAppBar(
                  branch: 'Civil Engineering',
                  semester: '3',
                  subjectCount: 24,
                  bookCount: 310,
                  paperCount: 96,
                ),
                SliverToBoxAdapter(
                  child: SizedBox(height: 1200, child: Text('content')),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();

      expect(tester.takeException(), isNull);

      // Scroll through the whole collapse of the app bar on a narrow screen,
      // where the branch title wraps onto a second line.
      for (double offset = 0; offset < 1200; offset += 20) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -20),
          warnIfMissed: false,
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'overflow while scrolling at offset $offset',
        );
      }

      // The hero content keeps hugging the bottom of the panel while it
      // shrinks, it is never squeezed into the panel.
      final double panelBottom =
          tester.getBottomLeft(find.byType(HomeHeroPanel)).dy;
      final double statsBottom =
          tester.getBottomLeft(find.byType(HomeHeroStats)).dy;
      expect(statsBottom, lessThanOrEqualTo(panelBottom));
      expect(statsBottom, greaterThan(panelBottom - 40));
    },
  );
}
