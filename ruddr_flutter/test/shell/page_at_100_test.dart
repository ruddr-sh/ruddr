import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/links.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_docked_test.dart' show n4Docked;
import 'page_margin_test.dart'
    show n1Card, n1Rule, onScreen, twoNotesBackend, webWith;

// A page at 100% (pages.md, *A page at 100%*; the owner, 2026-11-20: "Let's
// have pages at 100%. Previously they were poorly drawn, but no need to
// zoom in automatically"; L189): on a desktop's window, a page and a site
// are laid out and drawn as a browser shows them at 100%, outside the
// app's zoom, as the phone's pages are (L56); the threads' cards keep the
// app's size, each level with what it marks, and a click lands where it
// shows.

void main() {
  readsSemantics();

  group(
    'Given v1 docked beside the chat in a full-HD desktop window, P9 and your two open notes, its threads beside it,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith(n4: n4Docked));

      Future<void> showThreads(WidgetTester tester) async {
        await startWithPage(
          tester,
          twoNotesBackend(),
          web,
          frame: FakeFrame(),
          size: wideWindow,
        );
        await openPageIn(tester);
        await openThreads(tester);
      }

      testWidgets(
        'when it shows, '
        "then the page is laid out as many of its own pixels wide as the screen's pixels it is drawn across.",
        (tester) async {
          await showThreads(tester);

          expect(
            web.shown.sizes.last.width,
            moreOrLessEquals(
              tester.getRect(thePage).width * tester.view.devicePixelRatio,
            ),
          );
        },
      );

      testWidgets(
        'when the page scrolls 120 of its pixels down, '
        "then n1's card stands level with its element, where the window draws it.",
        (tester) async {
          await showThreads(tester);

          web.shown.scrollBy(120);
          await letPageSettle(tester);

          expect(
            tester.getTopLeft(n1Card).dy,
            moreOrLessEquals(
              onScreen(tester, n1Rule.translate(0, -120)).top,
              epsilon: 1e-6,
            ),
          );
        },
      );

      testWidgets("when n4's element is clicked where the window draws it, "
          "then the page reads the press at n4's element, in its own pixels.", (
        tester,
      ) async {
        await showThreads(tester);

        await tester.tapAt(onScreen(tester, n4Docked).center);
        await tester.pump();

        expect(
          (web.shown.presses.single - n4Docked.center).distance < 1e-6,
          isTrue,
        );
      });
    },
  );

  testWidgets(
    "Given Design pages with the artifact's line, in a desktop window, "
    'when its line is clicked, '
    "then each of the web page's own pixels is drawn across one of the screen's.",
    (tester) async {
      final web = siteWeb();
      await startWithPage(
        tester,
        artifactBackend(),
        web,
        frame: FakeFrame(),
        overrides: [OpenedLinks().override],
      );

      await tester.tap(artifactLine);
      await letPageSettle(tester);

      final site = tester.renderObject<RenderBox>(
        find.descendant(
          of: find.bySemanticsLabel('The web page'),
          matching: find.byType(Image),
        ),
      );
      final pixel =
          site.localToGlobal(const Offset(1, 0)) -
          site.localToGlobal(Offset.zero);
      expect(
        pixel.dx * tester.view.devicePixelRatio,
        moreOrLessEquals(1, epsilon: 1e-9),
      );
    },
  );
}
