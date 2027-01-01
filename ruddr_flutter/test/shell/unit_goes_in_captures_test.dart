import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../phone/state_today_test.dart' show openTodayOnPhone;
import '../support/captures.dart';
import '../support/one_unit_review.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show phoneDrawing;
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import 'state_today_test.dart' show openToday;
import 'team_review_test.dart' show openTeamReview;

// Captures of a finished unit that waits to land with others (S1031): its bar
// and its card in Today, and its row in its team's review, on the desktop and
// on the phone.

/// Sync v2 with Retry uploads built from 16:40 to 17:20, its review held at
/// 17:50 and passed at 18:30 to go in with the seventh part.
FakeBackend waiting() => withOneUnit(
  StatePage.unit(
    'A1',
    'Retry uploads',
    status: UnitStatus.passed,
    goesInWith: 'the seventh part',
    place: 1,
    steps: [
      StatePage.step(UnitStepKind.started, 16, 40, 'implementer'),
      StatePage.step(UnitStepKind.done, 17, 20, 'implementer'),
      StatePage.step(UnitStepKind.held, 17, 50, 'coordinator'),
      StatePage.step(UnitStepKind.passed, 18, 30, 'reviewer'),
    ],
  ),
  const ReviewUnit(
    key: 'A1',
    name: 'A1',
    title: 'Retry uploads',
    member: 'implementer',
    reviewer: 'reviewer',
    status: UnitStatus.passed,
    goesInWith: 'the seventh part',
    round: 1,
  ),
);

/// Opens its state on the desktop, the mouse on its build's bar.
Future<void> showCard(WidgetTester tester) async {
  await openToday(tester, waiting());
  await restMouseOn(tester, barOf('Retry uploads', TodayWork.build));
}

/// Opens its state on the phone, and its sheet from its build's bar.
Future<void> showSheet(WidgetTester tester) async {
  await openTodayOnPhone(tester, waiting());
  await tapAndLetEnd(tester, barOf('Retry uploads', TodayWork.build));
}

/// Opens its team's review on the phone, from its card in the chat.
Future<void> showRowOnPhone(WidgetTester tester) async {
  await openTodayOnPhone(tester, waiting());
  await tester.tap(find.text('Open review'));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    'Given Sync v2 with Retry uploads passed to go in with the seventh part, its state open, the mouse on its bar, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showCard(tester);

      final size = await captureWindow(tester, 'unit-goes-in.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Sync v2 with Retry uploads passed to go in with the seventh part, its state open, the mouse on its bar, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showCard(tester);

      final size = await captureWindow(tester, 'unit-goes-in.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Retry uploads' sheet on the phone, passed to go in with the seventh part, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSheet(tester);

      final size = await captureWindow(tester, 'phone-unit-goes-in.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Retry uploads' sheet on the phone, passed to go in with the seventh part, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSheet(tester);

      final size = await captureWindow(tester, 'phone-unit-goes-in.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, Retry uploads passed to go in with the seventh part, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openTeamReview(tester, waiting());

      final size = await captureWindow(tester, 'review-unit-goes-in.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, Retry uploads passed to go in with the seventh part, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openTeamReview(tester, waiting());

      final size = await captureWindow(tester, 'review-unit-goes-in.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's review on the phone, Retry uploads passed to go in with the seventh part, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showRowOnPhone(tester);

      final size = await captureWindow(
        tester,
        'phone-review-unit-goes-in.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's review on the phone, Retry uploads passed to go in with the seventh part, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showRowOnPhone(tester);

      final size = await captureWindow(
        tester,
        'phone-review-unit-goes-in.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
