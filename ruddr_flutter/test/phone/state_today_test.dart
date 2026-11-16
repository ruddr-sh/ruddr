import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Today and Next on the phone (state.md, *Today and Next on the phone*;
// design page 8's round 2, B, settled with the owner's notes, 2026-11-15):
// upright, the lanes headed by faces, the day narrower so that Next keeps
// its place at its right, a tap opening a unit as the phone's sheet, a
// swipe and a pinch moving the day, and Next on the selector showing the
// queues alone; sideways, the desktop's, with a button for full screen.

/// Opens Sync v2's state with its team's units on the phone, upright, or
/// [window] when given, as [phoneSideways].
Future<void> openTodayOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size window = phoneDrawing,
}) async {
  await showStatePageOnPhone(
    tester,
    backend,
    StatePage.syncV2.id,
    window: window,
  );
  await openState(tester);
}

/// The open chat's app bar.
Finder get chatAppBar => find.descendant(
  of: find.byType(ChatScreen),
  matching: find.byType(PhoneAppBar),
);

/// The state's button for full screen, labelled [label]: Expand, or
/// Collapse while it is.
Finder fullButton(String label) => inState(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// Where Sync v2's day stands, upright: the dashed line's place, on the
/// implementer's lane.
Offset onTheDay(WidgetTester tester) => Offset(
  readLineX(tester),
  tester.getCenter(laneFaceOf(StatePage.implementer.id)).dy,
);

/// Presses Android's Back, and lets what it starts end.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  // Back reaches the phone's navigator a few microtasks after the
  // platform's pop is handled; a pump that elapses time lets it in.
  await tester.pump(Duration.zero);
  await letMotionEnd(tester);
}

void main() {
  group(
    "Given Sync v2 coming back with its team's units, upright on the phone, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets(
        'when it shows, '
        "then its lanes are headed by the coordinator's, the reviewer's and the implementer's faces, in its team's order, with no names.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          final tops = [
            for (final chat in [
              StatePage.syncV2.id,
              StatePage.reviewer.id,
              StatePage.implementer.id,
            ])
              tester.getTopLeft(laneFaceOf(chat)).dy,
          ];
          final names = [
            for (final lane in ['coordinator', 'reviewer', 'implementer'])
              ...inToday(find.text(lane)).evaluate(),
          ];

          expect(
            (inOrder: listEquals(tops, [...tops]..sort()), names: names.length),
            (inOrder: true, names: 0),
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then the implementer's Next holds Batch retries alone, +3 under it.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          final block = tester.getRect(nextBlockOf('Batch retries'));
          final more = tester.getRect(inToday(find.text('+3')));

          expect(
            (
              shown: nextBeside(
                tester,
                laneFaceOf(StatePage.implementer.id),
              ).join(', '),
              under: more.top >= block.bottom && more.left >= block.left,
            ),
            (shown: 'Batch retries', under: true),
          );
        },
      );

      testWidgets('when it shows, '
          "then Next stands at the day's right, inside the panel.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend);

        final block = tester.getRect(nextBlockOf('Batch retries'));

        expect(
          (
            right:
                block.left >=
                tester.getRect(barOf('Batch uploads', TodayWork.wait)).right,
            inside:
                block.right <= tester.getRect(find.byType(StatePanel)).right,
          ),
          (right: true, inside: true),
        );
      });

      testWidgets('when it shows, '
          "then its units' items are no rows under Today and Next.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend);

        expect(
          (
            today: find.byType(TodayAndNext).evaluate().length,
            conflicts: blockRow('Conflict resolution').evaluate().length,
          ),
          (today: 1, conflicts: 0),
        );
      });

      testWidgets(
        "when you tap Conflict resolution's re-review, "
        "then its unit's sheet says it is in review, over its item's history.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(
            tester,
            barOf('Conflict resolution', TodayWork.review).last,
          );

          expect(
            (
              sheet: find
                  .descendant(
                    of: find.byType(UnitCard),
                    matching: find.byType(SheetGrab),
                  )
                  .evaluate()
                  .length,
              inReview: onCard(find.text('In review')).evaluate().length,
              history: onCard(
                find.text(
                  'Designed: per-field merges, as you chose',
                  findRichText: true,
                ),
              ).evaluate().length,
            ),
            (sheet: 1, inReview: 1, history: 1),
          );
        },
      );

      testWidgets("when you tap Conflict resolution's re-review, "
          'then the strip counts 3 new.', (tester) async {
        await openTodayOnPhone(tester, backend);

        await tapAndLetEnd(
          tester,
          barOf('Conflict resolution', TodayWork.review).last,
        );

        expect(onStrip(find.text('3 new')), findsOneWidget);
      });

      testWidgets(
        "when you tap Batch retries' block, "
        "then its unit's sheet places it first in the implementer's order, over its item's history.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, nextBlockOf('Batch retries'));

          expect(
            (
              place: onCard(
                find.text("First in the implementer's order"),
              ).evaluate().length,
              history: onCard(
                find.text('After batch uploads', findRichText: true),
              ).evaluate().length,
            ),
            (place: 1, history: 1),
          );
        },
      );

      testWidgets('when you swipe the day to the right, '
          'then it goes back, the dashed line further right.', (tester) async {
        await openTodayOnPhone(tester, backend);
        final before = readLineX(tester);

        await tester.dragFrom(onTheDay(tester), const Offset(100, 0));
        await letMotionEnd(tester);

        expect(readLineX(tester), greaterThan(before));
      });

      testWidgets('when you pinch the day open over the dashed line, '
          "then Crash on an empty table's build after it draws wider.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend);
        final build = barOf('Crash on an empty table', TodayWork.build);
        final before = tester.getSize(build).width;
        // On the coordinator's lane, which holds only marks.
        final at = Offset(
          readLineX(tester),
          tester.getCenter(laneFaceOf(StatePage.syncV2.id)).dy,
        );

        final one = await tester.startGesture(at - const Offset(6, 0));
        final two = await tester.startGesture(at + const Offset(6, 0));
        for (var step = 0; step < 6; step++) {
          await one.moveBy(const Offset(-10, 0));
          await two.moveBy(const Offset(10, 0));
          await tester.pump();
        }
        await one.up();
        await two.up();
        await letMotionEnd(tester);

        expect(tester.getSize(build).width, greaterThan(before));
      });

      testWidgets(
        'when you choose Next, '
        "then the implementer's four blocks show in its order, wrapping onto a second line.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, zoomTab('Next'));

          expect(
            (
              blocks: nextInOrder(tester).join(', '),
              wraps:
                  tester.getRect(nextBlockOf('Export to CSV')).top >=
                  tester.getRect(nextBlockOf('Batch retries')).bottom,
            ),
            (
              blocks:
                  'Batch retries, Schema export, Offline banner wraps, '
                  'Export to CSV',
              wraps: true,
            ),
          );
        },
      );

      testWidgets(
        'when you choose Next, '
        "then only the implementer's lane shows, the coordinator's gone with the day.",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, zoomTab('Next'));

          expect(
            (
              coordinator: laneFaceOf(StatePage.syncV2.id).evaluate().length,
              reviewer: laneFaceOf(StatePage.reviewer.id).evaluate().length,
              implementer: laneFaceOf(
                StatePage.implementer.id,
              ).evaluate().length,
              bars: find.byType(TodayBar).evaluate().length,
            ),
            (coordinator: 0, reviewer: 0, implementer: 1, bars: 0),
          );
        },
      );

      testWidgets('when you choose Next and 4 h after it, '
          "then the day's lanes and bars are back.", (tester) async {
        await openTodayOnPhone(tester, backend);

        await tapAndLetEnd(tester, zoomTab('Next'));
        await tapAndLetEnd(tester, zoomTab('4 h'));

        expect(
          (
            coordinator: laneFaceOf(StatePage.syncV2.id).evaluate().length,
            wait: barOf('Batch uploads', TodayWork.wait).evaluate().length,
          ),
          (coordinator: 1, wait: 1),
        );
      });
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, sideways on the phone, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets(
        'when it shows, '
        "then its lanes are named, the coordinator's, the reviewer's and the implementer's.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          expect(
            [
              for (final lane in ['coordinator', 'reviewer', 'implementer'])
                inToday(find.text(lane)).evaluate().length,
            ],
            [1, 1, 1],
          );
        },
      );

      testWidgets(
        'when it shows, '
        "then the implementer's Next holds Batch retries and Schema export, and says 2 more.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          expect(
            (
              shown: nextOn(tester, 'implementer').join(', '),
              more: inToday(find.text('+2')).evaluate().length,
            ),
            (shown: 'Batch retries, Schema export', more: 1),
          );
        },
      );

      testWidgets('when you tap Expand, '
          'then the app bar goes, the strip heading the screen in its place.', (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final top = tester.getTopLeft(chatAppBar).dy;

        await tapAndLetEnd(tester, fullButton('Expand'));

        expect(
          (
            appBar: chatAppBar.evaluate().length,
            strip: tester.getTopLeft(stateStrip).dy,
          ),
          (appBar: 0, strip: top),
        );
      });

      testWidgets('when you tap Expand and Collapse after it, '
          'then the app bar is back over the strip.', (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);

        await tapAndLetEnd(tester, fullButton('Expand'));
        await tapAndLetEnd(tester, fullButton('Collapse'));

        expect(
          tester.getBottomLeft(chatAppBar).dy,
          lessThanOrEqualTo(tester.getTopLeft(stateStrip).dy),
        );
      });

      testWidgets("when you tap Expand and press Android's Back, "
          'then the app bar is back, the state still open.', (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);

        await tapAndLetEnd(tester, fullButton('Expand'));
        await pressBack(tester);

        expect(
          (
            appBar: chatAppBar.evaluate().length,
            state: find.byType(StatePanel).evaluate().length,
          ),
          (appBar: 1, state: 1),
        );
      });

      testWidgets('when you tap Expand and tap the strip, '
          'then the app bar is back, the state still open.', (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);

        await tapAndLetEnd(tester, fullButton('Expand'));
        await tapAndLetEnd(tester, stateStrip);

        expect(
          (
            appBar: chatAppBar.evaluate().length,
            state: find.byType(StatePanel).evaluate().length,
          ),
          (appBar: 1, state: 1),
        );
      });

      testWidgets(
        'when you tap Expand, and the phone turns upright and back sideways, '
        'then the app bar stands over the strip again.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));
          setWindowSize(tester, phoneDrawing);
          await tester.pump();
          await letMotionEnd(tester);
          setWindowSize(tester, phoneSideways);
          await tester.pump();
          await letMotionEnd(tester);

          expect(chatAppBar, findsOneWidget);
        },
      );

      testWidgets('when you mark all read, '
          'then Expand stays where it stood.', (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final before = tester.getRect(fullButton('Expand'));

        await tester.tap(inState(find.text('Mark all read')));
        await deliver(tester);
        await letMotionEnd(tester);

        expect(tester.getRect(fullButton('Expand')), before);
      });

      testWidgets('when you tap Expand and half a short motion passes, '
          "then the strip is on its way up to the app bar's place.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final from = tester.getTopLeft(stateStrip).dy;
        final to = tester.getTopLeft(chatAppBar).dy;

        await tester.tap(fullButton('Expand'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(stateStrip).dy,
          inExclusiveRange(to + 1, from - 1),
        );
      });

      testWidgets("when you tap Expand and motion.md's limit passes, "
          "then the strip stands in the app bar's place.", (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final to = tester.getTopLeft(chatAppBar).dy;

        await tester.tap(fullButton('Expand'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(tester.getTopLeft(stateStrip).dy, to);
      });

      testWidgets(
        'when you tap Expand, Collapse after it and half a short motion passes, '
        'then the strip is on its way back down to where it stood docked.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final docked = tester.getTopLeft(stateStrip).dy;
          await tapAndLetEnd(tester, fullButton('Expand'));
          final full = tester.getTopLeft(stateStrip).dy;

          await tester.tap(fullButton('Collapse'));
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getTopLeft(stateStrip).dy,
            inExclusiveRange(full + 1, docked - 1),
          );
        },
      );

      testWidgets(
        "when you tap Expand, Collapse after it and motion.md's limit passes, "
        'then the strip stands where it stood docked.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final docked = tester.getTopLeft(stateStrip).dy;
          await tapAndLetEnd(tester, fullButton('Expand'));

          await tester.tap(fullButton('Collapse'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(tester.getTopLeft(stateStrip).dy, docked);
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, on a phone sideways at 600 wide, the least it is sideways, its state open, "
    'when it shows, '
    "then the implementer's Next holds Batch retries and Schema export, and says 2 more.",
    (tester) async {
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.today),
        window: const Size(600, 412),
      );

      expect(
        (
          shown: nextOn(tester, 'implementer').join(', '),
          more: inToday(find.text('+2')).evaluate().length,
        ),
        (shown: 'Batch retries, Schema export', more: 1),
      );
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2 coming back with its team's units, sideways on the phone, its state open, "
    'when you tap Expand and a frame passes, '
    "then the strip stands in the app bar's place at once.",
    (tester) async {
      setReducedMotion(tester);
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.today),
        window: phoneSideways,
      );
      final to = tester.getTopLeft(chatAppBar).dy;

      await tester.tap(fullButton('Expand'));
      await tester.pump();
      await tester.pump();

      expect(tester.getTopLeft(stateStrip).dy, to);
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2 coming back with its team's units, sideways on the phone, its state full screen, "
    'when you tap Collapse and a frame passes, '
    'then the strip stands where it stood docked at once.',
    (tester) async {
      setReducedMotion(tester);
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.today),
        window: phoneSideways,
      );
      final docked = tester.getTopLeft(stateStrip).dy;
      await tapAndLetEnd(tester, fullButton('Expand'));

      await tester.tap(fullButton('Collapse'));
      await tester.pump();
      await tester.pump();

      expect(tester.getTopLeft(stateStrip).dy, docked);
    },
  );
}
