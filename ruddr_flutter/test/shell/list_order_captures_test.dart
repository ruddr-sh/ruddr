import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of the rail in its new order (design page 33, chat-list/p1 A to
// p3 A), for the coordinator to hold to the page's drawing: Observações's
// answer for you leads, Design pages and Search at work follow, then the
// rest, Retry fix's command left running in the background named on its
// line, and Home paused last; each row's time its news.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// The page's chats in the new order's parts, none of them open.
FakeBackend inOrder() => FakeBackend(
  chats: [
    ChatState.retryFix.copyWith(
      approvals: const [],
      word: 'done',
      machineAtWork: false,
      running: true,
      command: 'dart test test/integration',
      commandSince: at(14, 19),
      newsAt: at(14, 22),
      forYouAt: at(14, 22),
      seenAt: at(14, 23),
    ),
    ChatState.search.copyWith(
      machineAtWork: true,
      state: AgentState.working,
      newsAt: at(13, 30),
      latestAt: at(14, 30),
    ),
    ChatState.designPages.copyWith(machineAtWork: true, newsAt: at(14, 25)),
    ChatState.observacoes.copyWith(
      latest: 'Done, as you asked.',
      latestAt: at(14, 30),
      newsAt: at(14, 30),
      forYouAt: at(14, 30),
      seenAt: at(14, 0),
    ),
    ChatState.contagens,
    ChatState.triage,
    ChatState.cadernos,
    ChatState.home.copyWith(pausedAt: at(12, 0)),
  ],
  projects: Projects.all,
);

/// Lets the window come to rest but for the avatars that move, which never
/// do.
Future<void> waitOutMotion(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets(
    "Given Observações's answer for you, two chats at work, the rest and Home paused, "
    'and the light theme, '
    'when the desktop shows the rail and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: inOrder(), frame: FakeFrame());
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'list-order.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's answer for you, two chats at work, the rest and Home paused, "
    'and the dark theme, '
    'when the desktop shows the rail and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: inOrder(), frame: FakeFrame());
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'list-order.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's answer for you, two chats at work, the rest and Home paused, "
    'and the light theme, '
    'when the phone shows Home and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: inOrder());
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-list-order.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Observações's answer for you, two chats at work, the rest and Home paused, "
    'and the dark theme, '
    'when the phone shows Home and the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setPhoneDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(tester, backend: inOrder());
      await waitOutMotion(tester);

      final size = await captureWindow(tester, 'phone-list-order.dark');

      expect(size, phoneDrawing);
    },
  );
}
