import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/decision_card_test.dart' show showPhoneChatOn;
import '../shell/from_agents_captures_test.dart'
    show clickLine, openOnDesktop, openOnPhone;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

void main() {
  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'quiet-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'quiet-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'quiet-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'quiet-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the agent\'s words open in Search\'s run of a turn you didn\'t start, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);
      await clickLine(tester, QuietState.wordsLine);

      final size = await captureWindow(tester, 'quiet-words.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the agent\'s words open in Search\'s run of a turn you didn\'t start, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);
      await clickLine(tester, QuietState.wordsLine);

      final size = await captureWindow(tester, 'quiet-words.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'phone-quiet-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start resting on the agent\'s words on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );

      final size = await captureWindow(tester, 'phone-quiet-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open on the phone, in the light theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'phone-quiet-run.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Search\'s run of a turn you didn\'t start open on the phone, in the dark theme, '
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.searchThread,
      );
      await clickLine(tester, QuietState.lastWordsLine);

      final size = await captureWindow(tester, 'phone-quiet-run.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages' run open across the prototyper's mail, your note on P8 typed in after the coordinator's words, and its reply with its words, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openDesignPagesOnDesktop(
        tester,
        DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesNoteTurnThread,
          },
        ),
      );
      await clickLine(tester, DecisionsPage.repliedWords);

      final size = await captureWindow(tester, 'quiet-note-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' run open across the prototyper's mail, your note on P8 typed in after the coordinator's words, and its reply with its words, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openDesignPagesOnDesktop(
        tester,
        DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesNoteTurnThread,
          },
        ),
      );
      await clickLine(tester, DecisionsPage.repliedWords);

      final size = await captureWindow(tester, 'quiet-note-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' run open across the prototyper's mail, your note on P8 typed in after the coordinator's words, and its reply with its words, on the phone, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesNoteTurnThread,
          },
        ),
        DecisionsPage.designPages.id,
      );
      await clickLine(tester, DecisionsPage.repliedWords);

      final size = await captureWindow(tester, 'phone-quiet-note-run.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages' run open across the prototyper's mail, your note on P8 typed in after the coordinator's words, and its reply with its words, on the phone, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesNoteTurnThread,
          },
        ),
        DecisionsPage.designPages.id,
      );
      await clickLine(tester, DecisionsPage.repliedWords);

      final size = await captureWindow(tester, 'phone-quiet-note-run.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's words as the job it left running in your turn ended, after the job's run, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.jobThread,
      );

      final size = await captureWindow(tester, 'quiet-job-answers.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's words as the job it left running in your turn ended, after the job's run, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnDesktop(
        tester,
        chats: ChatState.chats,
        thread: QuietState.jobThread,
      );

      final size = await captureWindow(tester, 'quiet-job-answers.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's words as the job it left running in your turn ended, after the job's run, on the phone, in the light theme, "
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.jobThread,
      );

      final size = await captureWindow(tester, 'phone-quiet-job-answers.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Search's words as the job it left running in your turn ended, after the job's run, on the phone, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of the phone\'s drawing.',
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await openOnPhone(
        tester,
        chats: ChatState.chats,
        thread: QuietState.jobThread,
      );

      final size = await captureWindow(tester, 'phone-quiet-job-answers.dark');

      expect(size, phoneDrawing);
    },
  );
}

/// Starts the app as a desktop drawing in its window's frame on [backend],
/// at the decisions page's time, and shows Design pages' thread, its cards
/// with their decisions.
Future<void> openDesignPagesOnDesktop(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await readDecisions(tester);
  await showChat(tester, DecisionsPage.designPages.id);
  await settle(tester);
}
