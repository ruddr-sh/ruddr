import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of auto resume (A127; agents.md, *Auto resume*), for the
// coordinator to hold to the words and the panel: Design pages at
// capacity, its next try at 14:36, and Search on a lost connection, its
// 2nd try at 14:33, at the page's 14:31; then Design pages past its 6
// hours.

/// A time on the page's day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Every chat at rest, Design pages' agent live in t3, Design pages at
/// capacity and Search on a lost connection.
FakeBackend interrupted() =>
    FakeBackend(
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.designPages.id
                ? chat.copyWith(agentId: 't3')
                : chat,
        ],
        projects: Projects.all,
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: at(14, 10),
              text: 'Draw the Projects view.',
            ),
            AgentMessage(
              id: 'error',
              at: at(14, 30),
              text: 'API Error: Repeated 529 Overloaded errors',
            ),
          ],
        },
      )
      ..endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(14, 30),
          nextTryAt: at(14, 36),
        ),
      )
      ..endsShort(
        ChatState.search.id,
        Interruption(
          cause: InterruptionCause.connection,
          since: at(14, 28),
          attempt: 1,
          nextTryAt: at(14, 33),
        ),
      );

/// Every chat at rest, Design pages' agent live in t3, Design pages and
/// Search stopped at 14:28 by Claude's usage limit, which resets at 15:10,
/// Ruddr having answered both questions then (S182; design page 29, *Stops
/// that share a cause*): Design pages' run ends on the limit's line and
/// Ruddr's line of the answer.
FakeBackend limitAnswered() {
  Interruption answered(DateTime nextTry) => Interruption(
    cause: InterruptionCause.usageLimit,
    since: at(14, 28),
    resetsAt: at(15, 10),
    nextTryAt: nextTry,
    resumesAt: at(15, 10),
    answeredAt: at(14, 28),
  );
  return FakeBackend(
      chats: [
        for (final chat in ChatState.atRest)
          chat.id == ChatState.designPages.id
              ? chat.copyWith(agentId: 't3')
              : chat,
      ],
      projects: Projects.all,
      threads: {
        ChatState.designPages.id: [
          YourMessage(
            id: 'ask',
            at: at(14, 10),
            text: 'Draw the Projects view.',
          ),
          AgentMessage(
            id: 'reply',
            at: at(14, 26),
            text:
                'Running the code view\'s tests again with the fold as '
                'real rows.',
          ),
          ToolCall(
            id: 'call',
            at: at(14, 27),
            name: 'Bash',
            summary: 'Run the code view\'s tests',
          ),
          SubscriptionChange(
            id: 'limit',
            at: at(14, 28),
            ranOut: true,
            subscription: 'Main',
            resetsAt: at(15, 10),
          ),
          Notice(
            id: 'answer:1',
            at: at(14, 28),
            text:
                'Answered for you: Wait here, then continue automatically '
                'when the limit resets',
          ),
        ],
      },
    )
    ..endsShort(ChatState.designPages.id, answered(at(15, 15)))
    ..endsShort(ChatState.search.id, answered(at(15, 16)));
}

/// Starts the app on the desktop on [backend], with Design pages open.
Future<void> showDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
}

void main() {
  testWidgets('Given Design pages at capacity and Search on a lost connection, '
      'in the light theme, '
      'when the window is captured with Design pages open, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, interrupted());

    final size = await captureWindow(tester, 'interrupted-line.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages at capacity and Search on a lost connection, '
      'in the dark theme, '
      'when the window is captured with Design pages open, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDesktop(tester, interrupted());

    final size = await captureWindow(tester, 'interrupted-line.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages at capacity and Search on a lost connection, '
      'in the light theme, '
      "when the bar's count is clicked and the window captured, "
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDesktop(tester, interrupted());

    await tester.tap(
      barSays('2 interrupted · next try 14:33'),
      kind: PointerDeviceKind.mouse,
    );
    await opens(tester);
    final size = await captureWindow(tester, 'interrupted-panel.light');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Design pages and Search stopped by Claude's usage limit, their questions answered for you, in the light theme, "
    'when the window is captured with Design pages open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, limitAnswered());

      final size = await captureWindow(tester, 'limit-answered-line.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages and Search stopped by Claude's usage limit, their questions answered for you, in the light theme, "
    "when the bar's count is clicked and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, limitAnswered());

      await tester.tap(
        barSays('2 interrupted · next try 15:10'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);
      final size = await captureWindow(tester, 'limit-answered-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given Design pages no success in 6 hours, in the light theme, '
      'when the window is captured with Design pages open, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    final backend = interrupted()
      ..endsShort(
        ChatState.designPages.id,
        Interruption(
          cause: InterruptionCause.capacity,
          since: at(8, 30),
          attempt: 28,
          waitsForYouSince: at(14, 30),
        ),
      );
    await showDesktop(tester, backend);

    final size = await captureWindow(tester, 'interrupted-6h.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Design pages at capacity and Search on a lost connection, '
      'on the phone, in the light theme, '
      'when Home is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: interrupted());
    await deliver(tester);
    await tester.pump(motionLimit);

    final size = await captureWindow(tester, 'interrupted-home.phone.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Design pages at capacity and Search on a lost connection, '
      'on the phone, in the light theme, '
      "when the foot's count is tapped and the window captured, "
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: interrupted());
    await deliver(tester);
    await tester.pump(motionLimit);

    await tester.tap(
      find.descendant(
        of: find.byType(MachineFoot),
        matching: find.text('2 interrupted · next try 14:33'),
      ),
    );
    await opens(tester);
    final size = await captureWindow(tester, 'interrupted-panel.phone.light');

    expect(size, phoneDrawing);
  });
}
