import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../phone/decision_foot_test.dart'
    show
        p9B,
        p9CheckOf,
        p9CheckView,
        pageWith,
        pickInSheet,
        sheetBox,
        writeInSheet;
import '../phone/page_answers_test.dart' show openP9InItsSheet, startOnPhone;
import '../shell/decision_foot_test.dart' show p8B, pick, pinTo;
import '../shell/page_answers_test.dart' show openP9;
import '../shell/page_margin_test.dart' show webWith;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show writeInDecision;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show startWithPage;
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'decisions_test.dart' show drawDecision;

// A decision's one foot (A418, A424), beside design page 108's small-r3
// foot and desk: a check, an option picked and a long note, in a page's
// sheet and on the decision's own screen on the phone, and in the desktop's
// side panel, with a note pinned to an option, and beside a page; light and
// dark.

/// The long note page 108's A long note draws.
const longNote =
    "Yes, but only once the sheet is up. While it's down, the page takes "
    'the whole screen, and the line that leads to it goes too.';

/// How tall the keyboard rises under a long note, as page 108 draws it.
const keyboard = 298.0;

/// P9 a check to approve, whole in its page's sheet, in [brightness].
Future<void> drawCheckInSheet(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startOnPhone(
    tester,
    pageWith(p9CheckOf(CheckAnswer.approve), view: p9CheckView),
  );
  await openP9InItsSheet(tester);
}

/// P9 whole in its page's sheet, B picked, in [brightness].
Future<void> drawPickInSheet(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startOnPhone(tester, pageWith(PagesPage.p9));
  await openP9InItsSheet(tester);
  await pickInSheet(tester, p9B);
}

/// [drawCheckInSheet], [longNote] written in its box with the keyboard up.
Future<void> drawNoteInSheet(WidgetTester tester, Brightness brightness) async {
  await drawCheckInSheet(tester, brightness);
  await tester.tap(sheetBox);
  await raiseKeyboard(tester, keyboard);
  await writeInSheet(tester, longNote);
  await settle(tester);
}

/// Observações's release, a check to approve, on its own screen, in
/// [brightness].
Future<void> drawCheckOnItsScreen(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(
      decisions: [...PhoneDecisionPage.decisions, DecisionsPage.releaseCheck],
      views: {DecisionsPage.releaseCheck.id: DecisionsPage.releaseCheckView},
    ),
    DecisionsPage.releaseCheck.id,
  );
}

/// P13 on its own screen at its option B's page, in [brightness].
Future<void> drawPickOnItsScreen(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(),
    PhoneDecisionPage.p13.id,
  );
  await swipeToOption(tester, pages: 2);
}

/// [drawCheckOnItsScreen], [longNote] written in its box with the keyboard
/// up.
Future<void> drawNoteOnItsScreen(
  WidgetTester tester,
  Brightness brightness,
) async {
  await drawCheckOnItsScreen(tester, brightness);
  await tester.tap(decisionField);
  await raiseKeyboard(tester, keyboard);
  await tester.enterText(decisionField, longNote);
  await settle(tester);
}

/// Observações's release, a check to approve, in the side panel, in
/// [brightness].
Future<void> drawCheckInPanel(WidgetTester tester, Brightness brightness) =>
    drawDecision(
      tester,
      brightness,
      backend: DecisionsPage.backend(
        decisions: [...DecisionsPage.decisions, DecisionsPage.releaseCheck],
        views: {DecisionsPage.releaseCheck.id: DecisionsPage.releaseCheckView},
      ),
      chat: DecisionsPage.releaseCheck.chat,
      decision: DecisionsPage.releaseCheck.id,
    );

/// P8 in the side panel, in [brightness].
Future<void> drawP8InPanel(WidgetTester tester, Brightness brightness) =>
    drawDecision(
      tester,
      brightness,
      backend: DecisionsPage.backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

/// [drawP8InPanel], B picked.
Future<void> drawPickInPanel(WidgetTester tester, Brightness brightness) async {
  await drawP8InPanel(tester, brightness);
  await pick(tester, p8B);
}

/// [drawCheckInPanel], [longNote] written in its box.
Future<void> drawNoteInPanel(WidgetTester tester, Brightness brightness) async {
  await drawCheckInPanel(tester, brightness);
  await writeInDecision(tester, longNote);
  await settle(tester);
}

/// [drawP8InPanel], a note pinned to B written in its box.
Future<void> drawPinInPanel(WidgetTester tester, Brightness brightness) async {
  await drawP8InPanel(tester, brightness);
  await pinTo(tester, 'B · $p8B');
  await writeInDecision(tester, 'Keep it small, over the list only.');
  await settle(tester);
}

/// P9 in the margin beside its page, B picked, in [brightness].
Future<void> drawPickBesidePage(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(
    tester,
    PagesPage.backend(questions: [PagesPage.p9]),
    webWith(),
    frame: FakeFrame(),
  );
  await openP9(tester);
  await pick(tester, p9B);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given P9 a check to approve whole in its page\'s sheet on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawCheckInSheet(tester, Brightness.light);

      final size = await captureWindow(tester, 'a418/foot-check.sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P9 a check to approve whole in its page\'s sheet on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawCheckInSheet(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a418/foot-check.sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P9 whole in its page\'s sheet on the phone, B picked, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPickInSheet(tester, Brightness.light);

      final size = await captureWindow(tester, 'a418/foot-pick.sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P9 whole in its page\'s sheet on the phone, B picked, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPickInSheet(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a418/foot-pick.sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P9 a check whole in its page\'s sheet on the phone, a long note in its box with the keyboard up, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawNoteInSheet(tester, Brightness.light);

      final size = await captureWindow(tester, 'a418/foot-note.sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P9 a check whole in its page\'s sheet on the phone, a long note in its box with the keyboard up, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawNoteInSheet(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a418/foot-note.sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check to approve, on its own screen on the phone, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawCheckOnItsScreen(tester, Brightness.light);

      final size = await captureWindow(tester, 'a418/foot-check.screen.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check to approve, on its own screen on the phone, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawCheckOnItsScreen(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a418/foot-check.screen.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13 on its own screen on the phone at its option B's page, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPickOnItsScreen(tester, Brightness.light);

      final size = await captureWindow(tester, 'a418/foot-pick.screen.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13 on its own screen on the phone at its option B's page, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPickOnItsScreen(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a418/foot-pick.screen.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release on its own screen on the phone, a long note in its box with the keyboard up, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawNoteOnItsScreen(tester, Brightness.light);

      final size = await captureWindow(tester, 'a418/foot-note.screen.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release on its own screen on the phone, a long note in its box with the keyboard up, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawNoteOnItsScreen(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a418/foot-note.screen.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check to approve, in the desktop's side panel, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawCheckInPanel(tester, Brightness.light);

      final size = await captureWindow(tester, 'a424/foot-check.panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check to approve, in the desktop's side panel, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawCheckInPanel(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a424/foot-check.panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8 in the desktop's side panel, B picked, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawPickInPanel(tester, Brightness.light);

      final size = await captureWindow(tester, 'a424/foot-pick.panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8 in the desktop's side panel, B picked, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawPickInPanel(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a424/foot-pick.panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release in the desktop's side panel, a long note in its box, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawNoteInPanel(tester, Brightness.light);

      final size = await captureWindow(tester, 'a424/foot-note.panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release in the desktop's side panel, a long note in its box, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawNoteInPanel(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a424/foot-note.panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8 in the desktop's side panel, a note pinned to B in its box, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawPinInPanel(tester, Brightness.light);

      final size = await captureWindow(tester, 'a424/foot-pin.panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8 in the desktop's side panel, a note pinned to B in its box, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawPinInPanel(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a424/foot-pin.panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P9 in the margin beside its page, B picked, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawPickBesidePage(tester, Brightness.light);

      final size = await captureWindow(tester, 'a424/foot-pick.page.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P9 in the margin beside its page, B picked, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the desktop's drawing.",
    (tester) async {
      await drawPickBesidePage(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a424/foot-pick.page.dark');

      expect(size, desktopDrawing);
    },
  );
}
