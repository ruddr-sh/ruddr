import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/follows_foot.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/page_margin_test.dart' show webWith;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_screen_test.dart'
    show n1OnPhone, n4OnPhone, openAtQuestion, openFromCard;
import 'page_sheet_test.dart' show pageAbove, sheetGrab;

// A96: a phone's sheet with its grab, whose content is longer than it,
// rests where it opens, its list fading at its foot; pulled up by its grab,
// or by its list once that's at its top, it takes the page under the app
// bar, and pulled down it rests again, and further down it goes (phone.md,
// *A sheet pulls up*; design page 21, A page's threads and Pulled up).

/// The decisions page's server with your ten notes open on its v1, n1 and
/// n4 and eight more, and P9 open on it.
FakeBackend tenNotesBackend() => PagesPage.backend(
  row: PagesPage.page.copyWith(seenVersion: 1),
  view: PagesPage.v1TenNotes,
  questions: [PagesPage.p9],
);

/// Where the sheet's top stands.
double sheetTopOf(WidgetTester tester) => tester.getRect(theSheet).top;

/// Where the page stands, under its app bar, and its middle.
Rect pageOf(WidgetTester tester) => tester.getRect(thePage);

/// The list in the sheet, as it is scrolled.
ScrollPosition listOf(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: theSheet, matching: find.byType(Scrollable)).first,
    )
    .position;

/// The page's first thread's row in the sheet's list.
Finder get firstRow =>
    find.descendant(of: theSheet, matching: find.text(PagesPage.n4.words!));

/// The sheet's list itself.
Finder get theList =>
    find.descendant(of: theSheet, matching: find.byType(CustomScrollView));

/// What scrolls in a thread or a question whole in the sheet, following
/// its foot.
Finder get footScroll => find.descendant(
  of: find.descendant(of: theSheet, matching: find.byType(FollowsFoot)),
  matching: find.byType(Scrollable),
);

/// How [footScroll] is scrolled.
ScrollPosition footScrollOf(WidgetTester tester) =>
    tester.state<ScrollableState>(footScroll).position;

/// The scrim over the page under the sheet.
Finder scrimOf(WidgetTester tester) {
  final scrim = Palette.of(tester.element(theSheet)).scrim;
  return find.byWidgetPredicate(
    (widget) => widget is ColoredBox && widget.color == scrim,
  );
}

/// Pulls what [finder] finds 20 px first, past the touch slop, which
/// scrolls nothing but takes a sheet by its grab that far, then by [by],
/// down when more than zero, and holds it there.
Future<TestGesture> pullAndHold(
  WidgetTester tester,
  Finder finder,
  double by,
) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await gesture.moveBy(Offset(0, by < 0 ? -20 : 20));
  await tester.pump();
  await gesture.moveBy(Offset(0, by));
  await tester.pump();
  return gesture;
}

/// Pulls what [finder] finds by [by], as [pullAndHold] does, and lets it
/// go where it is.
Future<void> pullAndLet(WidgetTester tester, Finder finder, double by) async {
  final gesture = await pullAndHold(tester, finder, by);
  await gesture.up();
  await tester.pump();
}

/// Where the sheet's top stands pulled up: under the page's app bar, its
/// scrim between, as the screen draws it, at the phone's zoom.
double pulledTopOf(WidgetTester tester) =>
    pageOf(tester).top + SheetSwipe.underAppBar * PhoneShell.zoom;

/// How far the sheet's top has to go to stand under the page's app bar.
double toTheTop(WidgetTester tester) =>
    pulledTopOf(tester) - sheetTopOf(tester);

void main() {
  readsSemantics();

  group(
    'Given the decisions page full screen on the phone with your ten notes, its threads up in the sheet, longer than it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = tenNotesBackend());

      Future<void> show(WidgetTester tester) => openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: backend,
      );

      testWidgets(
        'when it shows, '
        "then the sheet rests on the page's lower half, its list going on below its foot.",
        (tester) async {
          await show(tester);

          expect(
            (
              lowerHalf:
                  sheetTopOf(tester) >=
                  pageOf(tester).center.dy - precisionErrorTolerance,
              goesOn: listOf(tester).maxScrollExtent > 0,
            ),
            (lowerHalf: true, goesOn: true),
          );
        },
      );

      testWidgets("when its grab is pulled up to the page's top and let go, "
          'then the sheet takes the page under its app bar.', (tester) async {
        await show(tester);

        await pullAndLet(tester, sheetGrab, toTheTop(tester));
        await settle(tester);

        expect(sheetTopOf(tester), moreOrLessEquals(pulledTopOf(tester)));
      });

      testWidgets("when its grab is pulled up to the page's top and let go, "
          'then the page under it dims as under a sheet over the screen.', (
        tester,
      ) async {
        await show(tester);
        final atRest = opacityOf(tester, scrimOf(tester));

        await pullAndLet(tester, sheetGrab, toTheTop(tester));
        await settle(tester);

        expect(
          (atRest: atRest, pulled: opacityOf(tester, scrimOf(tester))),
          (atRest: 0.0, pulled: 1.0),
        );
      });

      testWidgets('when its grab is pulled a third of the way up and let go, '
          "then the sheet rests again on the page's lower half.", (
        tester,
      ) async {
        await show(tester);
        final rested = sheetTopOf(tester);

        await pullAndLet(tester, sheetGrab, toTheTop(tester) / 3);
        await settle(tester);

        expect(sheetTopOf(tester), moreOrLessEquals(rested));
      });

      testWidgets(
        'when its grab is pulled two thirds of the way up and let go and half a short motion passes, '
        "then the sheet is gliding up to the page's top.",
        (tester) async {
          await show(tester);

          await pullAndLet(tester, sheetGrab, toTheTop(tester) * 2 / 3);
          final letGo = sheetTopOf(tester);
          await tester.pump(midMotion);
          final midway = sheetTopOf(tester);
          await settle(tester);
          final up = sheetTopOf(tester);

          expect(
            (rises: up < letGo, between: midway < letGo && midway > up),
            (rises: true, between: true),
          );
        },
      );

      testWidgets(
        "when its grab is pulled two thirds of the way up and let go and motion.md's limit passes, "
        'then the sheet stands under the app bar, gliding no more.',
        (tester) async {
          await show(tester);

          await pullAndLet(tester, sheetGrab, toTheTop(tester) * 2 / 3);
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = sheetTopOf(tester);
          await settle(tester);

          expect(
            (
              under:
                  (atLimit - pulledTopOf(tester)).abs() <
                  precisionErrorTolerance,
              still: atLimit == sheetTopOf(tester),
            ),
            (under: true, still: true),
          );
        },
      );

      testWidgets('when its list is pulled up from its top a little, '
          'then the sheet rises with the finger, its list unscrolled.', (
        tester,
      ) async {
        await show(tester);
        final rested = sheetTopOf(tester);

        final gesture = await pullAndHold(tester, firstRow, -60);
        final held = sheetTopOf(tester);
        final scrolled = listOf(tester).pixels;
        await gesture.up();

        expect(
          (
            rose: (rested - held - 60).abs() < precisionErrorTolerance,
            scrolled: scrolled,
          ),
          (rose: true, scrolled: 0.0),
        );
      });
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone with your forty notes, its threads up in the sheet, more than the page holds, '
    "when its list is pulled up from its top past the page's top, "
    'then the sheet takes the page under its app bar and its list scrolls the rest.',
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

      final gesture = await pullAndHold(
        tester,
        firstRow,
        toTheTop(tester) - 80,
      );
      final top = sheetTopOf(tester);
      final list = listOf(tester);
      final (scrolled, end) = (list.pixels, list.maxScrollExtent);
      await gesture.up();

      expect(
        (
          under: (top - pulledTopOf(tester)).abs() < precisionErrorTolerance,
          scrolled: scrolled > 0 && scrolled < end,
        ),
        (under: true, scrolled: true),
      );
    },
  );

  group(
    'Given the decisions page full screen on the phone with your ten notes, its threads pulled up in the sheet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = tenNotesBackend());

      /// Shows the page's threads and pulls the sheet up by its grab.
      Future<double> showPulledUp(WidgetTester tester) async {
        await openFromCard(
          tester,
          webWith(n4: n4OnPhone, n1: n1OnPhone),
          backend: backend,
        );
        final rested = sheetTopOf(tester);
        await pullAndLet(tester, sheetGrab, toTheTop(tester));
        await settle(tester);
        return rested;
      }

      testWidgets('when its grab is pulled down a little way and let go, '
          "then the sheet rests again on the page's lower half.", (
        tester,
      ) async {
        final rested = await showPulledUp(tester);

        await pullAndLet(tester, sheetGrab, (rested - sheetTopOf(tester)) / 2);
        await settle(tester);

        expect(sheetTopOf(tester), moreOrLessEquals(rested));
      });

      testWidgets(
        'when its grab is pulled down a little way and let go and half a short motion passes, '
        'then the sheet is gliding down to where it rests.',
        (tester) async {
          final rested = await showPulledUp(tester);

          await pullAndLet(
            tester,
            sheetGrab,
            (rested - sheetTopOf(tester)) / 2,
          );
          final letGo = sheetTopOf(tester);
          await tester.pump(midMotion);
          final midway = sheetTopOf(tester);
          await settle(tester);
          final down = sheetTopOf(tester);

          expect(
            (lowers: down > letGo, between: midway > letGo && midway < down),
            (lowers: true, between: true),
          );
        },
      );

      testWidgets(
        "when its grab is pulled down a little way and let go and motion.md's limit passes, "
        "then the sheet rests on the page's lower half, gliding no more.",
        (tester) async {
          final rested = await showPulledUp(tester);

          await pullAndLet(
            tester,
            sheetGrab,
            (rested - sheetTopOf(tester)) / 2,
          );
          await tester.pump(motionLimit);
          await tester.pump();
          final atLimit = sheetTopOf(tester);
          await settle(tester);

          expect(
            (
              rests: (atLimit - rested).abs() < precisionErrorTolerance,
              still: atLimit == sheetTopOf(tester),
            ),
            (rests: true, still: true),
          );
        },
      );

      testWidgets(
        'when its grab is pulled down to just above where it rests and on past it, '
        'then the sheet follows the finger the whole way.',
        (tester) async {
          final rested = await showPulledUp(tester);

          final gesture = await pullAndHold(tester, sheetGrab, 40);
          await gesture.moveBy(Offset(0, rested - sheetTopOf(tester) - 20));
          await tester.pump();
          final above = sheetTopOf(tester);
          await gesture.moveBy(const Offset(0, 80));
          await tester.pump();
          final past = sheetTopOf(tester);
          await gesture.up();

          expect(past - above, moreOrLessEquals(80));
        },
      );

      testWidgets(
        'when the page above it is tapped and half a short motion passes, '
        'then the page under it is still dimmed, but less, as the sheet goes.',
        (tester) async {
          await showPulledUp(tester);

          await tester.tapAt(pageAbove(tester));
          await tester.pump();
          await tester.pump(midMotion);
          final dimmed = opacityOf(tester, scrimOf(tester));

          expect((fading: dimmed > 0 && dimmed < 1), (fading: true));
        },
      );

      testWidgets('when its list is pulled down from its top a little way, '
          'then the sheet comes down with the finger, its list unscrolled.', (
        tester,
      ) async {
        await showPulledUp(tester);
        final up = sheetTopOf(tester);

        final gesture = await pullAndHold(tester, firstRow, 60);
        final held = sheetTopOf(tester);
        final scrolled = listOf(tester).pixels;
        await gesture.up();

        expect(
          (
            down: (held - up - 60).abs() < precisionErrorTolerance,
            scrolled: scrolled,
          ),
          (down: true, scrolled: 0.0),
        );
      });

      testWidgets(
        'when its grab is pulled down past where it rests by all its height there, '
        'then the sheet goes.',
        (tester) async {
          final rested = await showPulledUp(tester);

          await pullAndLet(
            tester,
            sheetGrab,
            rested - sheetTopOf(tester) + pageOf(tester).bottom - rested,
          );
          await settle(tester);

          expect(theSheet, findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and the decisions page full screen on the phone with your ten notes, its threads up in the sheet, '
    'when its grab is pulled two thirds of the way up and let go, '
    'then the next frame shows the sheet under the app bar, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: tenNotesBackend(),
      );

      await pullAndLet(tester, sheetGrab, toTheTop(tester) * 2 / 3);
      await tester.pump();

      expect(
        (
          under:
              (sheetTopOf(tester) - pulledTopOf(tester)).abs() <
              precisionErrorTolerance,
          moving: moving(tester),
        ),
        (under: true, moving: false),
      );
    },
  );

  testWidgets(
    'Given reduced motion and the decisions page full screen on the phone with your ten notes, its threads pulled up in the sheet, '
    'when its grab is pulled down a little way and let go, '
    'then the next frame shows the sheet where it rests, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: tenNotesBackend(),
      );
      final rested = sheetTopOf(tester);
      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);

      await pullAndLet(tester, sheetGrab, (rested - sheetTopOf(tester)) / 2);
      await tester.pump();

      expect(
        (
          rests: (sheetTopOf(tester) - rested).abs() < precisionErrorTolerance,
          moving: moving(tester),
        ),
        (rests: true, moving: false),
      );
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone with forty notes, its threads pulled up in the sheet, its list scrolled, and the sheet brought back down to where it rests by its grab, '
    'when its list is pulled up a little, '
    'then the sheet rises with the finger, its list where it was.',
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
      final rested = sheetTopOf(tester);
      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);
      await tester.drag(theList, const Offset(0, -80));
      await settle(tester);
      await pullAndLet(tester, sheetGrab, rested - sheetTopOf(tester));
      await settle(tester);
      final down = sheetTopOf(tester);
      final scrolled = listOf(tester).pixels;

      final gesture = await pullAndHold(tester, theList, -60);
      final held = sheetTopOf(tester);
      final after = listOf(tester).pixels;
      await gesture.up();

      expect(
        (
          wasScrolled: scrolled > 0,
          rose: (down - held - 60).abs() < precisionErrorTolerance,
          kept: after == scrolled,
        ),
        (wasScrolled: true, rose: true, kept: true),
      );
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone at P9, whole in the sheet, longer than it, '
    'when the question is pulled up from its top a little, '
    'then the sheet rises with the finger, the question unscrolled.',
    (tester) async {
      await openAtQuestion(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: tenNotesBackend(),
      );
      final rested = sheetTopOf(tester);
      final goesOn = footScrollOf(tester).maxScrollExtent > 0;

      final gesture = await pullAndHold(tester, footScroll, -60);
      final held = sheetTopOf(tester);
      final scrolled = footScrollOf(tester).pixels;
      await gesture.up();

      expect(
        (
          goesOn: goesOn,
          rose: (rested - held - 60).abs() < precisionErrorTolerance,
          scrolled: scrolled,
        ),
        (goesOn: true, rose: true, scrolled: 0.0),
      );
    },
  );

  testWidgets(
    "Given the decisions page full screen on the phone with your ten notes, n4's thread whole in the sheet with the agent's long reply, longer than it, "
    'when the thread is pulled up from its top a little, '
    'then the sheet rises with the finger, the thread unscrolled.',
    (tester) async {
      await openFromCard(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1LongThread,
          questions: [PagesPage.p9],
        ),
      );
      await tester.tap(firstRow);
      await letPageSettle(tester);
      final rested = sheetTopOf(tester);
      final goesOn = footScrollOf(tester).maxScrollExtent > 0;

      final gesture = await pullAndHold(tester, footScroll, -60);
      final held = sheetTopOf(tester);
      final scrolled = footScrollOf(tester).pixels;
      await gesture.up();

      expect(
        (
          goesOn: goesOn,
          rose: (rested - held - 60).abs() < precisionErrorTolerance,
          scrolled: scrolled,
        ),
        (goesOn: true, rose: true, scrolled: 0.0),
      );
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone with your two notes, its threads up in the sheet, shorter than it, '
    "when its grab is pulled up to the page's top and let go, "
    'then the sheet stays where it rests.',
    (tester) async {
      await openFromCard(tester, webWith(n4: n4OnPhone, n1: n1OnPhone));
      final rested = sheetTopOf(tester);

      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);

      expect(sheetTopOf(tester), rested);
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone at P9, whole in the sheet, longer than it, '
    "when its grab is pulled up to the page's top and let go, "
    'then the sheet takes the page under its app bar, the question growing with it.',
    (tester) async {
      await openAtQuestion(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: tenNotesBackend(),
      );
      final question = find.descendant(
        of: theSheet,
        matching: find.byType(DecisionPane),
      );
      final before = tester.getRect(question).height;

      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);

      expect(
        (
          under:
              (sheetTopOf(tester) - pulledTopOf(tester)).abs() <
              precisionErrorTolerance,
          grew: tester.getRect(question).height > before,
        ),
        (under: true, grew: true),
      );
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone at P9, whole in the sheet pulled up under its app bar, '
    'when the keyboard comes up and goes down again, '
    'then the question stands where it stood, as tall.',
    (tester) async {
      await openAtQuestion(
        tester,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        backend: tenNotesBackend(),
      );
      await pullAndLet(tester, sheetGrab, toTheTop(tester));
      await settle(tester);
      final question = find.descendant(
        of: theSheet,
        matching: find.byType(DecisionPane),
      );
      final before = tester.getRect(question);
      addTearDown(tester.view.resetViewInsets);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await settle(tester);
      tester.view.resetViewInsets();
      await tester.pump();
      await settle(tester);

      expect(tester.getRect(question), before);
    },
  );
}
