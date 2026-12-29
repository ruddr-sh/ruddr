import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';

// The band over a page that slept (L289; live.md, *Round 2*; design page
// 50, rule 12): it floats over the page, which never moves under the
// pointer as it comes and goes; it goes by itself 4 s after the page wakes,
// held while the pointer rests on it, and ✕ closes it at once.

/// The band's words.
final sleptBand = find.textContaining('Reloaded, as it was asleep since');

/// The page's own view, under the band.
final webPage = find.bySemanticsLabel('The web page');

/// Opens the artifact from Design pages' line, leaves for Brief for the 30
/// minutes that put it to sleep, and comes back to it.
Future<void> comeBackAfterItSlept(WidgetTester tester) async {
  await startWithPage(tester, artifactBackend(), siteWeb());
  await tester.tap(artifactLine);
  await letPageSettle(tester);
  await showChat(tester, DecisionsPage.brief.id);
  await tester.pump(LiveLimits.away);
  await showChat(tester, PagesPage.chat.id);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given the artifact opened from Design pages, asleep after 30 minutes away, on the desktop,',
    () {
      testWidgets(
        'when you come back to it and its band goes by its ✕, '
        'then the page stands where it stood under the band, the band having stood over it.',
        (tester) async {
          await comeBackAfterItSlept(tester);
          final band = tester.getRect(sleptBand);
          final under = tester.getRect(webPage);
          await tester.tap(find.bySemanticsLabel('Close'));
          await letPageSettle(tester);

          expect(
            (
              over:
                  under.contains(band.topLeft) &&
                  under.contains(band.bottomRight),
              page: tester.getRect(webPage),
            ),
            (over: true, page: under),
          );
        },
      );

      testWidgets('when you come back to it and click ✕ on its band, '
          'then the band goes at once, before its time.', (tester) async {
        await comeBackAfterItSlept(tester);

        await tester.tap(find.bySemanticsLabel('Close'));
        await letPageSettle(tester);

        expect(sleptBand, findsNothing);
      });

      testWidgets("when you come back to it and the band's time passes, "
          'then the band goes by itself.', (tester) async {
        await comeBackAfterItSlept(tester);

        await tester.pump(sleptBandStays);
        await letPageSettle(tester);

        expect(sleptBand, findsNothing);
      });

      testWidgets(
        "when you come back to it and rest the pointer on its band past the band's time, "
        'then the band stays.',
        (tester) async {
          await comeBackAfterItSlept(tester);

          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(sleptBand));
          await tester.pump();
          await tester.pump(sleptBandStays * 2);
          await letPageSettle(tester);

          expect(sleptBand, findsOneWidget);
        },
      );

      testWidgets(
        "when you come back to it, rest the pointer on its band past the band's time, and move it off, "
        'then the band stays, its time running again from there.',
        (tester) async {
          await comeBackAfterItSlept(tester);

          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(sleptBand));
          await tester.pump();
          await tester.pump(sleptBandStays * 2);
          await mouse.moveTo(Offset.zero);
          await letPageSettle(tester);

          expect(sleptBand, findsOneWidget);
        },
      );

      testWidgets(
        "when you come back to it, rest the pointer on its band past the band's time, move it off, and the band's time passes, "
        'then the band goes by itself.',
        (tester) async {
          await comeBackAfterItSlept(tester);

          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(sleptBand));
          await tester.pump();
          await tester.pump(sleptBandStays * 2);
          await mouse.moveTo(Offset.zero);
          await tester.pump();
          await tester.pump(sleptBandStays);
          await letPageSettle(tester);

          expect(sleptBand, findsNothing);
        },
      );
    },
  );
}
