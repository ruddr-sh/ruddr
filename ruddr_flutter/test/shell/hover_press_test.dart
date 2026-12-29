import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart' show NeedCard;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';

import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'hover_rest_test.dart' show mouseAt;
import 'need_card_test.dart' show designPagesRow, needOf;
import 'review_language_test.dart' show line42, modelAt, openPicker;
import 'review_popups_test.dart' show modelSaid, pickerBackend;

// A press ends what a hover waits for, and a wait that comes due late, the
// app busy meanwhile, first hears what the mouse did (L740; the owner,
// 2026-12-29: "I still can't click on a chat on the chat list without seeing
// the hover of pending decisions, no matter how fast I move the mouse, click
// and move away").

/// Holds the app busy for [time]: the clock goes on, and no timer, frame or
/// move of the mouse is heard until it ends.
void busyFor(WidgetTester tester, Duration time) =>
    (tester.binding as AutomatedTestWidgetsFlutterBinding).elapseBlocking(time);

/// Longer than a hover's wait, as opening a long chat holds the app.
final longerThanTheWait = Motion.hoverDelay * 1.5;

/// How many chats' cards of what waits show.
int cardsShown() => find.byType(NeedCard).evaluate().length;

void main() {
  group(
    "Given Design pages waiting on you with P8 and the decisions page's P9 and P10, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10, PagesPage.p9],
        ),
      );

      testWidgets(
        'when its row is clicked as the mouse comes onto it, and the mouse leaves while the app is busy for longer than the wait, '
        'then no card shows, neither as the app goes on nor once it has heard the mouse leave.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await mouseAt(
            tester,
            tester.getCenter(needOf(designPagesRow)),
          );

          await mouse.down(tester.getCenter(needOf(designPagesRow)));
          await mouse.up();
          busyFor(tester, longerThanTheWait);
          await tester.pump();
          final asItGoesOn = cardsShown();
          await mouse.moveTo(Offset.zero);
          await tester.pump(longerThanTheWait);
          await settle(tester);

          expect(
            (goesOn: asItGoesOn, after: cardsShown()),
            (goesOn: 0, after: 0),
          );
        },
      );

      testWidgets(
        'when its row is clicked and the mouse stays on it, moving a little, for longer than the wait, '
        'then no card shows.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final row = tester.getCenter(needOf(designPagesRow));
          final mouse = await mouseAt(tester, row);

          await mouse.down(row);
          await mouse.up();
          await settle(tester);
          await mouse.moveTo(row.translate(HoverRest.slop * 2, 0));
          await tester.pump(longerThanTheWait);
          await settle(tester);

          expect(cardsShown(), 0);
        },
      );

      testWidgets(
        'when its row is clicked, and the mouse leaves it, comes back and rests there for the wait, '
        'then its card shows.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final row = tester.getCenter(needOf(designPagesRow));
          final mouse = await mouseAt(tester, row);

          await mouse.down(row);
          await mouse.up();
          await settle(tester);
          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await mouse.moveTo(tester.getCenter(needOf(designPagesRow)));
          await tester.pump(Motion.hoverDelay);
          await settle(tester);

          expect(cardsShown(), 1);
        },
      );

      testWidgets(
        'when its row is pressed with the right button and the mouse stays on it for longer than the wait, '
        'then no card shows.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final row = tester.getCenter(needOf(designPagesRow));
          await mouseAt(tester, row);

          await tester.tapAt(
            row,
            buttons: kSecondaryMouseButton,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump(longerThanTheWait);
          await settle(tester);

          expect(cardsShown(), 0);
        },
      );

      testWidgets(
        'when the mouse passes over its row and leaves while the app is busy for longer than the wait, '
        'then no card shows, neither as the app goes on nor once it has heard the mouse leave.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await mouseAt(
            tester,
            tester.getCenter(needOf(designPagesRow)),
          );

          busyFor(tester, longerThanTheWait);
          await tester.pump();
          final asItGoesOn = cardsShown();
          await mouse.moveTo(Offset.zero);
          await tester.pump(longerThanTheWait);
          await settle(tester);

          expect(
            (goesOn: asItGoesOn, after: cardsShown()),
            (goesOn: 0, after: 0),
          );
        },
      );

      testWidgets(
        'when the mouse rests on its row while the app is busy for longer than the wait, and stays there as the app goes on, '
        'then its card shows.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await mouseAt(tester, tester.getCenter(needOf(designPagesRow)));

          busyFor(tester, longerThanTheWait);
          await tester.pump();
          await tester.pump(HoverRest.heardWithin);
          await settle(tester);

          expect(cardsShown(), 1);
        },
      );
    },
  );

  testWidgets(
    'Given the review given the window, the picker picked, its language saying of model on line 42 what it is, '
    'when model is clicked as the mouse comes onto it and the mouse stays there for longer than the wait, '
    'then no tip shows.',
    (tester) async {
      await openPicker(
        tester,
        pickerBackend(hovers: {...ReviewPage.hovers, modelAt: modelSaid}),
      );
      final model = wordIn(tester, codeTextOf(line42), 'model');
      final mouse = await mouseAt(tester, model);

      await mouse.down(model);
      await mouse.up();
      await tester.pump(longerThanTheWait);
      await letPageSettle(tester);

      expect(theHover, findsNothing);
    },
  );
}
