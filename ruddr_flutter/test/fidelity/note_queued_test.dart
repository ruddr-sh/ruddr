import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../shell/note_queued_test.dart'
    show chatsWith, designPagesArchived, designPagesLive;
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show clickFoot, writeInDecision;
import '../support/page_fixtures.dart';
import 'decisions_test.dart' show drawDecision, scrollPanelToThread;
import '../support/pages.dart';
import 'pages_test.dart'
    show besideMargin, drawPage, firstRule, marginRule, thirdRule;

// A note says it reached its agent (L96), captured for the coordinator's
// gate: a note and your write in it Queued in their card given the window,
// with Design pages live, then waiting for it to be back while it is
// paused; and a note on P8 Queued in its thread in the side panel; light
// and dark.

/// The decisions page going at once, P9 open on it, n1 talked over and
/// given its agent, and n4 and your write in it, n5, sent and not given it
/// yet, Design pages as [designPages].
FakeBackend queuedBackend(Chat designPages) {
  final backend = PagesPage.backend(
    row: PagesPage.atOnce,
    view: PagesPage.v1Waiting,
    questions: [PagesPage.p9],
  );
  backend
    ..chats = chatsWith(designPages)
    ..agentPages = [PagesPage.atOnce];
  return backend;
}

/// Given the window: n4 whole in the margin at the page's first rule, its
/// words and your write in it dimmed over their lines.
Future<void> drawQueued(
  WidgetTester tester,
  Brightness brightness,
  Chat designPages,
) => drawPage(
  tester,
  brightness,
  backend: queuedBackend(designPages),
  shows: const PageNoteShows('n4'),
  notePlaces: {'n4': firstRule, 'n1': thirdRule},
  questionPlaces: {'9': thirdRule},
);

/// Docked in a full-HD window, Threads open beside the page: n4's card
/// folded, saying Queued after its first line, n1's its reply.
Future<void> drawFolded(WidgetTester tester, Brightness brightness) async {
  final web = await drawPage(
    tester,
    brightness,
    backend: queuedBackend(designPagesLive),
    docked: true,
    window: wideWindow,
    stillWidth: besideMargin,
  );
  web.shown
    ..notePlaces['n4'] = marginRule(0)
    ..notePlaces['n1'] = marginRule(2)
    ..questionPlaces['9'] = marginRule(2)
    ..tellPlaces();
  await openThreads(tester);
}

/// P8 in the side panel, its thread in view, a note written and sent on
/// it that Design pages, live, wasn't given yet.
Future<void> drawDecisionQueued(
  WidgetTester tester,
  Brightness brightness,
) async {
  final backend = DecisionsPage.backend()
    ..chats = chatsWith(designPagesLive)
    ..notesHeldFor.add(DecisionsPage.p8.chat);
  await drawDecision(
    tester,
    brightness,
    backend: backend,
    chat: DecisionsPage.p8.chat,
    decision: DecisionsPage.p8.id,
  );
  await writeInDecision(tester, 'Which screen is primary?');
  await clickFoot(tester, 'Send');
  await scrollPanelToThread(tester);
}

void main() {
  testWidgets('Given n4 Queued given the window in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawQueued(tester, Brightness.light, designPagesLive);

    final size = await captureWindow(tester, 'note-queued.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given n4 Queued given the window in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawQueued(tester, Brightness.dark, designPagesLive);

    final size = await captureWindow(tester, 'note-queued.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given n4 Queued till Design pages is back given the window in the '
    'light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQueued(tester, Brightness.light, designPagesArchived);

      final size = await captureWindow(tester, 'note-queued-paused.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given n4 Queued till Design pages is back given the window in the '
    'dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQueued(tester, Brightness.dark, designPagesArchived);

      final size = await captureWindow(tester, 'note-queued-paused.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given n4's folded card Queued docked in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a full-HD window.', (tester) async {
    await drawFolded(tester, Brightness.light);

    final size = await captureWindow(tester, 'note-queued-folded.light');

    expect(size, wideWindow);
  });

  testWidgets("Given n4's folded card Queued docked in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a full-HD window.', (tester) async {
    await drawFolded(tester, Brightness.dark);

    final size = await captureWindow(tester, 'note-queued-folded.dark');

    expect(size, wideWindow);
  });

  testWidgets("Given a note Queued in P8's thread in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecisionQueued(tester, Brightness.light);

    final size = await captureWindow(tester, 'decision-note-queued.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a note Queued in P8's thread in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecisionQueued(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decision-note-queued.dark');

    expect(size, desktopDrawing);
  });
}
