import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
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
// alone; Threads again, or Escape, puts it away (decisions.md, *A note is
// its thread, beside its element*; L57). The margin takes its width from
// the page, never from the chat: the panel keeps its width, in any window,
// and the page is laid out at what the margin leaves it (the owner,
// 2026-11-12: "It should squeeze the pages to the center instead. The user
// can always expand if they need."; L95).

/// Where n4's element is in the docked page's window: its first rule, as
/// the width its margin leaves it lays it out.
const n4Docked = Rect.fromLTWH(24, 30, 150, 22);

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

/// n4's row in the list in the phone's sheet.
Finder get n4Row =>
    inPage(find.text('On “${PagesPage.n4.text}” · From the card'));

void main() {
  readsSemantics();

  group('Given v1 docked beside the chat in a full-HD window, P9 and your '
      'two open notes,', () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4Docked));

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, twoNotesBackend(), web, size: wideWindow);
      await openPageIn(tester);
    }

    testWidgets('when Threads is clicked, '
        'then the panel and the chat keep their widths.', (tester) async {
      await show(tester);
      final before = widthsOf(tester);

      await openThreads(tester);

      expect(widthsOf(tester), before);
    });

    testWidgets('when Threads is clicked, '
        'then the page ends where the margin starts, the two as wide as '
        'the panel.', (tester) async {
      await show(tester);
      final panel = tester.getRect(find.byType(PagePane));

      await openThreads(tester);

      final page = tester.getRect(thePage);
      final margin = tester.getRect(theMargin);
      expect(page.left, panel.left);
      expect(margin.left, moreOrLessEquals(page.right));
      expect(margin.right, moreOrLessEquals(panel.right));
    });

    testWidgets('when Threads is clicked, '
        'then the page is laid out at the width the margin leaves it, the '
        'cards beside it.', (tester) async {
      await show(tester);
      final docked = web.shown.sizes.last.width;

      await openThreads(tester);

      expect(web.shown.sizes.last.width, lessThan(docked));
      expect(web.shown.sizes.last.width, tester.getSize(thePage).width);
      expect(
        tester.getTopLeft(n4Card).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    });

    testWidgets('when Threads is clicked, '
        'then nothing lies over the page, and no sheet comes up.', (
      tester,
    ) async {
      await show(tester);

      await openThreads(tester);

      expect(inPage(find.text('QUESTIONS')), findsNothing);
      expect(theSheet, findsNothing);
    });

    testWidgets('when Threads is clicked, '
        "then midway the margin's start lies between the panel's end and "
        'where it comes to stand.', (tester) async {
      await show(tester);
      final panel = tester.getRect(find.byType(PagePane));

      await tester.tap(threadsButton);
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getRect(theMargin).left;
      await letPageSettle(tester);

      expect(
        midway,
        inExclusiveRange(tester.getRect(theMargin).left, panel.right),
      );
    });

    testWidgets('when Threads is clicked, '
        "then within motion.md's limit the margin stands where it comes "
        'to rest.', (tester) async {
      await show(tester);

      await tester.tap(threadsButton);
      await tester.pump();
      await tester.pump(motionLimit);
      final within = tester.getRect(theMargin);
      await letPageSettle(tester);

      expect(within, tester.getRect(theMargin));
    });

    testWidgets('when Threads is clicked twice, '
        'then the page has its width back, with no margin beside it.', (
      tester,
    ) async {
      await show(tester);
      final before = tester.getRect(thePage);

      await openThreads(tester);
      await openThreads(tester);

      expect(tester.getRect(thePage), before);
      expect(theMargin, findsNothing);
    });

    testWidgets('when Threads is clicked and Escape is pressed, '
        'then the page has its width back, with no margin beside it.', (
      tester,
    ) async {
      await show(tester);
      final before = tester.getRect(thePage);
      await openThreads(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(tester.getRect(thePage), before);
      expect(theMargin, findsNothing);
    });

    testWidgets(
      "when Threads is clicked and n4's card is clicked, "
      "then n4's card shows whole, focused, with the light line to its element.",
      (tester) async {
        await show(tester);
        await openThreads(tester);

        await tester.tap(n4Card);
        await letPageSettle(tester);

        expect(
          find.descendant(of: n4Card, matching: find.text('Reply…')),
          findsOneWidget,
        );
        expect(lineOf(tester)?.end, endsBeside(onScreen(tester, n4Docked)));
      },
    );

    testWidgets("when Threads is clicked and n4's card is clicked, "
        'then the margin stays beside the page, the panel as wide as it was.', (
      tester,
    ) async {
      await show(tester);
      final before = widthsOf(tester);
      await openThreads(tester);

      await tester.tap(n4Card);
      await letPageSettle(tester);

      expect(theMargin, findsOneWidget);
      expect(widthsOf(tester), before);
    });

    testWidgets(
      "when Threads is clicked, n4's card is clicked and Escape is pressed, "
      "then the margin stays beside the page, n4's card let go, with no line to its element.",
      (tester) async {
        await show(tester);
        await openThreads(tester);
        await tester.tap(n4Card);
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(theMargin, findsOneWidget);
        expect(lineOf(tester), isNull);
      },
    );
  });

  group('Given v1 docked beside the chat in a full-HD window, with no note '
      'on it,', () {
    late FakePageWeb web;

    setUp(() => web = FakePageWeb());

    Future<void> clickRule(WidgetTester tester) async {
      await startWithPage(tester, PagesPage.backend(), web, size: wideWindow);
      await openPageIn(tester);
      web.shown.tell(ruleClicked200Down(web.shown.sizes.last));
      await letPageSettle(tester);
      // Laid out beside the margin, the page tells where the rule is now,
      // as the layer's anchor follows it.
      web.shown.tell(
        PageRect(
          rect: const Rect.fromLTWH(24, 200, 150, 22),
          viewport: web.shown.sizes.last,
        ),
      );
      await letPageSettle(tester);
    }

    testWidgets('when the page tells a click to note its rule, '
        'then the margin comes beside the page, the panel as wide as it '
        'was.', (tester) async {
      await startWithPage(tester, PagesPage.backend(), web, size: wideWindow);
      await openPageIn(tester);
      final before = widthsOf(tester);

      web.shown.tell(ruleClicked200Down(web.shown.sizes.last));
      await letPageSettle(tester);

      expect(theMargin, findsOneWidget);
      expect(widthsOf(tester), before);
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

    testWidgets(
      'when the page tells a click to note its rule and words are sent, '
      "then the margin's head counts one more.",
      (tester) async {
        await clickRule(tester);

        await sendNote(tester, 'Could it say who wrote it?');

        final count = tester.getTopLeft(inPageBar(find.text('1')));
        final page = tester.getTopRight(thePage);
        expect(count.dx, greaterThanOrEqualTo(page.dx));
        expect(count.dy, greaterThanOrEqualTo(page.dy));
      },
    );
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

  group("Given v1 docked beside the chat in the drawing's 1,280 px window, "
      'P9 and your two open notes,', () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4Docked));

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageIn(tester);
    }

    testWidgets('when Threads is clicked, '
        'then the panel and the chat keep their widths, the margin beside '
        'the page.', (tester) async {
      await show(tester);
      final before = widthsOf(tester);

      await openThreads(tester);

      expect(widthsOf(tester), before);
      expect(
        tester.getTopLeft(n4Card).dx,
        greaterThanOrEqualTo(tester.getTopRight(thePage).dx),
      );
    });

    testWidgets('when Threads is clicked, '
        'then the page keeps its least, the margin the rest of the panel.', (
      tester,
    ) async {
      await show(tester);

      await openThreads(tester);

      expect(
        web.shown.sizes.last.width,
        moreOrLessEquals(SideWidths.pageLeast),
      );
      expect(
        tester.getRect(theMargin).right,
        moreOrLessEquals(tester.getRect(find.byType(PagePane)).right),
      );
    });

    testWidgets('when Threads is clicked twice, '
        'then the panel stands beside the chat as it was.', (tester) async {
      await show(tester);
      final docked = tester.getRect(find.byType(PagePane));

      await openThreads(tester);
      await openThreads(tester);

      expect(tester.getRect(find.byType(PagePane)), docked);
    });
  });

  testWidgets('Given v1 docked beside the chat in a full-HD window, P9 and '
      'your two open notes, and reduced motion, '
      'when Threads is clicked, '
      'then the next frame shows the margin whole beside the page, and '
      'nothing moves.', (tester) async {
    setReducedMotion(tester);
    await startWithPage(
      tester,
      twoNotesBackend(),
      webWith(n4: n4Docked),
      size: wideWindow,
    );
    await openPageIn(tester);
    final panel = tester.getRect(find.byType(PagePane));

    await tester.tap(threadsButton);
    await tester.pump();
    await tester.pump();

    expect(tester.getRect(theMargin).right, moreOrLessEquals(panel.right));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
