import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/decision_images_test.dart' show screen, writeWithPasted;
import '../shell/message_boxes_test.dart' show askField, showS25;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/phone.dart';
import '../support/quiet_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart' show inState;
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures;

// A decision's own boxes and a block's question box taking images (S192):
// your note on P8 with a pasted screenshot, under your words in its
// thread, docked beside the chat; your question on Round 2's S25 with its
// screenshot under it in the block's thread; and P13's note field on the
// phone, the screenshot its clip attached waiting over your words.

/// Draws P8 in the side panel in [brightness], your note with the
/// screenshot pasted after its words sent, in its thread.
Future<void> drawNote(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showDecision(
    tester,
    DecisionsPage.backend(),
    DecisionsPage.p8.id,
    frame: FakeFrame(),
    overrides: [GivenImages(clipboard: screen).override],
  );
  await writeWithPasted(tester, 'Which screen is primary?');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await deliver(tester);
  await settle(tester);
  // Its thread, under the question and its options, scrolled to.
  await tester.ensureVisible(inThread(imageOf(screen)));
  await settle(tester);
  await decodeCaptures(tester);
}

/// Draws the state of Round 2 working alone in [brightness], S25 unfolded,
/// your question on it with the screenshot pasted after its words sent, in
/// its thread.
Future<void> drawQuestion(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showS25(
    tester,
    QuietPage.backend(chats: QuietPage.alone(QuietPage.chatsAtRest)),
    overrides: [GivenImages(clipboard: screen).override],
  );
  await tester.enterText(askField, 'Why not first?');
  await tester.pump();
  await pasteWithCtrlV(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await deliver(tester);
  await settle(tester);
  await tester.ensureVisible(inState(imageOf(screen)));
  await settle(tester);
  await decodeCaptures(tester);
}

/// Draws P13 on its own screen on the phone in [brightness], Which tab
/// first? in its note field, the screenshot its clip attached waiting over
/// the words.
Future<void> drawPhone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(decisions: PhoneDecisionPage.p13Alone),
    PhoneDecisionPage.p13.id,
    overrides: [
      GivenImages(
        files: [YourImage(name: 'search-today.png', bytes: screen)],
      ).override,
    ],
  );
  await tester.enterText(
    onDecision(find.byType(EditableText)),
    'Which tab first?',
  );
  await tester.pump();
  await tester.tap(onDecision(find.bySemanticsLabel('Attach an image')));
  await tester.pump();
  await settle(tester);
  await decodeCaptures(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P8 in the side panel with your note carrying a screenshot, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNote(tester, Brightness.light);

      expect(await captureWindow(tester, 's192-note.light'), desktopDrawing);
    },
  );

  testWidgets(
    'Given P8 in the side panel with your note carrying a screenshot, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawNote(tester, Brightness.dark);

      expect(await captureWindow(tester, 's192-note.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given S25 of Round 2 working alone, with your question carrying a screenshot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQuestion(tester, Brightness.light);

      expect(
        await captureWindow(tester, 's192-question.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given S25 of Round 2 working alone, with your question carrying a screenshot, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawQuestion(tester, Brightness.dark);

      expect(await captureWindow(tester, 's192-question.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given P13's note field on the phone holding a screenshot the clip attached, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhone(tester, Brightness.light);

      expect(await captureWindow(tester, 's192-phone.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's note field on the phone holding a screenshot the clip attached, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhone(tester, Brightness.dark);

      expect(await captureWindow(tester, 's192-phone.dark'), phoneDrawing);
    },
  );
}
