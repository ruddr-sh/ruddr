import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/in_background.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import 'app.dart';
import 'held_fixtures.dart';
import 'keys.dart' show findTip;
import 'motion.dart';
import 'routines.dart' show startOnRoutines, startPhoneOnRoutines, textsIn;

// What runs under a chat's agent (A765; design page 150), as the tests find it:
// its lines at its thread's foot, and the list a click on one opens.

/// Starts the app on [backend] in a desktop window the page's size, zoomed as a
/// window's is, at the time the page is drawn, on [chat], or as a window that opens
/// anew with [args].
Future<void> startOnHeld(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
  List<String> args = const [],
}) => startOnRoutines(
  tester,
  backend,
  chat: chat,
  at: HeldPage.drawnAt,
  args: args,
);

/// Starts the app on the phone on [backend], at the page's phone's size, at the
/// time the page is drawn, on [chat].
Future<void> startPhoneOnHeld(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
}) => startPhoneOnRoutines(tester, backend, chat: chat, at: HeldPage.drawnAt);

/// What the open chat's foot reads, text by text: what its agent does now and
/// its time, then the line of each thing that runs beside it.
List<String> footReads(WidgetTester tester) =>
    textsIn(tester, find.byType(LiveLine));

/// What the lines of what runs beside the open chat's turn read, text by text.
List<String> linesRead(WidgetTester tester) =>
    textsIn(tester, find.byType(BackgroundLines));

/// The line at the open chat's foot that reads [words].
Finder lineOf(String words) => find.descendant(
  of: find.byType(BackgroundLines),
  matching: find.text(words),
);

/// The face at the open chat's foot, which its turn has.
final footFace = find.descendant(
  of: find.byType(LiveLine),
  matching: find.byType(Avatar),
);

/// The Stop at the open chat's foot, which its turn has.
final footStop = find.descendant(
  of: find.byType(LiveLine),
  matching: findTip('Stop'),
);

/// The list in the side panel, and in the phone's sheet.
final heldPanel = find.byType(BackgroundShows);
final heldSheet = find.byType(BackgroundSheet);

/// Clicks the line that reads [words], and waits out what it moves.
Future<void> clickLine(WidgetTester tester, String words) async {
  await tester.tap(lineOf(words));
  await letHeld(tester);
}

/// Lets what the backend just told reach the window, and what it moves end: an
/// agent at work moves on, so its motion is waited out rather than settled.
Future<void> letHeld(WidgetTester tester) async {
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}
