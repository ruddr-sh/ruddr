import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, openFromCard;

// L97: the page's sheet on the phone follows a swipe on its grab or its
// head, and a tap on the page above it closes it, as the popover's sheets
// do (the owner, 2026-11-13: "bottom sheets on mobile should be draggable,
// and clicking outside should close them.").

/// The page's sheet's grab.
Finder get sheetGrab =>
    find.descendant(of: theSheet, matching: find.byType(SheetGrab));

/// The middle of the page in sight above its sheet.
Offset pageAbove(WidgetTester tester) {
  final page = tester.getRect(thePage);
  final sheet = tester.getRect(theSheet);
  return Offset(page.center.dx, (page.top + sheet.top) / 2);
}

void main() {
  readsSemantics();

  group(
    'Given the decisions page full screen on the phone from its card, its threads up in the sheet,',
    () {
      testWidgets('when you swipe its grab down, '
          'then the sheet follows your finger.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));

        final swipe = await tester.startGesture(tester.getCenter(sheetGrab));
        // Past the slop, from where the swipe takes the sheet.
        await swipe.moveBy(const Offset(0, 20));
        await tester.pump();
        final before = tester.getRect(theSheet).top;
        await swipe.moveBy(const Offset(0, 16));
        await tester.pump();
        final after = tester.getRect(theSheet).top;
        await swipe.up();

        expect(after - before, 16);
      });

      testWidgets('when you swipe its grab down by its height, '
          "then within motion.md's limit after you let go the sheet is "
          'gone.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));

        await tester.drag(
          sheetGrab,
          Offset(0, tester.getSize(theSheet).height),
        );
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(theSheet, findsNothing);
      });

      testWidgets('when you fling its grab down a third of its height, '
          "then within motion.md's limit after you let go the sheet is "
          'gone.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));

        await tester.fling(
          sheetGrab,
          Offset(0, tester.getSize(theSheet).height / 3),
          1000,
        );
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(theSheet, findsNothing);
      });

      testWidgets('when you swipe its grab down a little, '
          "then within motion.md's limit after you let go it stands where "
          'it stood.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
        final risen = tester.getRect(theSheet);

        // The slop and a little more.
        await tester.drag(sheetGrab, const Offset(0, 24));
        await tester.pump();
        final settling = tester.getRect(theSheet).top;
        final moved = await settle(tester);

        expect(settling, greaterThan(risen.top));
        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(tester.getRect(theSheet), risen);
      });

      testWidgets('when you tap the page above it, '
          'then the sheet starts going back down.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
        final risen = tester.getRect(theSheet);

        await tester.tapAt(pageAbove(tester));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getRect(theSheet).top,
          inExclusiveRange(risen.top, tester.getRect(thePage).bottom),
        );
      });

      testWidgets('when you tap the page above it, '
          "then within motion.md's limit the sheet is gone.", (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));

        await tester.tapAt(pageAbove(tester));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(theSheet, findsNothing);
      });

      testWidgets('when you scroll the page above it, '
          'then the sheet stays where it stood.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
        final risen = tester.getRect(theSheet);

        await tester.dragFrom(pageAbove(tester), const Offset(0, -80));
        await letPageSettle(tester);

        expect(tester.getRect(theSheet), risen);
      });

      testWidgets("when n4's row is picked and its thread's head swiped down "
          "by the sheet's height, "
          "then within motion.md's limit after you let go the sheet is "
          'gone.', (tester) async {
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
        await tester.tap(n4Row);
        await letPageSettle(tester);

        await tester.drag(
          find.descendant(of: theSheet, matching: find.text('2 of 2')),
          Offset(0, tester.getSize(theSheet).height),
        );
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(theSheet, findsNothing);
      });
    },
  );

  group(
    'Given reduced motion and the decisions page full screen on the phone from its card, its threads up in the sheet,',
    () {
      testWidgets('when you tap the page above it, '
          'then the next frame shows the sheet gone, and nothing moves.', (
        tester,
      ) async {
        setReducedMotion(tester);
        await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));

        await tester.tapAt(pageAbove(tester));
        await tester.pump();

        expect(theSheet, findsNothing);
        expect(tester.hasRunningAnimations, isFalse);
      });
    },
  );
}
