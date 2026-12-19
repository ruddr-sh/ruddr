import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart'
    show DecisionThread;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;

import '../phone/page_note_images_test.dart' show openN4, sendWithClip;
import '../shell/page_note_images_test.dart'
    show
        answeredOnV2,
        lineOf,
        n5Edit,
        n5WaitingWithScreen,
        noteWithScreens,
        p9NotedWithScreen,
        screen,
        sendWithPasted,
        showN4,
        withLine;
import '../shell/page_answers_test.dart' show openP9;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../support/captures.dart';
import '../support/images.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;

// A page's notes holding images (S191): your reply in the answered note's
// thread with a pasted screenshot under its words, docked beside the chat;
// a waiting write's edit box with its screenshot's chip back over its
// words, given the window; your note on P9's question from the page, its
// screenshot under its words in your bubble; and a reply on the phone, its
// screenshot attached with the clip, in the page's sheet.

/// Draws the answered note's thread on v2 in [brightness], your reply in it
/// with the screenshot pasted after its words.
Future<void> drawReply(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    answeredOnV2(),
    FakePageWeb(),
    overrides: [GivenImages(clipboard: screen).override],
  );
  await openPageIn(tester, shows: const PageNoteShows('n1'));
  await sendWithPasted(tester, 'Like this');
  await decodeCaptures(tester);
}

/// Draws n4 given the window in [brightness], its write n5 open in its edit
/// box, its screenshot's chip over its words.
Future<void> drawEdit(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showN4(tester, n5WaitingWithScreen());
  await tester.tap(n5Edit);
  await letPageSettle(tester);
  await decodeCaptures(tester);
}

/// Draws P9 open in the side panel in [brightness], scrolled to your note
/// on its question from the page, waiting, its screenshot under its words
/// in your bubble.
Future<void> drawQuestion(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, p9NotedWithScreen(), webWith());
  await openP9(tester);
  // Its thread, under the question and its options, scrolled to.
  await tester.ensureVisible(
    imageOf(screen, within: find.byType(DecisionThread)),
  );
  await decodeCaptures(tester);
}

/// Draws Design pages in [brightness], your note on the rule carrying two
/// screenshots in its line after the page's card, both under its words
/// (A249).
Future<void> drawLine(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, withLine(lineOf(noteWithScreens)), FakePageWeb());
  await letPageSettle(tester);
  await decodeCaptures(tester);
}

/// Draws n4's thread in the phone's sheet in [brightness], your reply in it
/// with the screenshot the clip attached after its words.
Future<void> drawPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openN4(
    tester,
    marginBackend(),
    picked: YourImage(name: 'search-today.png', bytes: screen),
  );
  await sendWithClip(tester, 'Like this');
  await decodeCaptures(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the answered note's thread on v2 with your reply carrying a screenshot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawReply(tester, Brightness.light);

      expect(await captureWindow(tester, 's191-reply.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given the answered note's thread on v2 with your reply carrying a screenshot, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawReply(tester, Brightness.dark);

      expect(await captureWindow(tester, 's191-reply.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given n5's edit box holding its screenshot's chip, given the window, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawEdit(tester, Brightness.light);

      expect(await captureWindow(tester, 's191-edit.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given n5's edit box holding its screenshot's chip, given the window, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawEdit(tester, Brightness.dark);

      expect(await captureWindow(tester, 's191-edit.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given P9 in the side panel with your note on its question carrying a screenshot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQuestion(tester, Brightness.light);

      expect(
        await captureWindow(tester, 's191-question.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given P9 in the side panel with your note on its question carrying a screenshot, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQuestion(tester, Brightness.dark);

      expect(await captureWindow(tester, 's191-question.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given n4's thread in the phone's sheet with your reply carrying a screenshot, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhone(tester, Brightness.light);

      expect(await captureWindow(tester, 's191-phone.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given n4's thread in the phone's sheet with your reply carrying a screenshot, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhone(tester, Brightness.dark);

      expect(await captureWindow(tester, 's191-phone.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given your note's line carrying two screenshots, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLine(tester, Brightness.light);

      expect(await captureWindow(tester, 'a249-line.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given your note's line carrying two screenshots, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLine(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a249-line.dark'), desktopDrawing);
    },
  );
}
