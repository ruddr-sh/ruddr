import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'page_margin_test.dart'
    show endsBeside, onScreen, twoNotesBackend, webWith;
import 'page_pane_test.dart' show threadOn;

// Docked, a page's threads come up in a sheet over its lower half, the page
// in sight above it: a thread picked rings its element above the sheet,
// with the light line from the sheet, and steps to the next (design page 9
// v3, *Its threads* and *A thread*; decisions.md, *A note is its thread*;
// L55).

/// Where n4's element and n1's are in the docked page's window: the page's
/// first rule and its third, as the panel's width lays them out.
const n4Docked = Rect.fromLTWH(24, 30, 300, 22);
const n1Docked = Rect.fromLTWH(24, 82, 340, 22);

/// n4's row in the sheet's list, and its thread; n1's thread.
Finder get n4Row =>
    inPage(find.text('On “${PagesPage.n4.text}” · From the card'));
Finder get n4Thread => threadOn(PagesPage.n4.text!);
Finder get n1Thread => threadOn(PagesPage.ruleText);

/// The light line from the sheet's thread, as it paints now: where it
/// starts, at its lowest, and where it ends, in the window; null while it
/// paints none.
({Offset start, Offset end})? risingLineOf(WidgetTester tester) {
  final line = find.byType(PageThreadLine);
  Rect? bounds;
  Offset? end;
  final painted = paints
    ..something((method, arguments) {
      if (method != #drawPath) return false;
      bounds = (arguments[0] as Path).getBounds();
      return true;
    })
    ..something((method, arguments) {
      if (method != #drawCircle) return false;
      end = arguments[0] as Offset;
      return true;
    });
  if (!(painted as Matcher).matches(line, {})) return null;
  final origin = tester.getTopLeft(line);
  return (start: origin + bounds!.bottomRight, end: origin + end!);
}

/// Opens Threads in the sheet and picks n4's row, and waits out what that
/// moves.
Future<void> pickN4(WidgetTester tester) async {
  await openThreads(tester);
  await tester.tap(n4Row);
  await letPageSettle(tester);
}

void main() {
  group('Given v1 docked beside the chat, P9 and your two open notes, n1 '
      "first in page order, n4's element 30 points down the page's window "
      "and n1's 82,", () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4Docked, n1: n1Docked));

    Future<void> show(WidgetTester tester) async {
      await startWithPage(tester, twoNotesBackend(), web);
      await openPageIn(tester);
    }

    testWidgets("when Threads is clicked and n4's row is picked, "
        "then n4's thread shows in the sheet, the second of the two open.", (
      tester,
    ) async {
      await show(tester);

      await pickN4(tester);

      expect(find.descendant(of: theSheet, matching: n4Thread), findsOneWidget);
      expect(
        find.descendant(of: theSheet, matching: find.text('2 of 2')),
        findsOneWidget,
      );
    });

    testWidgets("when Threads is clicked and n4's row is picked, "
        "then the page rings n4's element.", (tester) async {
      await show(tester);

      await pickN4(tester);

      expect(web.shown.layers.last.ring, (
        path: PagesPage.n4.path,
        text: PagesPage.n4.text,
      ));
    });

    testWidgets(
      "when Threads is clicked and n4's row is picked, "
      "then the light line rises from n4's thread in the sheet to its element, beside the ring.",
      (tester) async {
        await show(tester);

        await pickN4(tester);

        final line = risingLineOf(tester);
        expect(tester.getRect(theSheet).contains(line!.start), isTrue);
        expect(line.end, endsBeside(onScreen(tester, n4Docked)));
      },
    );

    testWidgets("when Threads is clicked, n4's row is picked and then "
        '‹ Threads, then the sheet shows the list again.', (tester) async {
      await show(tester);
      await pickN4(tester);

      await tester.tap(inPage(find.bySemanticsLabel('Back to the threads')));
      await letPageSettle(tester);

      expect(n4Thread, findsNothing);
      expect(
        find.descendant(of: theSheet, matching: find.text('THREADS')),
        findsOneWidget,
      );
    });

    testWidgets("when Threads is clicked, n4's row is picked and then "
        '‹ Threads, then nothing on the page is ringed or lined.', (
      tester,
    ) async {
      await show(tester);
      await pickN4(tester);

      await tester.tap(inPage(find.bySemanticsLabel('Back to the threads')));
      await letPageSettle(tester);

      expect(web.shown.layers.last.ring, isNull);
      expect(risingLineOf(tester), isNull);
    });

    testWidgets("when Threads is clicked, n4's row is picked and then ‹, "
        "then n1's thread shows, the one before it in page order.", (
      tester,
    ) async {
      await show(tester);
      await pickN4(tester);

      await tester.tap(inPage(find.bySemanticsLabel('The thread before')));
      await letPageSettle(tester);

      expect(find.descendant(of: theSheet, matching: n1Thread), findsOneWidget);
      expect(
        find.descendant(of: theSheet, matching: find.text('1 of 2')),
        findsOneWidget,
      );
    });

    testWidgets("when Threads is clicked, n4's row is picked and then ›, "
        "then n1's thread shows, round from the last to the first.", (
      tester,
    ) async {
      await show(tester);
      await pickN4(tester);

      await tester.tap(inPage(find.bySemanticsLabel('The thread after')));
      await letPageSettle(tester);

      expect(find.descendant(of: theSheet, matching: n1Thread), findsOneWidget);
    });

    testWidgets("when Threads is clicked, n4's row is picked and then ›, "
        "then the page goes to n1's element, above the sheet.", (tester) async {
      await show(tester);
      await pickN4(tester);

      await tester.tap(inPage(find.bySemanticsLabel('The thread after')));
      await letPageSettle(tester);

      final went = web.shown.wentTo.last;
      expect((went.path, went.text), (PagesPage.rulePath, PagesPage.ruleText));
      expect(
        went.covered * tester.getSize(thePage).height,
        greaterThanOrEqualTo(tester.getSize(theSheet).height),
      );
    });

    testWidgets("when Threads is clicked, n4's row is picked and Escape is "
        'pressed, then the sheet goes away.', (tester) async {
      await show(tester);
      await pickN4(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(theSheet, findsNothing);
    });

    testWidgets("when Threads is clicked, n4's row is picked and Escape is "
        'pressed, then nothing on the page is ringed.', (tester) async {
      await show(tester);
      await pickN4(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(web.shown.layers.last.ring, isNull);
    });

    testWidgets("when Threads is clicked, n4's row is picked and Threads is "
        'clicked again, then the sheet goes away.', (tester) async {
      await show(tester);
      await pickN4(tester);

      await openThreads(tester);

      expect(theSheet, findsNothing);
    });

    testWidgets("when Threads is clicked, n4's row is picked and Threads is "
        'clicked again, then nothing on the page is ringed.', (tester) async {
      await show(tester);
      await pickN4(tester);

      await openThreads(tester);

      expect(web.shown.layers.last.ring, isNull);
    });
  });

  testWidgets(
    "Given v1 docked beside the chat with your two open notes, n4's element "
    "as wide as the page's window, "
    "when Threads is clicked and n4's row is picked, "
    "then the light line rises to the foot of n4's ring.",
    (tester) async {
      const wide = Rect.fromLTWH(0, 30, SideWidths.drawnPanel, 22);
      await startWithPage(
        tester,
        twoNotesBackend(),
        webWith(n4: wide, n1: n1Docked),
      );
      await openPageIn(tester);

      await pickN4(tester);

      final line = risingLineOf(tester)!;
      final element = onScreen(tester, wide);
      expect(line.end.dy, greaterThan(element.bottom));
      expect(line.end.dx, inInclusiveRange(element.left, element.right));
    },
  );
}
