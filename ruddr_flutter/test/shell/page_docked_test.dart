import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'page_margin_test.dart'
    show
        endsBeside,
        lineOf,
        n4Card,
        newNoteCard,
        onScreen,
        twoNotesBackend,
        webWith;
import 'page_pane_test.dart' show sendNote, threadOn;

// Docked, a page's threads stand in the margin beside it, as given the
// window, never in the phone's sheet: Threads brings the margin with the
// list over the page, a thread picked elsewhere or a new note the margin
// alone, and the panel widens by it meanwhile, or takes the window where
// the chat can't keep its least beside it; Threads again, or Escape, gives
// the width back (decisions.md, *A note is its thread, beside its
// element*; L57).

/// Where n4's element is in the docked page's window: its first rule, as
/// the panel's width lays it out.
const n4Docked = Rect.fromLTWH(24, 30, 300, 22);

/// The docked panel's width and the chat's, as the window lays them out
/// now.
({double panel, double chat}) widthsOf(WidgetTester tester) => (
  panel: tester.getSize(find.byType(PagePane)).width,
  chat: tester.getSize(find.byType(ChatArea)).width,
);

/// The page telling the window you clicked its rule to note it, 200 points
/// down the page's window, which is [viewport] big.
PageNoteClick ruleClicked200Down(Size viewport) => PageNoteClick(
  path: PagesPage.rulePath,
  tag: 'li',
  text: PagesPage.ruleText,
  rect: const Rect.fromLTWH(24, 200, 300, 22),
  viewport: viewport,
  address: '#d-card',
  name: 'From the card',
);

/// n4's row in the list over the page.
Finder get n4Row =>
    inPage(find.text('On “${PagesPage.n4.text}” · From the card'));

void main() {
  group('Given v1 docked beside the chat in a window wide enough for its '
      'margin beside the chat, P9 and your two open notes,', () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4Docked));

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, twoNotesBackend(), web, size: wideWindow);
      await openPageIn(tester);
    }

    testWidgets('when Threads is clicked, '
        'then the panel widens by the margin, the chat narrowing as much.', (
      tester,
    ) async {
      await show(tester);
      final before = widthsOf(tester);

      await openThreads(tester);

      final after = widthsOf(tester);
      expect(after.panel, moreOrLessEquals(before.panel + pageColumnWidth));
      expect(after.chat, moreOrLessEquals(before.chat - pageColumnWidth));
    });

    testWidgets('when Threads is clicked, '
        'then the page keeps its docked width, the cards beside it.', (
      tester,
    ) async {
      await show(tester);
      final docked = tester.getSize(thePage).width;

      await openThreads(tester);

      expect(tester.getSize(thePage).width, docked);
      expect(
        tester.getTopLeft(n4Card).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    });

    testWidgets('when Threads is clicked, '
        'then the list lies over the page, beside the margin, and no sheet '
        'comes up.', (tester) async {
      await show(tester);

      await openThreads(tester);

      expect(
        tester.getTopRight(listOverPage).dx,
        lessThanOrEqualTo(tester.getTopLeft(n4Card).dx),
      );
      expect(theSheet, findsNothing);
    });

    testWidgets('when Threads is clicked, '
        "then the panel widens within the motion limit, midway between its "
        'widths.', (tester) async {
      await show(tester);
      final docked = widthsOf(tester).panel;

      await tester.tap(threadsButton);
      await tester.pump();
      await tester.pump(midMotion);
      final widening = widthsOf(tester).panel;
      await tester.pump(motionLimit - midMotion);

      expect(widening, inExclusiveRange(docked, docked + pageColumnWidth));
      expect(
        widthsOf(tester).panel,
        moreOrLessEquals(docked + pageColumnWidth),
      );
    });

    testWidgets('when Threads is clicked twice, '
        'then the panel gives the width back, with no card beside the '
        'page.', (tester) async {
      await show(tester);
      final before = widthsOf(tester);

      await openThreads(tester);
      await openThreads(tester);

      expect(widthsOf(tester), before);
      expect(n4Card, findsNothing);
    });

    testWidgets('when Threads is clicked and Escape is pressed, '
        'then the panel gives the width back, with no card beside the '
        'page.', (tester) async {
      await show(tester);
      final before = widthsOf(tester);
      await openThreads(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(widthsOf(tester), before);
      expect(n4Card, findsNothing);
    });

    testWidgets("when Threads is clicked and n4's row is picked, "
        "then the list gives way and n4's card shows whole, focused, with "
        'the light line to its element.', (tester) async {
      await show(tester);
      await openThreads(tester);

      await tester.tap(n4Row);
      await letPageSettle(tester);

      expect(listOverPage, findsNothing);
      expect(
        find.descendant(of: n4Card, matching: find.text('Reply…')),
        findsOneWidget,
      );
      expect(lineOf(tester)?.end, endsBeside(onScreen(tester, n4Docked)));
    });

    testWidgets("when Threads is clicked and n4's row is picked, "
        'then the panel stays widened by the margin.', (tester) async {
      await show(tester);
      final docked = widthsOf(tester).panel;
      await openThreads(tester);

      await tester.tap(n4Row);
      await letPageSettle(tester);

      expect(
        widthsOf(tester).panel,
        moreOrLessEquals(docked + pageColumnWidth),
      );
    });
  });

  group('Given v1 docked beside the chat in a window wide enough for its '
      'margin, with no note on it,', () {
    late FakePageWeb web;

    setUp(() => web = FakePageWeb());

    Future<void> clickRule(WidgetTester tester) async {
      await startWithPage(tester, PagesPage.backend(), web, size: wideWindow);
      await openPageIn(tester);
      web.shown.tell(ruleClicked200Down(web.shown.sizes.last));
      await letPageSettle(tester);
    }

    testWidgets('when the page tells a click to note its rule, '
        'then the panel widens by the margin.', (tester) async {
      await startWithPage(tester, PagesPage.backend(), web, size: wideWindow);
      await openPageIn(tester);
      final docked = widthsOf(tester).panel;

      web.shown.tell(ruleClicked200Down(web.shown.sizes.last));
      await letPageSettle(tester);

      expect(
        widthsOf(tester).panel,
        moreOrLessEquals(docked + pageColumnWidth),
      );
    });

    testWidgets('when the page tells a click to note its rule, '
        'then a new note opens as a card in the margin, level with the '
        'rule, and no sheet comes up.', (tester) async {
      await clickRule(tester);

      expect(
        tester.getTopLeft(newNoteCard).dy,
        onScreen(tester, const Rect.fromLTWH(24, 200, 300, 22)).top,
      );
      expect(theSheet, findsNothing);
    });

    testWidgets('when the page tells a click to note its rule and words '
        'are sent, then the page stays where it was.', (tester) async {
      await clickRule(tester);

      await sendNote(tester, 'Could it say who wrote it?');

      expect(web.shown.wentTo, isEmpty);
      expect(web.shown.scrolledTo, isEmpty);
    });

    testWidgets('when the page tells a click to note its rule and words '
        'are sent, then the note stays focused in the margin, whole.', (
      tester,
    ) async {
      await clickRule(tester);

      await sendNote(tester, 'Could it say who wrote it?');

      expect(
        find.descendant(
          of: threadOn(PagesPage.ruleText),
          matching: find.text('Reply…'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when the page tells a click to note its rule and words '
        'are sent, then Threads counts one more.', (tester) async {
      await clickRule(tester);

      await sendNote(tester, 'Could it say who wrote it?');

      expect(
        find.descendant(of: threadsButton, matching: find.text('1')),
        findsOneWidget,
      );
    });
  });

  testWidgets('Given your note\'s line in the chat, in a window wide enough '
      "for the page's margin, "
      'when it is clicked, '
      "then the page opens docked, the note's card focused in the margin "
      'and no list over the page.', (tester) async {
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
      view: PagesPage.v1,
      lines: [
        PageLine(
          id: 'page:1:n1:0',
          at: PagesPage.note.at,
          page: PagesPage.id,
          entry: PagesPage.note,
        ),
      ],
    );
    await startWithPage(
      tester,
      backend,
      webWith(n1: const Rect.fromLTWH(24, 120, 300, 22)),
      size: wideWindow,
    );

    await tester.tap(find.text('Your note on Decisions page'));
    await letPageSettle(tester);

    final card = threadOn(PagesPage.ruleText);
    expect(
      find.descendant(of: card, matching: find.text(PagesPage.noteWords)),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(card).dx,
      greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
    );
    expect(listOverPage, findsNothing);
  });

  group("Given v1 docked beside the chat in the drawing's window, too "
      'narrow for its margin beside the chat, P9 and your two open notes,', () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4Docked));

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageIn(tester);
    }

    testWidgets('when Threads is clicked, '
        'then the panel takes the window, the margin beside the page.', (
      tester,
    ) async {
      await show(tester);

      await openThreads(tester);

      expect(tester.getRect(find.byType(PagePane)).left, 0);
      expect(
        tester.getTopLeft(n4Card).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    });

    testWidgets('when Threads is clicked twice, '
        'then the panel docks beside the chat again, as wide as it was.', (
      tester,
    ) async {
      await show(tester);
      final docked = tester.getRect(find.byType(PagePane));

      await openThreads(tester);
      await openThreads(tester);

      expect(tester.getRect(find.byType(PagePane)), docked);
    });
  });

  testWidgets('Given v1 docked beside the chat in a window wide enough for '
      'its margin, P9 and your two open notes, and reduced motion, '
      'when Threads is clicked, '
      'then one frame shows the panel widened by the margin.', (tester) async {
    setReducedMotion(tester);
    await startWithPage(
      tester,
      twoNotesBackend(),
      webWith(n4: n4Docked),
      size: wideWindow,
    );
    await openPageIn(tester);
    final docked = widthsOf(tester).panel;

    await tester.tap(threadsButton);
    await tester.pump();
    await tester.pump();

    expect(widthsOf(tester).panel, moreOrLessEquals(docked + pageColumnWidth));
  });
}
