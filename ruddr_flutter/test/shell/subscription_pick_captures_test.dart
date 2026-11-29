import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/captures.dart';
import '../support/limits_fixtures.dart';
import '../support/picker_fixtures.dart';
import '../support/system.dart';
import 'agent_card_test.dart' show openCard;
import 'limit_wait_test.dart' show heldBy;
import 'subscription_pick_test.dart' show heldOnSecond, openOn;

// Captures of a chat's subscription (S221, A166), for the coordinator to
// hold to the limits page: its agent's card in `#pin`'s three states, where
// it runs (r), pinned there (p) and picked to move (m); and the lines of a
// limit's wait in the thread, `#desk`'s Second's 5 hours (b), no
// subscription with room (c) and room come back (d). The page's lines were
// drawn at 11:12 on Friday, 27 November 2026, Design pages in the page's
// chat's place.

/// Main's week, which ran out at 06:07, until Mon 11:00.
SubscriptionChange mainsWeek() => SubscriptionChange(
  id: 'limit:1',
  at: DateTime(2026, 11, 27, 6, 7),
  ranOut: true,
  subscription: 'Main',
  window: UsageWindowKind.week,
  resetsAt: LimitsPin.mainBack,
);

void main() {
  testWidgets(
    'Given Design pages on Second, Main with no week left until Mon 11:00, in the light theme, '
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Second'),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
        ),
        PickerPage.designPages.id,
      );

      await openCard(tester);
      final size = await captureWindow(tester, 'subscription-pin-r.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages pinned to Second by you at 11:12, its line in its thread, Main and Second with room, in the light theme, '
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Second').copyWith(pinnedAt: LimitsPin.now),
          subscriptions: [LimitsPin.main, LimitsPin.second],
          thread: [
            ...PickerPage.thread,
            SubscriptionChange(
              id: 'switch:1',
              at: LimitsPin.now,
              ranOut: false,
              subscription: 'Second',
              pinned: true,
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      await openCard(tester);
      final size = await captureWindow(tester, 'subscription-pin-p.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages pinned to Second by you at 11:12, its line in its thread, Main and Second with room, in the dark theme, '
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Second').copyWith(pinnedAt: LimitsPin.now),
          subscriptions: [LimitsPin.main, LimitsPin.second],
          thread: [
            ...PickerPage.thread,
            SubscriptionChange(
              id: 'switch:1',
              at: LimitsPin.now,
              ranOut: false,
              subscription: 'Second',
              pinned: true,
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      await openCard(tester);
      final size = await captureWindow(tester, 'subscription-pin-p.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages at rest on Second, Main picked for it by you at 11:12, its line in its thread, Main and Second with room, in the light theme, '
    'when its card opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Second').copyWith(subscriptionPick: 'Main'),
          subscriptions: [LimitsPin.main, LimitsPin.second],
          thread: [
            ...PickerPage.thread,
            SubscriptionChange(
              id: 'switch:1',
              at: LimitsPin.now,
              ranOut: false,
              subscription: 'Main',
              picked: true,
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      await openCard(tester);
      final size = await captureWindow(tester, 'subscription-pin-m.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages held on Second until 11:00, its thread: Main's week ran out at 06:07, it went on on Second, Second's 5 hours ran out at 06:26, then its wait for them, in the light theme, "
    'when its chat opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          heldBy(
            LimitsPin.designPagesOn('Second'),
            heldOnSecond(
              window: UsageWindowKind.fiveHours,
              waitsWindow: UsageWindowKind.fiveHours,
              until: DateTime(2026, 11, 27, 11),
            ),
            word: 'error',
          ),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
          thread: [
            ...PickerPage.thread,
            mainsWeek(),
            SubscriptionChange(
              id: 'switch:2',
              at: DateTime(2026, 11, 27, 6, 7),
              ranOut: false,
              subscription: 'Second',
              runsOn: const RunsOn('Opus', 'max'),
            ),
            SubscriptionChange(
              id: 'limit:3',
              at: DateTime(2026, 11, 27, 6, 26),
              ranOut: true,
              subscription: 'Second',
              window: UsageWindowKind.fiveHours,
              resetsAt: DateTime(2026, 11, 27, 11),
            ),
            SubscriptionChange(
              id: 'switch:4',
              at: DateTime(2026, 11, 27, 6, 26),
              ranOut: false,
              subscription: 'Second',
              window: UsageWindowKind.fiveHours,
              waitsFor: LimitWait.itsReset,
              goesOnAt: DateTime(2026, 11, 27, 11),
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      final size = await captureWindow(tester, 'subscription-desk-b.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages held with no subscription with room until Sun 01:00, its thread: Main's week ran out at 06:07, then its wait for room, in the light theme, "
    'when its chat opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          heldBy(
            LimitsPin.designPagesOn('Main'),
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: DateTime(2026, 11, 27, 6, 7),
              nextTryAt: DateTime(2026, 11, 29, 1, 5),
              window: UsageWindowKind.week,
              waitsFor: LimitWait.room,
              waitsUntil: DateTime(2026, 11, 29, 1),
            ),
            word: 'error',
          ),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
          thread: [
            ...PickerPage.thread,
            mainsWeek(),
            SubscriptionChange(
              id: 'switch:2',
              at: DateTime(2026, 11, 27, 6, 7),
              ranOut: false,
              subscription: 'Main',
              waitsFor: LimitWait.room,
              goesOnAt: DateTime(2026, 11, 29, 1),
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      final size = await captureWindow(tester, 'subscription-desk-c.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on Second, its thread: Main's week ran out at 06:07, its wait for room, then its switch to Second as room came back at 11:00, in the light theme, "
    'when its chat opens and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      await openOn(
        tester,
        LimitsPin.backend(
          LimitsPin.designPagesOn('Second'),
          subscriptions: [LimitsPin.mainOut, LimitsPin.second],
          thread: [
            ...PickerPage.thread,
            mainsWeek(),
            SubscriptionChange(
              id: 'switch:2',
              at: DateTime(2026, 11, 27, 6, 7),
              ranOut: false,
              subscription: 'Main',
              waitsFor: LimitWait.room,
              goesOnAt: DateTime(2026, 11, 29, 1),
            ),
            SubscriptionChange(
              id: 'switch:3',
              at: DateTime(2026, 11, 27, 11),
              ranOut: false,
              subscription: 'Second',
              runsOn: const RunsOn('Opus', 'max'),
            ),
          ],
        ),
        PickerPage.designPages.id,
      );

      final size = await captureWindow(tester, 'subscription-desk-d.light');

      expect(size, desktopDrawing);
    },
  );
}
