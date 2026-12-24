import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../shell/decision_foot_test.dart' show p8B, pick;
import '../shell/files_test.dart' show ctrlClickLine, socketPathRows;
import '../shell/project_code_test.dart' show openCode;
import '../shell/reply_came_back_test.dart' show pressEscape, replyToTheAsk;
import '../support/app.dart' show ctrlEnter;
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/files_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show goThrough, letPageSettle;
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';

// What came back to its box says why under it, wherever it stands (A499):
// in Reply in thread's card, with you in it and left by Escape, in the new
// thread's box at the Threads' foot, in a file's new note and under a
// decision's box on the desktop, over who waits for it.

/// Why each server here refuses.
const archived = 'the chat is archived';

/// Design pages in [brightness], a new thread from your ask refused.
Future<void> showReplyBack(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, Threaded.backend()..threadRefusal = archived);
  await replyToTheAsk(
    tester,
    title: 'The page first',
    words: 'Which come first?',
  );
}

/// Design pages' Threads in [brightness], a new thread from the box at
/// their foot refused.
Future<void> showNewThreadBack(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startThreaded(tester, Threaded.backend()..threadRefusal = archived);
  await goThrough(tester, PanelKind.threads);
  await writeNewThread(tester);
  await ctrlEnter(tester);
  await letPageSettle(tester);
}

/// kestrel's socket_path.dart in [brightness], a note on its line 4
/// refused.
Future<void> showFileNoteBack(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startOnKestrel(
    tester,
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
    )..threadRefusal = archived,
  );
  await openCode(tester);
  await showFiles(tester);
  await openInTree(tester, socketPathRows);
  await ctrlClickLine(
    tester,
    'String hcSocketPath(Map<String, String> environment) {',
  );
  await tester.enterText(newNoteBox, 'Name the session here too.');
  await tester.pump();
  await ctrlEnter(tester);
  await letPageSettle(tester);
}

/// P8 in the side panel in [brightness], its answer B with a note refused.
Future<void> showAnswerBack(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showDecision(
    tester,
    DecisionsPage.backend()..refusals[DecisionsPage.p8.id] = 'P8 is settled',
    DecisionsPage.p8.id,
  );
  await writeInDecision(tester, 'Over the list only.');
  await pick(tester, p8B);
  await clickFoot(tester, 'Answer B');
  await settle(tester);
}

void main() {
  testWidgets(
    'Given Design pages in the light theme, its server refusing what you send, '
    'when a new thread from your ask is sent and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showReplyBack(tester, Brightness.light);

      final size = await captureWindow(tester, 'not-sent-reply.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, its server refusing what you send, '
    'when a new thread from your ask is sent and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showReplyBack(tester, Brightness.dark);

      final size = await captureWindow(tester, 'not-sent-reply.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the light theme, its server refusing what you send, '
    'when a new thread from your ask is sent, Escape pressed and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showReplyBack(tester, Brightness.light);
      await pressEscape(tester);

      final size = await captureWindow(tester, 'not-sent-reply-left.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, its server refusing what you send, '
    'when a new thread from your ask is sent, Escape pressed and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showReplyBack(tester, Brightness.dark);
      await pressEscape(tester);

      final size = await captureWindow(tester, 'not-sent-reply-left.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Threads in the light theme, its server refusing what you send, "
    'when a new thread is sent from the box at their foot and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showNewThreadBack(tester, Brightness.light);

      final size = await captureWindow(tester, 'not-sent-new-thread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Threads in the dark theme, its server refusing what you send, "
    'when a new thread is sent from the box at their foot and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showNewThreadBack(tester, Brightness.dark);

      final size = await captureWindow(tester, 'not-sent-new-thread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's socket_path.dart in the light theme, its server refusing what you send, "
    'when a note on line 4 is sent and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showFileNoteBack(tester, Brightness.light);

      final size = await captureWindow(tester, 'not-sent-file.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's socket_path.dart in the dark theme, its server refusing what you send, "
    'when a note on line 4 is sent and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showFileNoteBack(tester, Brightness.dark);

      final size = await captureWindow(tester, 'not-sent-file.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 in the side panel in the light theme, its server refusing what you send, '
    'when it is answered B with a note and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswerBack(tester, Brightness.light);

      final size = await captureWindow(tester, 'not-sent-decision.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 in the side panel in the dark theme, its server refusing what you send, '
    'when it is answered B with a note and the window captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showAnswerBack(tester, Brightness.dark);

      final size = await captureWindow(tester, 'not-sent-decision.dark');

      expect(size, desktopDrawing);
    },
  );
}
