import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';

import '../phone/demo_root_test.dart' show openOnPairing, tryTheDemo;
import '../phone/feedback_test.dart'
    show readSearchThenHome, tapSendFeedbackInMachine;
import '../shell/feedback_test.dart'
    show openChatOn, openSendFeedback, searchOnOpus, wordsField;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show openMachineSheet;
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/sign_in.dart';
import '../support/system.dart';

// Send feedback as design page 77 v4 draws it (A403; stores/p1 A): the
// form on An agent's answer over the desktop's window (answer-form) and
// risen on the phone (phone-answer), the R's menu with Send feedback in
// Keys' group (send-menu), Machine's sheet's foot (phone-door), and the
// demo's band with Feedback (phone-demo), each in the light theme and the
// dark. Made-up chats, each a still.

/// Search's thread as the page draws it, with Search's agent on Opus 5.5,
/// its server's build in Ruddr 0.319.2.
FakeBackend searchOnItsReply() =>
    FakeBackend(
        chats: [searchOnOpus],
        threads: {ChatState.search.id: ChatState.searchThread},
      )
      ..serverRuns = const ServerChanges(
        build: 'b0319',
        changes: [
          Change(
            file: '20261220-A390.md',
            kind: ChangeKind.added,
            text: 'The demo',
            version: '0.319.2',
          ),
        ],
      );

/// What the page writes in What's wrong with it?.
const wrong = 'Codex was never asked. It made that up.';

/// Draws the window in [brightness], Search open at its foot, Send feedback
/// open over it on Search's reply, [wrong] written.
Future<void> drawForm(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openChatOn(tester, searchOnItsReply(), searchOnOpus);
  await openSendFeedback(tester);
  await tester.enterText(wordsField, wrong);
  await settle(tester);
}

/// Draws the window in [brightness], Search open, the R's menu risen.
Future<void> drawMenu(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await openChatOn(tester, searchOnItsReply(), searchOnOpus);
  await clickAndSettle(tester, theR);
}

/// Draws the phone in [brightness], back on Home after Search's reply
/// showed, Machine's sheet risen.
Future<void> drawMachine(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await readSearchThenHome(tester, searchOnItsReply());
  await openMachineSheet(tester);
  await settle(tester);
}

/// Draws the phone in [brightness], back on Home after Search's reply
/// showed, Send feedback risen from Machine's sheet, [wrong] written, the
/// keyboard down.
Future<void> drawPhoneForm(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await readSearchThenHome(tester, searchOnItsReply());
  await tapSendFeedbackInMachine(tester);
  await tester.enterText(wordsField, wrong);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Send feedback open over Search on its reply, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawForm(tester, Brightness.light);

      expect(await captureWindow(tester, 'a403/form.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Send feedback open over Search on its reply, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawForm(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a403/form.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given the R's menu risen over Search, Send feedback in Keys' group, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMenu(tester, Brightness.light);

      expect(await captureWindow(tester, 'a403/r-menu.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given the R's menu risen over Search, Send feedback in Keys' group, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMenu(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a403/r-menu.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given a paired phone's Machine sheet risen from Home, in the light theme, "
    'when the phone is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await drawMachine(tester, Brightness.light);

      expect(await captureWindow(tester, 'a403/machine.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given a paired phone's Machine sheet risen from Home, in the dark theme, "
    'when the phone is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await drawMachine(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a403/machine.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Send feedback risen on a paired phone on Search's reply, in the light theme, "
    'when the phone is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await drawPhoneForm(tester, Brightness.light);

      expect(
        await captureWindow(tester, 'a403/phone-form.light'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    "Given Send feedback risen on a paired phone on Search's reply, in the dark theme, "
    'when the phone is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await drawPhoneForm(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a403/phone-form.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given the demo's Home, its band with Feedback and Leave, in the light theme, "
    'when the phone is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openOnPairing(tester);
      await tryTheDemo(tester);

      expect(await captureWindow(tester, 'a403/demo.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given the demo's Home, its band with Feedback and Leave, in the dark theme, "
    'when the phone is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openOnPairing(tester);
      await tryTheDemo(tester);

      expect(await captureWindow(tester, 'a403/demo.dark'), phoneDrawing);
    },
  );
}
