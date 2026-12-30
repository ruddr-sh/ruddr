import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show RichText, Scrollable, ScrollableState, ScrollPosition;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../shell/state_next_more_test.dart' show inMoreList, moreListed;
import '../shell/state_next_test.dart' show landingTogether, rowSays;
import '../shell/state_today_test.dart'
    show markOf, near, releasedThenExportPath, wordsShown;
import '../support/app.dart' show deliver;
import '../support/calls.dart' show deliverCall;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/quiet_fixtures.dart' show toldOf;
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import 'push_in_front_test.dart' show toasts;

// Today and Next on the phone (state.md, *Today and Next on the phone*;
// design page 8's round 2, B, settled with the owner's notes, 2026-11-15):
// upright, the lanes headed by faces, the day narrower so that Next keeps
// its place at its right, a tap opening a unit as the phone's sheet, a
// swipe and a pinch moving the day, and Next on the selector showing the
// queues alone; sideways, the desktop's, with a button for full screen,
// which gives the state the whole screen and hides the phone's bars (L148).

/// Opens Sync v2's state with its team's units on the phone, upright, or
/// [window] when given, as [phoneSideways].
Future<void> openTodayOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size window = phoneDrawing,
  List<Override> overrides = const [],
}) async {
  await showStatePageOnPhone(
    tester,
    backend,
    StatePage.syncV2.id,
    window: window,
    overrides: overrides,
  );
  await openState(tester);
}

/// The open chat's app bar.
Finder get chatAppBar => find.descendant(
  of: find.byType(ChatScreen),
  matching: find.byType(PhoneAppBar),
);

/// The open chat's composer.
Finder get chatComposer => find.descendant(
  of: find.byType(ChatScreen),
  matching: find.byType(Composer),
);

/// Where the state's top stands.
double stateTop(WidgetTester tester) =>
    tester.getTopLeft(find.byType(StatePanel)).dy;

/// How many of the chat's app bar, the state's strip, the composer and the
/// state show.
({int appBar, int strip, int composer, int state}) chatParts() => (
  appBar: chatAppBar.evaluate().length,
  strip: stateStrip.evaluate().length,
  composer: chatComposer.evaluate().length,
  state: find.byType(StatePanel).evaluate().length,
);

/// The chat's app bar, the state's strip and the composer back, the state
/// still open.
const allBack = (appBar: 1, strip: 1, composer: 1, state: 1);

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

/// Sync v2's turn, which finished in its conversation.
final syncFinished = Call(
  id: 63,
  item: CallItem(CallType.finished, StatePage.syncV2.id),
  at: DateTime(2026, 11, 6, 14, 32),
  showAs: CallShow.toast,
  chatName: StatePage.syncV2.name,
  avatarSeed: 'sync',
  title: 'Batch retries is in.',
);

/// Two fingers come down [from] apart either side of [at], and spread
/// until they stand [to] apart; then they lift and what they set ends.
Future<void> pinchOpen(
  WidgetTester tester,
  Offset at, {
  required double from,
  required double to,
}) async {
  final left = await tester.startGesture(at - Offset(from / 2, 0));
  final right = await tester.startGesture(at + Offset(from / 2, 0));
  await spreadAndLift(tester, left, right, by: to - from);
}

/// Moves [left] and [right] apart until they stand [by] further apart, a
/// frame at each of a few steps, as fingers do; then lifts both and lets
/// what they set end.
Future<void> spreadAndLift(
  WidgetTester tester,
  TestGesture left,
  TestGesture right, {
  required double by,
}) async {
  const steps = 4;
  final step = Offset(by / 2 / steps, 0);
  for (var each = 0; each < steps; each++) {
    await left.moveBy(-step);
    await right.moveBy(step);
    await tester.pump();
  }
  await left.up();
  await right.up();
  await letMotionEnd(tester);
}

/// A phone as wide as the drawing's, too short for the state's whole, which
/// scrolls.
const shortPhone = Size(412, 440);

/// Where the panel Today and Next stands in is scrolled.
ScrollPosition panelScrollOf(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .ancestor(
            of: find.byType(TodayAndNext),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

/// A finger comes down at [at] and flicks up, each step past a scale's pan
/// slop at once, as a flick's first move is, a frame each; then it lifts,
/// and what it moved ends.
Future<void> flickUp(WidgetTester tester, Offset at) async {
  final finger = await tester.startGesture(at);
  for (var step = 0; step < 2; step++) {
    await finger.moveBy(const Offset(0, -42));
    await tester.pump();
  }
  await finger.up();
  await letMotionEnd(tester);
}

/// Presses Android's Back, and lets what it starts end.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  // Back reaches the phone's navigator a few microtasks after the
  // platform's pop is handled; a pump that elapses time lets it in.
  await tester.pump(Duration.zero);
  await letMotionEnd(tester);
}

/// Whether [words] in Today and Next are cut short, as they draw now.
bool cutShort(WidgetTester tester, String words) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: inToday(find.text(words)),
        matching: find.byType(RichText),
      ),
    )
    .didExceedMaxLines;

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
            for (final lane in ['Sync v2', 'reviewer', 'implementer'])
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

      testWidgets(
        "when you tap the implementer's +3, "
        'then it lists Schema export, Offline banner wraps and Export to CSV, in their order (L422).',
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, inToday(find.text('+3')));

          expect(moreListed(tester), [
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets(
        "when you tap the implementer's +3 and Offline banner wraps in its list, "
        "then its unit's sheet shows it, a fix up next, and holds its item's row (state-r3/p2 A).",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, inToday(find.text('+3')));
          await tapAndLetEnd(
            tester,
            inMoreList(find.text('Offline banner wraps')),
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
              says: onCard(find.text('Up next · a fix')).evaluate().length,
              item: itemRowOnCard('Offline banner wraps').evaluate().length,
            ),
            (sheet: 1, says: 1, item: 1),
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
        "then its unit's sheet says it is in review, and holds its item's row (state-r3/p3 A).",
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
              inReview: onCard(
                find.text('In review · a feature'),
              ).evaluate().length,
              item: itemRowOnCard('Conflict resolution').evaluate().length,
            ),
            (sheet: 1, inReview: 1, item: 1),
          );
        },
      );

      testWidgets("when you tap Conflict resolution's re-review, "
          'then Conflict resolution is read.', (tester) async {
        await openTodayOnPhone(tester, backend);

        await tapAndLetEnd(
          tester,
          barOf('Conflict resolution', TodayWork.review).last,
        );

        expect(
          [for (final (_, item, _) in backend.statesRead) item],
          ['conflicts'],
        );
      });

      testWidgets(
        "when you tap Batch retries' block, "
        "then its unit's sheet places it first in the implementer's order, and holds its item's row (state-r3/p3 A).",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, nextBlockOf('Batch retries'));

          expect(
            (
              place: onCard(
                find.text("First in the implementer's order"),
              ).evaluate().length,
              item: itemRowOnCard('Batch retries').evaluate().length,
            ),
            (place: 1, item: 1),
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

      testWidgets(
        'when you pinch the day open over the dashed line, '
        "then Crash on an empty table's build after it draws as many times wider as your fingers spread.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          final build = barOf('Crash on an empty table', TodayWork.build);
          final before = tester.getSize(build).width;
          // On the coordinator's lane, which holds only marks.
          final at = Offset(
            readLineX(tester),
            tester.getCenter(laneFaceOf(StatePage.syncV2.id)).dy,
          );

          await pinchOpen(tester, at, from: 40, to: 80);

          expect(tester.getSize(build).width, closeTo(before * 80 / 40, 0.01));
        },
      );

      testWidgets(
        "when you pinch the day open over the implementer's bars, "
        "then Crash on an empty table's build after it draws as many times wider as your fingers spread.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          final build = barOf('Crash on an empty table', TodayWork.build);
          final before = tester.getSize(build).width;

          await pinchOpen(tester, onTheDay(tester), from: 40, to: 80);

          expect(tester.getSize(build).width, closeTo(before * 80 / 40, 0.01));
        },
      );

      testWidgets(
        "when you pinch the day open with a finger on each of the axis's 16:30 and 18:00, "
        "then Crash on an empty table's build after it draws as many times wider as your fingers spread.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          final build = barOf('Crash on an empty table', TodayWork.build);
          final before = tester.getSize(build).width;
          final read = tester.getCenter(inToday(find.text('16:30')));
          final hour = tester.getCenter(inToday(find.text('18:00')));
          final apart = hour.dx - read.dx;

          await pinchOpen(
            tester,
            (read + hour) / 2,
            from: apart,
            to: apart * 2,
          );

          expect(tester.getSize(build).width, closeTo(before * 2, 0.01));
        },
      );

      testWidgets(
        "when you pinch the day open over the axis between its 16:30 and 18:00, "
        "then Crash on an empty table's build after it draws as many times wider as your fingers spread.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          final build = barOf('Crash on an empty table', TodayWork.build);
          final before = tester.getSize(build).width;
          final read = tester.getCenter(inToday(find.text('16:30')));
          final hour = tester.getCenter(inToday(find.text('18:00')));

          await pinchOpen(tester, (read + hour) / 2, from: 20, to: 40);

          expect(tester.getSize(build).width, closeTo(before * 40 / 20, 0.01));
        },
      );

      testWidgets(
        'when you swipe the day back and a second finger comes down beside the first and spreads from it, '
        "then Crash on an empty table's build after it draws as many times wider as your fingers spread.",
        (tester) async {
          await openTodayOnPhone(tester, backend);
          final build = barOf('Crash on an empty table', TodayWork.build);
          final before = tester.getSize(build).width;

          final at = onTheDay(tester);
          final one = await tester.startGesture(at);
          // Past a touch's slop, then on, a frame each.
          for (var step = 0; step < 2; step++) {
            await one.moveBy(const Offset(20, 0));
            await tester.pump();
          }
          // 40 right of the first, which moved 40 from where it began.
          final two = await tester.startGesture(at + const Offset(80, 0));
          await spreadAndLift(tester, one, two, by: 40);

          expect(tester.getSize(build).width, closeTo(before * 80 / 40, 0.01));
        },
      );

      testWidgets(
        'when you swipe the day back and a second finger comes down as far past the dashed line as the first stands before it, and both spread from it, '
        'then the dashed line stays under their middle.',
        (tester) async {
          await openTodayOnPhone(tester, backend);
          // On the coordinator's lane, which holds only marks.
          final y = tester.getCenter(laneFaceOf(StatePage.syncV2.id)).dy;
          final start = Offset(readLineX(tester) - 40, y);
          final one = await tester.startGesture(start);
          // Past a touch's slop, then on, a frame each.
          for (var step = 0; step < 2; step++) {
            await one.moveBy(const Offset(20, 0));
            await tester.pump();
          }
          final line = readLineX(tester);
          final first = start.dx + 40;
          final two = await tester.startGesture(Offset(2 * line - first, y));
          await spreadAndLift(tester, one, two, by: 40);

          expect(readLineX(tester), closeTo(line, 0.01));
        },
      );

      testWidgets(
        "when you swipe the day back and, before a frame draws the swipe's last move, a second finger comes down as far past where it took the dashed line as the first stands before it, and both spread from it, "
        'then the dashed line stays under their middle.',
        (tester) async {
          await openTodayOnPhone(tester, backend);
          // On the coordinator's lane, which holds only marks.
          final y = tester.getCenter(laneFaceOf(StatePage.syncV2.id)).dy;
          final start = Offset(readLineX(tester) - 40, y);
          final one = await tester.startGesture(start);
          // Past a touch's slop, then on, a frame each.
          for (var step = 0; step < 2; step++) {
            await one.moveBy(const Offset(20, 0));
            await tester.pump();
          }
          // The swipe takes the dashed line along under the finger.
          final line = readLineX(tester) + 10;
          await one.moveBy(const Offset(10, 0));
          final first = start.dx + 50;
          final two = await tester.startGesture(Offset(2 * line - first, y));
          await spreadAndLift(tester, one, two, by: 40);

          expect(readLineX(tester), closeTo(line, 0.01));
        },
      );

      testWidgets(
        'when you choose Next, '
        "then the implementer's four units show as rows in its order (state-r3/p2 A).",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, zoomTab('Next'));

          expect(
            nextRowsInOrder(tester).join(', '),
            'Batch retries, Schema export, Offline banner wraps, '
            'Export to CSV',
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

  testWidgets(
    "Given Sync v2 with its land queue, Schema export queued after A3's land and Offline banner wraps held until A3 lands, its state open upright on the phone, "
    'when you choose Next, '
    "then Schema export's row says after A3 lands and Offline banner wraps' row says held until A3 lands (S407).",
    (tester) async {
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.waitingOnA3),
      );

      await tapAndLetEnd(tester, zoomTab('Next'));

      expect(
        (
          schema: rowSays('Schema export', 'after A3 lands').evaluate().length,
          banner: rowSays(
            'Offline banner wraps',
            'held until A3 lands',
          ).evaluate().length,
        ),
        (schema: 1, banner: 1),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with six lands waiting after the one being checked, upright on the phone, its state open, "
    "when you tap the coordinator's +6 and Retry jitter in its list, "
    "then Retry jitter's sheet shows it, a fix passed, to land (state-r3/p2 A).",
    (tester) async {
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.landing),
      );

      await tapAndLetEnd(tester, inToday(find.text('+6')));
      await tapAndLetEnd(tester, inMoreList(find.text('Retry jitter')));

      expect(
        (
          sheet: find
              .descendant(
                of: find.byType(UnitCard),
                matching: find.byType(SheetGrab),
              )
              .evaluate()
              .length,
          title: onCard(find.text('Retry jitter')).evaluate().length,
          says: onCard(find.text('Passed, to land · a fix')).evaluate().length,
        ),
        (sheet: 1, title: 1, says: 1),
      );
    },
  );

  testWidgets(
    "Given Sync v2 with six lands waiting after the one being checked, upright on the phone, its state open, "
    "when you tap the coordinator's +6 and Retry jitter in its list, and Retry jitter lands, leaving the queue, "
    'then its sheet, still open, says it landed at 18:50.',
    (tester) async {
      final backend = StatePage.backend(state: StatePage.landing);
      await openTodayOnPhone(tester, backend);

      await tapAndLetEnd(tester, inToday(find.text('+6')));
      await tapAndLetEnd(tester, inMoreList(find.text('Retry jitter')));
      backend.tellState(StatePage.syncV2.id, StatePage.jitterLanded);
      await deliver(tester);
      await letMotionEnd(tester);

      expect(
        (
          title: onCard(find.text('Retry jitter')).evaluate().length,
          landed: onCard(
            find.text('Landed at 18:50 · a fix'),
          ).evaluate().length,
          toLand: onCard(
            find.text('Passed, to land · a fix'),
          ).evaluate().length,
        ),
        (title: 1, landed: 1, toLand: 0),
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, upright on the phone, its state last read at 9:00, so that Offline banner wraps' line of 9:30 is new, its state open, "
    "when you tap the implementer's +3 and Offline banner wraps in its list, "
    'then Offline banner wraps is read, as a tap on its block reads it.',
    (tester) async {
      final backend = StatePage.backend(
        state: toldOf(StatePage.today.copyWith(seenAt: StatePage.at(9, 0))),
      );
      await openTodayOnPhone(tester, backend);

      await tapAndLetEnd(tester, inToday(find.text('+3')));
      await tapAndLetEnd(tester, inMoreList(find.text('Offline banner wraps')));

      expect(
        [for (final (_, item, _) in backend.statesRead) item],
        ['offline-banner'],
      );
    },
  );

  group(
    "Given Sync v2 coming back with its team's units, upright on a phone too short for its state, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets("when you flick up from between the axis's 16:30 and 18:00, "
          'then the panel scrolls.', (tester) async {
        await openTodayOnPhone(tester, backend, window: shortPhone);
        final read = tester.getRect(inToday(find.text('16:30')));
        final hour = tester.getRect(inToday(find.text('18:00')));
        final before = panelScrollOf(tester).pixels;

        await flickUp(
          tester,
          Offset((read.right + hour.left) / 2, read.center.dy),
        );

        expect(panelScrollOf(tester).pixels, greaterThan(before));
      });

      testWidgets(
        "when you flick up from the reviewer's lane at the dashed line, "
        'then the panel scrolls.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: shortPhone);
          final before = panelScrollOf(tester).pixels;

          await flickUp(
            tester,
            Offset(
              readLineX(tester),
              tester.getCenter(laneFaceOf(StatePage.reviewer.id)).dy,
            ),
          );

          expect(panelScrollOf(tester).pixels, greaterThan(before));
        },
      );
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
              for (final lane in ['Sync v2', 'reviewer', 'implementer'])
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
          'then the app bar, the strip and the composer go.', (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);

        await tapAndLetEnd(tester, fullButton('Expand'));

        expect(
          (
            appBar: chatAppBar.evaluate().length,
            strip: stateStrip.evaluate().length,
            composer: chatComposer.evaluate().length,
          ),
          (appBar: 0, strip: 0, composer: 0),
        );
      });

      testWidgets(
        'when you tap Expand, '
        "then the state stands at the screen's top, its row with Collapse heading it.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));

          expect(
            (
              top: stateTop(tester),
              buttonFirst:
                  tester.getTopLeft(fullButton('Collapse')).dy <
                  tester.getTopLeft(find.byType(TodayAndNext)).dy,
            ),
            (top: 0.0, buttonFirst: true),
          );
        },
      );

      testWidgets(
        'when you tap Expand, '
        "then the phone's bars are set to hide, as Android's immersive mode hides them.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final modes = systemUiModes(tester);

          await tapAndLetEnd(tester, fullButton('Expand'));

          expect(modes, [SystemUiMode.immersiveSticky]);
        },
      );

      testWidgets(
        'when you tap Expand and Collapse after it, '
        'then the app bar, the strip and the composer are back, the state still open.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));
          await tapAndLetEnd(tester, fullButton('Collapse'));

          expect(chatParts(), allBack);
        },
      );

      testWidgets('when you tap Expand and Collapse after it, '
          "then the phone's bars are set back to edge to edge.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final modes = systemUiModes(tester);

        await tapAndLetEnd(tester, fullButton('Expand'));
        await tapAndLetEnd(tester, fullButton('Collapse'));

        expect(modes, [SystemUiMode.immersiveSticky, SystemUiMode.edgeToEdge]);
      });

      testWidgets(
        "when you tap Expand and press Android's Back, "
        'then the app bar, the strip and the composer are back, the state still open.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));
          await pressBack(tester);

          expect(chatParts(), allBack);
        },
      );

      testWidgets(
        'when you tap Expand and press Escape on a keyboard attached to it, '
        'then the app bar, the strip and the composer are back, the state still open (A660).',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump(Duration.zero);
          await letMotionEnd(tester);

          expect(chatParts(), allBack);
        },
      );

      testWidgets("when you tap Expand and press Android's Back, "
          "then the phone's bars are set back to edge to edge.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final modes = systemUiModes(tester);

        await tapAndLetEnd(tester, fullButton('Expand'));
        await pressBack(tester);

        expect(modes, [SystemUiMode.immersiveSticky, SystemUiMode.edgeToEdge]);
      });

      testWidgets(
        'when you tap Expand and the phone turns upright, '
        'then the app bar, the strip and the composer are back, the state still open.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));
          setWindowSize(tester, phoneDrawing);
          await tester.pump();
          await letMotionEnd(tester);

          expect(chatParts(), allBack);
        },
      );

      testWidgets('when you tap Expand and the phone turns upright, '
          "then the phone's bars are set back to edge to edge.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final modes = systemUiModes(tester);

        await tapAndLetEnd(tester, fullButton('Expand'));
        setWindowSize(tester, phoneDrawing);
        await tester.pump();
        await letMotionEnd(tester);

        expect(modes, [SystemUiMode.immersiveSticky, SystemUiMode.edgeToEdge]);
      });

      testWidgets(
        'when you tap Expand, and its turn finishes, '
        'then its toast shows, and the server hears that you read no chat (A741).',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, fullButton('Expand'));
          await deliverCall(tester, backend, syncFinished);

          expect(
            (toasts: toasts(), reads: backend.places.last.reads.join(', ')),
            (toasts: 1, reads: ''),
          );
        },
      );

      testWidgets(
        'when you tap Expand, then Collapse, '
        'then the server hears that you read its conversation again (A741).',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final before = backend.places.last.reads.join(', ');

          await tapAndLetEnd(tester, fullButton('Expand'));
          final full = backend.places.last.reads.join(', ');
          await tapAndLetEnd(tester, fullButton('Collapse'));

          final conversation = conversationNamed(StatePage.syncV2.id.value);
          expect(
            (
              before: before,
              full: full,
              after: backend.places.last.reads.join(', '),
            ),
            (before: conversation, full: '', after: conversation),
          );
        },
      );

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

      testWidgets(
        'when it shows, '
        'then its top row holds Expand alone, with no count of what is new nor Mark all read (state-r3/p1 A).',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          expect(
            (
              expand: fullButton('Expand').evaluate().length,
              markAll: inState(find.text('Mark all read')).evaluate().length,
              count: inState(
                find.textContaining(' new since'),
              ).evaluate().length,
            ),
            (expand: 1, markAll: 0, count: 0),
          );
        },
      );

      testWidgets('when you tap Expand and half a short motion passes, '
          "then the state is on its way up to the screen's top.", (
        tester,
      ) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);
        final docked = stateTop(tester);

        await tester.tap(fullButton('Expand'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(stateTop(tester), inExclusiveRange(1, docked - 1));
      });

      testWidgets(
        'when you tap Expand and half a short motion passes, '
        "then the composer is on its way down out of sight, past the screen's foot.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final docked = tester.getTopLeft(chatComposer).dy;

          await tester.tap(fullButton('Expand'));
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            tester.getTopLeft(chatComposer).dy,
            inExclusiveRange(docked + 1, phoneSideways.height - 1),
          );
        },
      );

      testWidgets("when you tap Expand and motion.md's limit passes, "
          "then the state stands at the screen's top.", (tester) async {
        await openTodayOnPhone(tester, backend, window: phoneSideways);

        await tester.tap(fullButton('Expand'));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(stateTop(tester), 0);
      });

      testWidgets(
        'when you tap Expand, Collapse after it and half a short motion passes, '
        'then the state is on its way back down to where it stood docked.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final docked = stateTop(tester);
          await tapAndLetEnd(tester, fullButton('Expand'));

          await tester.tap(fullButton('Collapse'));
          await tester.pump();
          await tester.pump(midMotion);

          expect(stateTop(tester), inExclusiveRange(1, docked - 1));
        },
      );

      testWidgets(
        "when you tap Expand, Collapse after it and motion.md's limit passes, "
        'then the state stands where it stood docked.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);
          final docked = stateTop(tester);
          await tapAndLetEnd(tester, fullButton('Expand'));

          await tester.tap(fullButton('Collapse'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(stateTop(tester), docked);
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
    "then the state stands at the screen's top at once.",
    (tester) async {
      setReducedMotion(tester);
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.today),
        window: phoneSideways,
      );

      await tester.tap(fullButton('Expand'));
      await tester.pump();
      await tester.pump();

      expect(stateTop(tester), 0);
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2 coming back with its team's units, sideways on the phone, its state full screen, "
    'when you tap Collapse and a frame passes, '
    'then the state stands where it stood docked at once.',
    (tester) async {
      setReducedMotion(tester);
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.today),
        window: phoneSideways,
      );
      final docked = stateTop(tester);
      await tapAndLetEnd(tester, fullButton('Expand'));

      await tester.tap(fullButton('Collapse'));
      await tester.pump();
      await tester.pump();

      expect(stateTop(tester), docked);
    },
  );

  group(
    'Given Sync v2 on a day when 0.9.2 was released at 15:40 and Export path landed at 16:00, sideways on the phone, its state open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: releasedThenExportPath));

      testWidgets(
        "when the release's mark is tapped, "
        "then a tip says 0.9.2 released, its words under it having given way to Export path's.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tester.tap(markOf('0.9.2 released'));
          await tester.pump();

          expect(wordsShown(tester, '0.9.2 released'), (under: 0, tip: 1));
        },
      );
    },
  );

  group(
    "Given Sync v2 with its land queue, Crash on an empty table's land checked and six more waiting, upright on the phone, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.landing));

      testWidgets(
        'when it shows, '
        "then the lands come first: Crash on an empty table's block over Batch retries', +6 under it (state-r3/p2 A).",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          final land = tester.getRect(nextBlockOf('Crash on an empty table'));
          final more = tester.getRect(inToday(find.text('+6')));
          final member = tester.getRect(nextBlockOf('Batch retries'));

          expect(
            (
              first: land.bottom <= member.top,
              under: more.top >= land.bottom && more.bottom <= member.top,
            ),
            (first: true, under: true),
          );
        },
      );

      testWidgets(
        'when you choose Next on the selector, '
        "then To land's rows come first, then the implementer's (state-r3/p2 A).",
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, zoomTab('Next'));

          expect(nextRowsInOrder(tester), [
            'Crash on an empty table',
            'Retry jitter',
            'Upload resume',
            'Delta sync',
            'Conflict log',
            'Batch retries',
            'Schema export',
            'Offline banner wraps',
            'Export to CSV',
          ]);
        },
      );

      testWidgets(
        "when you choose Next on the selector and tap Upload resume's row, "
        'then its sheet shows it, passed, to land.',
        (tester) async {
          await openTodayOnPhone(tester, backend);

          await tapAndLetEnd(tester, zoomTab('Next'));
          await tapAndLetEnd(tester, nextRowOf('Upload resume'));

          expect(
            [
              for (final words in [
                'Upload resume',
                'Passed, to land · a feature',
              ])
                onCard(find.text(words)).evaluate().length,
            ],
            [1, 1],
          );
        },
      );
    },
  );

  group(
    "Given Sync v2 with its land queue, Crash on an empty table's land checked, upright on the phone, its state open on Next,",
    () {
      late FakeBackend backend;

      /// The words of its check that say nothing new.
      Finder quiet() => rowSays(
        'Crash on an empty table',
        'Nothing new from its check since 14:05',
      );

      setUp(() => backend = StatePage.backend(state: StatePage.landing));

      testWidgets(
        "when its check says nothing new since 14:05, and motion.md's limit passes, "
        'then its row says so whole, under its title (S905).',
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, zoomTab('Next'));

          backend.tellState(StatePage.syncV2.id, StatePage.landingQuiet);
          await deliver(tester);
          await tester.pump(motionLimit);
          final title = tester.getRect(
            rowSays('Crash on an empty table', 'Crash on an empty table'),
          );
          final words = tester.renderObject<RenderParagraph>(
            find.descendant(of: quiet(), matching: find.byType(RichText)),
          );

          expect(
            (
              under: tester.getRect(quiet()).top >= title.bottom,
              whole: !words.didExceedMaxLines,
            ),
            (under: true, whole: true),
          );
        },
      );

      testWidgets(
        'when its check says nothing new since 14:05, and half a short motion passes, '
        'then those words are opening in under its title (S905).',
        (tester) async {
          await openTodayOnPhone(tester, backend);
          await tapAndLetEnd(tester, zoomTab('Next'));

          backend.tellState(StatePage.syncV2.id, StatePage.landingQuiet);
          await deliver(tester);
          await tester.pump(midMotion);

          expect(openedOf(tester, quiet()), inExclusiveRange(0, 1));
        },
      );
    },
  );

  testWidgets(
    'Given Sync v2 with Crash on an empty table and Retry jitter landing together, checked since 18:40, then five lands waiting, upright on the phone, its state open, '
    'when it shows, '
    "then +5 stands under Crash on an empty table's block, a land each.",
    (tester) async {
      await openTodayOnPhone(tester, StatePage.backend(state: landingTogether));

      final land = tester.getRect(nextBlockOf('Crash on an empty table'));
      final more = tester.getRect(inToday(find.text('+5')));

      expect(more.top >= land.bottom, isTrue);
    },
  );

  group(
    "Given Sync v2 with its land queue, Crash on an empty table's land checked since 18:40 and six more waiting, sideways on the phone, its state open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.landing));

      testWidgets(
        'when you tap Next › over the Next column, '
        "then the queues show alone, Crash on an empty table's row first, checked since 18:40.",
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, nextOverColumn);

          expect(
            (
              first: nextRowsInOrder(tester).first,
              checked: rowSays(
                'Crash on an empty table',
                'checked since 18:40',
              ).evaluate().length,
            ),
            (first: 'Crash on an empty table', checked: 1),
          );
        },
      );

      testWidgets(
        "when you tap Next › over the Next column and Upload resume's row, "
        'then its sheet shows it, passed, to land.',
        (tester) async {
          await openTodayOnPhone(tester, backend, window: phoneSideways);

          await tapAndLetEnd(tester, nextOverColumn);
          await tapAndLetEnd(tester, nextRowOf('Upload resume'));

          expect(
            [
              for (final words in [
                'Upload resume',
                'Passed, to land · a feature',
              ])
                onCard(find.text(words)).evaluate().length,
            ],
            [1, 1],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, upright on the phone, its items last read at 16:30 and its panel last closed at 17:20, "
    'when its state opens, '
    'then the dashed line stands at its words, which read 17:20 (state-r3/p1 A).',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(closedAt: StatePage.at(17, 20)),
      );

      await openTodayOnPhone(tester, backend);

      expect(
        near(
          tester.getCenter(inToday(find.text('17:20'))).dx,
          readLineX(tester),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units, sideways on the phone, its items last read at 16:30 and its panel last closed at 17:20, "
    'when its state opens, '
    'then the dashed line stands at 17:20 on the day, at its words, which read 17:20 (state-r3/p1 A).',
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.today.copyWith(closedAt: StatePage.at(17, 20)),
      );

      await openTodayOnPhone(tester, backend, window: phoneSideways);

      expect(
        (
          words: near(
            tester.getCenter(inToday(find.text('17:20'))).dx,
            readLineX(tester),
          ),
          at: near(
            readLineX(tester),
            xAt(
              tester,
              StatePage.at(17, 20),
              StatePage.at(15, 0),
              StatePage.at(16, 0),
            ),
          ),
        ),
        (words: true, at: true),
      );
    },
  );

  group(
    "Given Sync v2 coming back with its team's units at 18:51, upright on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StatePage.backend(state: StatePage.today));

      testWidgets('when its state opens 280 points wide, '
          "then now 18:51 reads whole at Next's head.", (tester) async {
        await openTodayOnPhone(tester, backend, window: const Size(280, 653));

        expect(timeOverPlan(tester, '18:51'), 'now 18:51');
      });

      testWidgets('when its state opens 402 points wide, '
          "then now 18:51 reads whole at Next's head.", (tester) async {
        await openTodayOnPhone(tester, backend, window: const Size(402, 874));

        expect(cutShort(tester, 'now 18:51'), isFalse);
      });

      testWidgets('when its state opens 411 points wide, '
          "then now 18:51 reads whole at Next's head.", (tester) async {
        await openTodayOnPhone(tester, backend, window: const Size(411, 914));

        expect(cutShort(tester, 'now 18:51'), isFalse);
      });
    },
  );

  testWidgets(
    "Given Sync v2 coming back with its team's units at 18:51, on the phone on its side, "
    'when its state opens, '
    "then now 18:51 reads whole at Next's head.",
    (tester) async {
      await openTodayOnPhone(
        tester,
        StatePage.backend(state: StatePage.today),
        window: phoneSideways,
      );

      expect(timeOverPlan(tester, '18:51'), 'now 18:51');
    },
  );
}
