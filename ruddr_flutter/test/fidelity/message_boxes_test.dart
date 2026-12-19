import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';

import '../shell/page_margin_test.dart' show n4Card, twoNotesBackend, webWith;
import '../shell/page_pane_test.dart' show ruleClicked;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/quiet_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// One message box everywhere (A70), each with three lines written, light and
// dark: the chat's composer, a reply on a page's card, a new note, a
// decision's field, the phone's decision's, and a question on a block of
// the state.

/// What each box holds as it's captured: three lines, the last with
/// letters that reach below the line.
const threeLines =
    'A first line of the message\nA second line\nAnd a third, gjpqy';

/// Writes [threeLines] in [field] and lets the box grow to them.
Future<void> writeThree(WidgetTester tester, Finder field) async {
  await tester.enterText(field, threeLines);
  await tester.pump();
  await settle(tester);
}

/// Search open in a desktop window in [brightness], three lines in its
/// composer.
Future<void> drawChat(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, ChatState.search.id);
  await writeThree(
    tester,
    find.descendant(
      of: find.byType(Composer),
      matching: find.byType(EditableText),
    ),
  );
}

/// v1 given the window in [brightness], n4 whole in the margin, three lines
/// in its reply's box.
Future<void> drawReply(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, twoNotesBackend(), webWith());
  await openPageExpanded(tester, shows: const PageNoteShows('n4'));
  await writeThree(
    tester,
    find.descendant(of: n4Card, matching: find.byType(EditableText)),
  );
}

/// The decisions page docked in [brightness], a new note's card on its
/// rule, three lines in its box.
Future<void> drawNewNote(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final web = FakePageWeb();
  await startWithPage(tester, PagesPage.backend(), web);
  await openPageIn(tester);
  web.shown.tell(ruleClicked());
  await letPageSettle(tester);
  await writeThree(tester, inPage(find.byType(EditableText)));
}

/// P8 in the side panel in [brightness], three lines in its box.
Future<void> drawDecision(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
  await writeThree(tester, decisionWords);
}

/// P8 on its own screen on the phone in [brightness], three lines in its
/// box.
Future<void> drawPhoneDecision(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
  await writeThree(tester, find.byType(EditableText).last);
}

/// The state of Round 2 working alone, open in a desktop window in
/// [brightness], S25 unfolded, three lines in its question's box.
Future<void> drawAsk(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showRound2(
    tester,
    QuietPage.backend(chats: QuietPage.alone(QuietPage.chatsAtRest)),
  );
  await openState(tester);
  await tapAndLetEnd(tester, inState(find.text('S25 · Projects and notes')));
  await writeThree(tester, inState(find.byType(EditableText)));
}

void main() {
  readsSemantics();

  testWidgets('Given Search in the light theme, three lines in its composer, '
      'when the window is captured, '
      'then the capture is the size of the desktop drawing.', (tester) async {
    await drawChat(tester, Brightness.light);

    final size = await captureWindow(tester, 'boxes-chat.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search in the dark theme, three lines in its composer, '
      'when the window is captured, '
      'then the capture is the size of the desktop drawing.', (tester) async {
    await drawChat(tester, Brightness.dark);

    final size = await captureWindow(tester, 'boxes-chat.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given n4's card in the light theme, three lines in its box, "
      'when the window is captured, '
      'then the capture is the size of the desktop drawing.', (tester) async {
    await drawReply(tester, Brightness.light);

    final size = await captureWindow(tester, 'boxes-reply.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given n4's card in the dark theme, three lines in its box, "
      'when the window is captured, '
      'then the capture is the size of the desktop drawing.', (tester) async {
    await drawReply(tester, Brightness.dark);

    final size = await captureWindow(tester, 'boxes-reply.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given a new note's card in the light theme, three lines in its box, "
    'when the window is captured, '
    'then the capture is the size of the desktop drawing.',
    (tester) async {
      await drawNewNote(tester, Brightness.light);

      final size = await captureWindow(tester, 'boxes-note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new note's card in the dark theme, three lines in its box, "
    'when the window is captured, '
    'then the capture is the size of the desktop drawing.',
    (tester) async {
      await drawNewNote(tester, Brightness.dark);

      final size = await captureWindow(tester, 'boxes-note.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given P8 in the light theme, three lines in its box, '
      'when the window is captured, '
      'then the capture is the size of the desktop drawing.', (tester) async {
    await drawDecision(tester, Brightness.light);

    final size = await captureWindow(tester, 'boxes-decision.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given P8 in the dark theme, three lines in its box, '
      'when the window is captured, '
      'then the capture is the size of the desktop drawing.', (tester) async {
    await drawDecision(tester, Brightness.dark);

    final size = await captureWindow(tester, 'boxes-decision.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given P8 on the phone in the light theme, three lines in its box, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhoneDecision(tester, Brightness.light);

      final size = await captureWindow(tester, 'boxes-phone-decision.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given P8 on the phone in the dark theme, three lines in its box, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhoneDecision(tester, Brightness.dark);

      final size = await captureWindow(tester, 'boxes-phone-decision.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given S25 in the state of Round 2 working alone, in the light theme, three lines in its box, "
    'when the window is captured, '
    'then the capture is the size of the desktop drawing.',
    (tester) async {
      await drawAsk(tester, Brightness.light);

      final size = await captureWindow(tester, 'boxes-ask.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given S25 in the state of Round 2 working alone, in the dark theme, three lines in its box, "
    'when the window is captured, '
    'then the capture is the size of the desktop drawing.',
    (tester) async {
      await drawAsk(tester, Brightness.dark);

      final size = await captureWindow(tester, 'boxes-ask.dark');

      expect(size, desktopDrawing);
    },
  );
}
