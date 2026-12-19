import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setSystemBrightness;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'copy_test.dart' show aMouse;
import 'one_card_test.dart' show n1ReplyWords, showN1Whole, showN4Whole;
import 'page_margin_test.dart' show n4Card, twoNotesBackend, webWith;
import 'thread_foot_test.dart'
    show n4Reply, n4TalkedBackend, scrollToFoot, scrollUpFromFoot;

// Captures of A187's one card, for the coordinator to hold beside page 9's
// note card and page 11's thread card (design/pages, design/threads): a
// page's note whole and its agent's reply with its Copy, a card's To the
// latest with its dot, a chat's thread's card whole with a dot before the
// reply you hadn't read, and a decision's reply with its Copy.

void main() {
  readsSemantics();

  testWidgets(
    "Given v1 given the window, its threads beside it, in the light theme, "
    "when n4's card is clicked whole and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, twoNotesBackend(), webWith());
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(n4Card);
      await letPageSettle(tester);
      final size = await captureWindow(tester, 'one-card.page-whole.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given v1 given the window, n1's card clicked whole, in the light theme, "
    "when the pointer rests over its agent's reply and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showN1Whole(tester, twoNotesBackend());
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(n1ReplyWords));
      await settle(tester);
      final size = await captureWindow(tester, 'one-card.page-copy.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given v1 given the window, n4 whole in its card, its talk longer than the card holds, scrolled up from its foot, in the light theme, '
    'when its agent replies and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = n4TalkedBackend();
      await showN4Whole(tester, backend);
      await scrollUpFromFoot(tester, n4Card);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'one-card.page-latest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given v1 given the window, n4 whole in its card, its talk longer than the card holds, scrolled up from its foot, in the dark theme, '
    'when its agent replies and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = n4TalkedBackend();
      await showN4Whole(tester, backend);
      await scrollUpFromFoot(tester, n4Card);

      backend.replyInPageNote(PagesPage.id, 'n4', n4Reply);
      await deliver(tester);
      await settle(tester);
      final size = await captureWindow(tester, 'one-card.page-latest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given Design pages' threads in the panel, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startThreaded(tester, Threaded.backend());

    await goThrough(tester, PanelKind.threads);
    await settle(tester);
    final size = await captureWindow(tester, 'one-card.threads.light');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Design pages, A context with no window read up to 15:14 and its reply at 15:21 unread, in the light theme, '
    "when A context with no window's line is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startThreaded(tester, Threaded.backend());

      await tapThenSettle(tester, lineOf(Threaded.context));
      final size = await captureWindow(tester, 'one-card.thread-whole.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages, A context with no window read up to 15:14 and its reply at 15:21 unread, in the dark theme, '
    "when A context with no window's line is clicked and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startThreaded(tester, Threaded.backend());

      await tapThenSettle(tester, lineOf(Threaded.context));
      final size = await captureWindow(tester, 'one-card.thread-whole.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 at v2 in the side panel, its agent replied in its thread, scrolled to its foot, in the light theme, '
    "when the pointer rests over its agent's reply and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final FakeBackend backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      );
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await scrollToFoot(tester, find.byType(DecisionPane));
      final mouse = await aMouse(tester);

      await mouse.moveTo(
        tester.getCenter(
          inThread(find.textContaining(DecisionsPage.p8Reply.text!)),
        ),
      );
      await settle(tester);
      final size = await captureWindow(tester, 'one-card.decision-copy.light');

      expect(size, desktopDrawing);
    },
  );
}
