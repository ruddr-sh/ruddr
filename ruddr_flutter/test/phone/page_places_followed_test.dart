import 'package:flutter_test/flutter_test.dart';

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show endsBeside, onScreen, webWith;
import '../shell/page_places_followed_test.dart' show asItScrolls, asked;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart'
    show firstRulePressed, n1OnPhone, n4OnPhone, openFromCard, risingLineOf;

// On the phone, the page tells the app where its notes stand only while the
// line from what its sheet holds to its element follows them (A742), as beside
// it on the desktop (../shell/page_places_followed_test.dart).

void main() {
  readsSemantics();

  group(
    "Given the decisions page full screen on the phone, its threads up in the sheet, your two open notes on it, n4's element 130 points down the page's window,",
    () {
      late FakePageWeb web;

      setUp(
        () => web = webWith(
          n4: n4OnPhone.translate(0, 100),
          n1: n1OnPhone.translate(0, 100),
        ),
      );

      testWidgets('when it shows, '
          "then it isn't asked where they are.", (tester) async {
        await openFromCard(tester, web);

        expect(asked(web), isFalse);
      });

      testWidgets(
        "when n4's row is picked in the midst of a scroll, 24 points down so far, "
        "then its line ends beside n4's element in every frame that draws it, as the page scrolls on.",
        (tester) async {
          await openFromCard(tester, web);
          web.shown.scrollBy(24, rests: false);

          await tester.tap(n4Row);
          final beside = await asItScrolls(
            tester,
            web,
            () => switch (risingLineOf(tester)) {
              (:final end, start: _) => endsBeside(
                onScreen(tester, web.shown.notePlaces['n4']!),
              ).matches(end, {}),
              null => null,
            },
          );

          expect(beside.last, isTrue);
          expect(beside, isNot(contains(false)));
        },
      );

      testWidgets(
        "when n4's row is picked and ‹ Threads tapped before the page tells where the notes are, "
        "then it isn't asked any more.",
        (tester) async {
          await openFromCard(tester, web);
          web.shown.holdsPlaces = true;
          await tester.tap(n4Row);
          await letPageSettle(tester);
          final waiting = (line: risingLineOf(tester), asked: asked(web));

          await backToTheList(tester);
          web.shown.tellPlaces();
          await letPageSettle(tester);

          expect(waiting, (line: null, asked: true));
          expect(asked(web), isFalse);
        },
      );

      testWidgets(
        "when n4's row is picked and then ‹ Threads, "
        'then it is asked for as long as the line stands or fades out, and not after.',
        (tester) async {
          await openFromCard(tester, web);
          await tester.tap(n4Row);
          await letPageSettle(tester);
          final standing = asked(web);

          await tester.tap(
            find.descendant(
              of: theSheet,
              matching: find.bySemanticsLabel('Back to the threads'),
            ),
          );
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => (line: risingLineOf(tester) != null, asked: asked(web)),
          );

          final fading = frames.where((frame) => frame.line);
          expect(standing, isTrue);
          expect(fading, isNotEmpty);
          expect(fading.every((frame) => frame.asked), isTrue);
          expect(frames.last, (line: false, asked: false));
        },
      );

      testWidgets('when a long press notes its first rule, '
          "then it rings the rule, and isn't asked where the notes are.", (
        tester,
      ) async {
        await openFromCard(tester, web);

        web.shown.tell(firstRulePressed(web.shown.sizes.last));
        await letPageSettle(tester);

        expect(
          (ring: web.shown.layers.last.ring?.path, asked: asked(web)),
          (ring: PagesPage.n4.path, asked: false),
        );
      });
    },
  );
}
