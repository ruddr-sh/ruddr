import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;

import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_pane_test.dart' show threadOn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone, openFromCard;
import 'page_sheet_test.dart' show sheetGrab;
import 'sheet_pulls_up_test.dart'
    show listOf, pullAndLet, pulledTopOf, sheetTopOf, toTheTop;

// L183: a sheet resting below its full height takes a pull up from
// anywhere on its list, not only its grab, as a finger moves, in small
// moves a frame apart: it rises with the finger, its list unscrolled until
// it's fully up, and a pull that goes on past there scrolls the list in the
// same move (phone.md, *A sheet pulls up*).

/// n20, the page's fifth note, the last whole in sight as the sheet rests.
final n20 = PagesPage.eightMore.first;

/// n20's row, in the middle of the sheet's list.
Finder get n20Row =>
    find.descendant(of: theSheet, matching: find.text(n20.words!));

/// Pulls what [finder] finds as a finger does, in moves a frame apart: 20
/// px first, past the touch slop, which scrolls nothing, then [by], down
/// when more than zero, 8 px a move, and holds it there.
Future<TestGesture> pullInMoves(
  WidgetTester tester,
  Finder finder,
  double by,
) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await gesture.moveBy(Offset(0, by < 0 ? -20 : 20));
  await tester.pump();
  final move = by < 0 ? -8.0 : 8.0;
  var left = by;
  while (left.abs() > move.abs()) {
    await gesture.moveBy(Offset(0, move));
    await tester.pump();
    left -= move;
  }
  await gesture.moveBy(Offset(0, left));
  await tester.pump();
  return gesture;
}

void main() {
  readsSemantics();

  group(
    'Given the decisions page full screen on the phone with your six notes, its threads at rest in the sheet, a little longer than it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1SixNotes,
          questions: [PagesPage.p9],
        ),
      );

      Future<void> show(WidgetTester tester) => openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: backend,
      );

      testWidgets(
        "when n20's row, in the middle of its list, is pulled up to the page's top, "
        'then the sheet stands under the app bar, its list unscrolled.',
        (tester) async {
          await show(tester);

          final gesture = await pullInMoves(tester, n20Row, toTheTop(tester));
          final top = sheetTopOf(tester);
          final scrolled = listOf(tester).pixels;
          await gesture.up();

          expect(
            (
              under:
                  (top - pulledTopOf(tester)).abs() < precisionErrorTolerance,
              scrolled: scrolled,
            ),
            (under: true, scrolled: 0.0),
          );
        },
      );

      testWidgets("when n20's row is pulled a third of the way up and let go, "
          'then the sheet rests again where it was.', (tester) async {
        await show(tester);
        final rested = sheetTopOf(tester);

        final gesture = await pullInMoves(tester, n20Row, toTheTop(tester) / 3);
        await gesture.up();
        await settle(tester);

        expect(sheetTopOf(tester), moreOrLessEquals(rested));
      });

      testWidgets("when n20's row is tapped, "
          "then n20's thread shows whole in the sheet.", (tester) async {
        await show(tester);

        await tester.tap(n20Row);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: threadOn(n20.text!),
            matching: find.text(n20.words!),
          ),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone with your six notes, its threads pulled up in the sheet by its grab, '
    "when n20's row is pulled down two thirds of the way to where the sheet rests and let go, "
    'then the sheet rests again where it was.',
    (tester) async {
      await openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1SixNotes,
          questions: [PagesPage.p9],
        ),
      );
      final rested = sheetTopOf(tester);
      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);

      final gesture = await pullInMoves(
        tester,
        n20Row,
        (rested - sheetTopOf(tester)) * 2 / 3,
      );
      await gesture.up();
      await settle(tester);

      expect(sheetTopOf(tester), moreOrLessEquals(rested));
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone with forty notes, its threads at rest in the sheet, longer than it pulled up too, '
    "when n20's row is pulled up to the page's top and 80 px on, "
    'then the sheet stands under the app bar and its list has scrolled by those 80 px.',
    (tester) async {
      await openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1FortyNotes,
          questions: [PagesPage.p9],
        ),
      );

      final gesture = await pullInMoves(tester, n20Row, toTheTop(tester) - 80);
      final top = sheetTopOf(tester);
      final scrolled = listOf(tester).pixels;
      await gesture.up();

      expect(
        (
          under: (top - pulledTopOf(tester)).abs() < precisionErrorTolerance,
          // The list's own pixels, under the phone's zoom.
          by80:
              (scrolled - 80 / PhoneShell.zoom).abs() < precisionErrorTolerance,
        ),
        (under: true, by80: true),
      );
    },
  );
}
