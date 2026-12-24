import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/account.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/sign_in.dart';
import '../support/system.dart';

// Your plan behind the R, as design page 79 v3 draws its menu once you're
// in (#r-in: "Renews Jan 9") and the payments page v7 draws it in #paying
// (Behind the R: the 7 days and what follows them; A declined card: its
// toast), at the window's size; and cancelled, and granted, in the same
// line. Made-up chats, each a still.

/// Draws the window in [brightness] at [now], signed in on Anywhere as
/// you@example.com, its account holding [held], Search open.
Future<void> drawSignedIn(
  WidgetTester tester,
  Brightness brightness, {
  required Clock now,
  required HeldPlan held,
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
      clock: now,
      account: SignedIn(plan: 'anywhere', email: 'you@example.com', held: held),
    ),
    frame: FakeFrame(),
    clock: now,
    overrides: KeptPlanTold().overrides,
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Renewing on Jan 9, at $9.99 a month.
final renewing = HeldPlan(
  plan: PlanName.anywhere,
  cycle: PlanCycle.monthly,
  through: PlanHolding.subscription,
  status: PlanStatus.active,
  nextCharge: dollars('999', at: DateTime(2027, 1, 9, 10)),
);

/// In its 7 days until Nov 26, then $9.99 a month.
final inItsDays = HeldPlan(
  plan: PlanName.anywhere,
  cycle: PlanCycle.monthly,
  through: PlanHolding.subscription,
  status: PlanStatus.trialing,
  trialEndsAt: DateTime(2026, 11, 26, 10),
  nextCharge: dollars('999', at: DateTime(2026, 11, 26, 10)),
);

/// Its card declined at 09:12 on Nov 27.
final declined = HeldPlan(
  plan: PlanName.anywhere,
  cycle: PlanCycle.monthly,
  through: PlanHolding.subscription,
  status: PlanStatus.pastDue,
  nextCharge: dollars('999', at: DateTime(2026, 11, 30, 9, 12)),
  declinedAt: DateTime(2026, 11, 27, 9, 12),
);

/// Cancelled, until Jan 9.
final cancelled = HeldPlan(
  plan: PlanName.anywhere,
  cycle: PlanCycle.monthly,
  through: PlanHolding.subscription,
  status: PlanStatus.cancelAhead,
  until: DateTime(2027, 1, 9, 10),
);

/// Granted until Jan 9.
final granted = HeldPlan(
  plan: PlanName.anywhere,
  through: PlanHolding.grant,
  status: PlanStatus.active,
  until: DateTime(2027, 1, 9, 10),
);

void main() {
  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, renewing on Jan 9, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 12, 10, 14, 30)),
        held: renewing,
      );
      await clickAndSettle(tester, theR);

      expect(await captureWindow(tester, 'a286/r-in.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, renewing on Jan 9, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.dark,
        now: drawingClock(DateTime(2026, 12, 10, 14, 30)),
        held: renewing,
      );
      await clickAndSettle(tester, theR);

      expect(await captureWindow(tester, 'a286/r-in.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, in its 7 days until Nov 26, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 11, 19, 14, 30)),
        held: inItsDays,
      );
      await clickAndSettle(tester, theR);

      expect(await captureWindow(tester, 'a286/plan.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, in its 7 days until Nov 26, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.dark,
        now: drawingClock(DateTime(2026, 11, 19, 14, 30)),
        held: inItsDays,
      );
      await clickAndSettle(tester, theR);

      expect(await captureWindow(tester, 'a286/plan.dark'), desktopDrawing);
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere as you@example.com, its card declined, its toast showing, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 11, 27, 14, 30)),
        held: declined,
      );

      expect(
        await captureWindow(tester, 'a286/declined.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere as you@example.com, its card declined, its toast showing, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.dark,
        now: drawingClock(DateTime(2026, 11, 27, 14, 30)),
        held: declined,
      );

      expect(await captureWindow(tester, 'a286/declined.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, its card declined, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 11, 27, 14, 30)),
        held: declined,
      );
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
      await clickAndSettle(tester, theR);

      expect(
        await captureWindow(tester, 'a286/declined-menu.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    'Given Ruddr signed in on Anywhere at 12:00 on Nov 25, its 7 days ending tomorrow, its toast showing, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 11, 25, 12)),
        held: inItsDays,
      );

      expect(
        await captureWindow(tester, 'a286/trial-ends.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, its card declined, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.dark,
        now: drawingClock(DateTime(2026, 11, 27, 14, 30)),
        held: declined,
      );
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
      await clickAndSettle(tester, theR);

      expect(
        await captureWindow(tester, 'a286/declined-menu.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, cancelled until Jan 9, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 12, 10, 14, 30)),
        held: cancelled,
      );
      await clickAndSettle(tester, theR);

      expect(
        await captureWindow(tester, 'a457/cancelled.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, granted until Jan 9, the R's menu risen, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.light,
        now: drawingClock(DateTime(2026, 12, 10, 14, 30)),
        held: granted,
      );
      await clickAndSettle(tester, theR);

      expect(await captureWindow(tester, 'a457/granted.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, cancelled until Jan 9, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.dark,
        now: drawingClock(DateTime(2026, 12, 10, 14, 30)),
        held: cancelled,
      );
      await clickAndSettle(tester, theR);

      expect(
        await captureWindow(tester, 'a457/cancelled.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Ruddr signed in on Anywhere as you@example.com, granted until Jan 9, the R's menu risen, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSignedIn(
        tester,
        Brightness.dark,
        now: drawingClock(DateTime(2026, 12, 10, 14, 30)),
        held: granted,
      );
      await clickAndSettle(tester, theR);

      expect(await captureWindow(tester, 'a457/granted.dark'), desktopDrawing);
    },
  );
}
