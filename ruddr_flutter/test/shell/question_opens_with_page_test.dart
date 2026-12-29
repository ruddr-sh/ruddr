import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart'
    show systemNotificationsProvider;

import '../support/app.dart' show FakeFrame;
import '../support/calls.dart';
import '../support/decision_panel.dart' show decisionWords;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';

// On the desktop as on the phone (A628; phone/question_opens_with_page_test):
// a question asked on a page, opened before its page is listed, shows on its
// page once it is.

/// The call P9 made as it was asked.
final p9Call = Call(
  id: 9,
  item: CallItem(
    CallType.decision,
    PagesPage.p9.chat,
    decision: PagesPage.p9.id,
  ),
  at: DateTime(2026, 11, 6, 14, 20),
  avatarSeed: 'design-pages',
  title: PagesPage.p9Question,
);

void main() {
  readsSemantics();

  group(
    "Given Ruddr just started on the desktop, its server yet to list the pages, and P9's notification clicked,",
    () {
      late FakeBackend backend;
      late Completer<void> pages;

      setUp(() => backend = PagesPage.backend(questions: [PagesPage.p9]));

      Future<void> clicksP9(WidgetTester tester) async {
        // In the test's own time, as it's completed there.
        pages = Completer();
        backend.pagesHeld = pages.future;
        final notifications = FakeNotifications();
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          frame: FakeFrame(),
          overrides: [
            systemNotificationsProvider.overrideWithValue(notifications),
          ],
        );
        notifications.open(p9Call);
        await letPageOpen(tester);
      }

      testWidgets('when the pages come, '
          'then P9 shows on its page, beside its chat.', (tester) async {
        await clicksP9(tester);

        pages.complete();
        await letPageSettle(tester);

        expect(
          desktopShows(tester),
          'P9 on Decisions page beside Design pages',
        );
      });

      testWidgets('when "In its own" is written in its box and the pages come, '
          'then P9 stays alone beside its chat.', (tester) async {
        // Its server out of reach, P9 shows as the window has it.
        backend.loseServer(after: const Duration(seconds: 4));
        await clicksP9(tester);

        await tester.enterText(decisionWords, 'In its own');
        backend.reachServer();
        pages.complete();
        await letPageSettle(tester);

        expect(desktopShows(tester), 'P9 beside Design pages');
      });
    },
  );
}
