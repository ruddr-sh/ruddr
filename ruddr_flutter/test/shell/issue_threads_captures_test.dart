import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueBox;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;

import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue;
import '../support/system.dart';
import '../support/issue_threads.dart';
import '../support/motion.dart';
import '../support/pages.dart' show wideWindow;
import '../support/selection.dart' show dragOver;

// Your threads on an issue opened captured (A429; design page 106's
// `#issue`, its states `select`, `talk`, `reply` and `draft`), harbor's
// #6150 at the page's 1280 × 800, light and dark, for the coordinator to
// hold to the page: with no chat on it, words selected in quayside's
// comment, the bar beside them, and your reply written in its box; with
// Release notes on it, a thread on those words open in the margin, its
// answer in it, and the box on Note under its draft of your reply. Its `a`
// is issue_view_captures_test's. With its thread open, in a wide window too
// (L612). And what no page draws (A701): the line of a note sent at a glance,
// and the box folded over your words by Cancel.

/// Release notes' draft of your reply to #6150, waiting.
final releaseNotesDraft = IssueReply(
  words: 'Thanks! A shorter berth path is on its way in the next release.',
  at: HarborIssues.drawnAt,
  byChat: HarborAsk.releaseNotes.id,
);

/// Opens #6150 on [backend], selects socket path is too long in quayside's
/// comment and lets go.
Future<void> selectWords(WidgetTester tester, FakeBackend backend) async {
  await openLocalDatabase(tester, backend);
  await dragOver(tester, commentText, 'socket path is too long');
  await settle(tester);
}

/// Opens #6150 on [backend], notes socket path is too long, and has Release
/// notes answer it, its thread open, in a window of size [window].
Future<void> talkOnWords(
  WidgetTester tester,
  FakeBackend backend, {
  Size window = desktopDrawing,
}) async {
  await openLocalDatabase(tester, backend, window: window);
  await noteOnWords(tester, 'socket path is too long');
  await sendInMargin(tester, 'Which berth hits it?');
  backend.replyInPageNote(
    FakeBackend.issuePageOf(number),
    'n1',
    'The one under a long user name: its socket path runs past what Windows takes.',
  );
  await settle(tester);
}

/// Opens #6150 on [backend], Release notes' draft waiting, the box on Note
/// with your words in it.
Future<void> noteUnderDraft(WidgetTester tester, FakeBackend backend) async {
  backend.tellIssue(
    MadeUp.harbor.id,
    HarborIssues.localDatabaseGlance
        .answeredBy(HarborAsk.releaseNotes.id)
        .replied(releaseNotesDraft),
  );
  await openLocalDatabase(tester, backend);
  await turnBoxTo(tester, BoxSwitch.noteLabel);
  await writeInBox(tester, 'Say the fix needs a test of its own.');
  await settle(tester);
}

void main() {
  testWidgets(
    "Given harbor's #6150 opened, no chat on it, and the light theme, "
    "when socket path is too long is selected in quayside's comment and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await selectWords(tester, backendOn());

      final size = await captureWindow(tester, 'issue-select');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given harbor's #6150 opened, no chat on it, and the dark theme, "
      "when socket path is too long is selected in quayside's comment and the window is captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await selectWords(tester, backendOn());

    final size = await captureWindow(tester, 'issue-select.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's #6150 opened, Release notes on it, and the light theme, "
    'when a note on socket path is too long is sent, Release notes answers it and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await talkOnWords(tester, backendOn(chat: HarborAsk.releaseNotes.id));

      final size = await captureWindow(tester, 'issue-talk');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened, Release notes on it, and the dark theme, "
    'when a note on socket path is too long is sent, Release notes answers it and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await talkOnWords(tester, backendOn(chat: HarborAsk.releaseNotes.id));

      final size = await captureWindow(tester, 'issue-talk.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in a window 1920 wide, Release notes on it, and the light theme, "
    'when a note on socket path is too long is sent, Release notes answers it and the window is captured, '
    'then the capture is as wide as that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await talkOnWords(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        window: wideWindow,
      );

      final size = await captureWindow(tester, 'issue-talk-wide');

      expect(size, wideWindow);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in a window 1920 wide, Release notes on it, and the dark theme, "
    'when a note on socket path is too long is sent, Release notes answers it and the window is captured, '
    'then the capture is as wide as that window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await talkOnWords(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        window: wideWindow,
      );

      final size = await captureWindow(tester, 'issue-talk-wide.dark');

      expect(size, wideWindow);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened, no chat on it, and the light theme, "
    'when your reply is written in its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLocalDatabase(tester, backendOn());
      await writeInBox(tester, 'Thanks! A shorter path fixes it here.');

      final size = await captureWindow(tester, 'issue-reply');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given harbor's #6150 opened, no chat on it, and the dark theme, "
      'when your reply is written in its box and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openLocalDatabase(tester, backendOn());
    await writeInBox(tester, 'Thanks! A shorter path fixes it here.');

    final size = await captureWindow(tester, 'issue-reply.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given harbor's #6150 opened, Release notes' draft of your reply waiting, and the light theme, "
    'when its box is turned to Note, your words written and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await noteUnderDraft(tester, backendOn());

      final size = await captureWindow(tester, 'issue-draft-note');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened, Release notes' draft of your reply waiting, and the dark theme, "
    'when its box is turned to Note, your words written and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await noteUnderDraft(tester, backendOn());

      final size = await captureWindow(tester, 'issue-draft-note.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance, Release notes on it, and the light theme, "
    'when a note is sent from its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await glanceLocalDatabase(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
      );
      await sendNoteInGlance(tester, 'Say the fix needs a test of its own.');

      final size = await captureWindow(tester, 'issue-glance-noted');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance, Release notes on it, and the dark theme, "
    'when a note is sent from its box and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await glanceLocalDatabase(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
      );
      await sendNoteInGlance(tester, 'Say the fix needs a test of its own.');

      final size = await captureWindow(tester, 'issue-glance-noted.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened, no chat on it, and the light theme, "
    'when your reply is written in its box, Cancel clicked and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openLocalDatabase(tester, backendOn());
      await writeInBox(tester, 'Thanks! A shorter path fixes it here.');
      await tester.tap(inIssue(find.text(IssueBox.cancelLabel)));
      await settle(tester);

      final size = await captureWindow(tester, 'issue-cancelled');

      expect(size, desktopDrawing);
    },
  );
}
