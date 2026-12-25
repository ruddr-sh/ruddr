import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/ask_once.dart' show question;
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart' show ChatState, MadeUp;
import '../support/motion.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/tide_routines.dart';

// A window with no chat open, and Delete's question over the routines that
// go with a chat (L620), captured light and dark, for the coordinator to
// hold to how the empty views and the question are drawn.

/// The made-up projects' window once Ship 2.1, the chat open, is deleted.
Future<void> showDeletedOpen(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    FakeBackend(chats: MadeUp.chats),
    chat: MadeUp.ship.id,
    at: ChatState.drawnAt,
  );
  await chooseInChatMenu(tester, 'Delete…');
  await tester.tap(inDeleteSheet(find.text('Delete')));
  await settle(tester);
}

/// A window with no chat at all.
Future<void> showNoChat(WidgetTester tester) =>
    showAgentsPage(tester, FakeBackend(), at: ChatState.drawnAt);

/// Ship 2.1 open with its routine, Tide report, and Delete's question over
/// the window.
Future<void> showDeleteAsked(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.report]),
    chat: MadeUp.ship.id,
    at: ChatState.drawnAt,
  );
  await chooseInChatMenu(tester, 'Delete…');
}

/// Ship 2.1 a coordinator, two routines in its team, and Delete's question
/// over the window.
Future<void> showTeamDeleteAsked(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    FakeBackend(
      chats: [
        MadeUp.mapTiles,
        MadeUp.docsPass,
        TideRoutines.coordinating,
        TideRoutines.tester,
      ],
      routines: [TideRoutines.report, TideRoutines.buoys],
    ),
    chat: MadeUp.ship.id,
    at: ChatState.drawnAt,
  );
  await chooseInChatMenu(tester, 'Delete…');
}

/// Ship 2.1 open on the phone with its routine, Tide report, and Delete's
/// question at the screen's centre.
Future<void> showPhoneDeleteAsked(WidgetTester tester) async {
  await showAgentsPageOnPhone(
    tester,
    FakeBackend(chats: MadeUp.chats, routines: [TideRoutines.report]),
    chat: MadeUp.ship.id,
    at: ChatState.drawnAt,
  );
  await chooseInChatMenu(tester, 'Delete…');
}

void main() {
  readsSemantics();

  testWidgets('Given the open chat deleted, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDeletedOpen(tester);

    final size = await captureWindow(tester, 'no-chat-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the open chat deleted, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDeletedOpen(tester);

    final size = await captureWindow(tester, 'no-chat-open.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given no chat at all, in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showNoChat(tester);

    final size = await captureWindow(tester, 'no-chat-at-all.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given no chat at all, in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showNoChat(tester);

    final size = await captureWindow(tester, 'no-chat-at-all.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Delete asking of a chat with a routine, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDeleteAsked(tester);

      final size = await captureWindow(tester, 'delete-routine.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Delete asking of a chat with a routine, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDeleteAsked(tester);

      final size = await captureWindow(tester, 'delete-routine.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Delete asking of a coordinator, two routines in its team, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showTeamDeleteAsked(tester);

      final size = await captureWindow(tester, 'delete-routines-team.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Delete asking of a coordinator, two routines in its team, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showTeamDeleteAsked(tester);

      final size = await captureWindow(tester, 'delete-routines-team.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Delete asking on the phone of a chat with a routine, in the light theme, '
    'when the screen is captured, '
    "then the question shows, and the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDeleteAsked(tester);

      final size = await captureWindow(tester, 'delete-routine-phone.light');

      expect(question, findsOneWidget);
      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Delete asking on the phone of a chat with a routine, in the dark theme, '
    'when the screen is captured, '
    "then the question shows, and the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDeleteAsked(tester);

      final size = await captureWindow(tester, 'delete-routine-phone.dark');

      expect(question, findsOneWidget);
      expect(size, phoneDrawing);
    },
  );
}
