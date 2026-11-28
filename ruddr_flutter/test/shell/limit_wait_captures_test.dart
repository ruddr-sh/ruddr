import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/system.dart';
import 'limit_wait_test.dart' show at, heldBy, withChat;
import 'team_test.dart' show withMember;

// Captures of a usage limit's wait (A165; the limits page's `#desk` and
// `#wait`), for the coordinator to hold to the page: Search's team and
// Design pages held by Second's 5 hours until 16:00, at the page's 14:31;
// then Design pages with no subscription that has room until Sunday at
// 01:00; then Design pages moved to Second after Main's week, its run
// going on from Ruddr's resume.

/// Second's 5 hours, where a chat runs, which reset at 16:00.
Interruption secondsFiveHours() => Interruption(
  cause: InterruptionCause.usageLimit,
  since: at(14, 20),
  nextTryAt: at(16, 5),
  window: UsageWindowKind.fiveHours,
  waitsFor: LimitWait.itsReset,
  waitsOn: 'Second',
  waitsUntil: at(16, 0),
);

/// No subscription with room, until Sunday at 01:00.
Interruption noRoom() => Interruption(
  cause: InterruptionCause.usageLimit,
  since: at(14, 20),
  nextTryAt: DateTime(2026, 11, 8, 1, 5),
  window: UsageWindowKind.week,
  waitsFor: LimitWait.room,
  waitsUntil: DateTime(2026, 11, 8, 1, 0),
);

/// Design pages' thread up to its limit, on [subscription]'s [window].
List<ThreadItem> limitThread(String subscription, UsageWindowKind window) => [
  YourMessage(id: 'ask', at: at(14, 10), text: 'Draw the Projects view.'),
  AgentMessage(
    id: 'reply',
    at: at(14, 18),
    text: "Running the code view's tests again with the fold as real rows.",
  ),
  ToolCall(
    id: 'call',
    at: at(14, 19),
    name: 'Bash',
    summary: "Run the code view's tests",
  ),
  SubscriptionChange(
    id: 'limit',
    at: at(14, 20),
    ranOut: true,
    subscription: subscription,
    window: window,
    resetsAt: window == UsageWindowKind.week
        ? DateTime(2026, 11, 9, 11, 0)
        : at(16, 0),
  ),
];

/// Search's team and Design pages, each held by [held], hc's words for
/// them error, Design pages' thread up to its limit on [subscription]'s
/// [window].
FakeBackend heldTeam(
  Interruption Function() held, {
  required String subscription,
  required UsageWindowKind window,
}) {
  var chats = withChat(
    TeamState.atRest,
    heldBy(
      TeamState.search.copyWith(state: AgentState.idle),
      held(),
      word: 'error',
    ),
  );
  // Each of Search's members on Claude, as the page's team runs.
  for (final member in [
    TeamState.prototyper,
    TeamState.member(
      id: 22,
      name: 'implementer',
      of: ChatState.search,
      kind: AgentKind.claude,
      seed: 'aamy',
      agentId: 't13',
    ),
    TeamState.member(
      id: 23,
      name: 'reviewer',
      of: ChatState.search,
      kind: AgentKind.claude,
      seed: 'aakn',
      agentId: 't12',
    ),
  ]) {
    chats = withMember(chats, heldBy(member, held(), word: 'error'));
  }
  chats = withChat(
    chats,
    heldBy(
      ChatState.designPages.copyWith(agentId: 't3'),
      held(),
      word: 'error',
    ),
  );
  return FakeBackend(
    chats: chats,
    projects: Projects.all,
    threads: {ChatState.designPages.id: limitThread(subscription, window)},
  );
}

/// Starts the app on the desktop on [backend], with [chat] open.
Future<void> showDesktop(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await deliver(tester);
  await showChat(tester, chat);
}

void main() {
  testWidgets(
    "Given Search's team and Design pages held by Second's 5 hours until 16:00, in the light theme, "
    'when the window is captured with Design pages open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        heldTeam(
          secondsFiveHours,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
        ),
        ChatState.designPages.id,
      );

      final size = await captureWindow(tester, 'limit-wait-chat.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's team and Design pages held by Second's 5 hours until 16:00, in the light theme, "
    "when Search's strip opens and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        heldTeam(
          secondsFiveHours,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
        ),
        TeamState.search.id,
      );

      await tester.tap(find.byType(TeamButton));
      await settle(tester);
      final size = await captureWindow(tester, 'limit-wait-team.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's team and Design pages held by Second's 5 hours until 16:00, in the light theme, "
    "when the bar's count is clicked and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        heldTeam(
          secondsFiveHours,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
        ),
        ChatState.designPages.id,
      );

      await tester.tap(
        barSays('5 interrupted · next try 16:00'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);
      final size = await captureWindow(tester, 'limit-wait-panel.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's team and Design pages held by Second's 5 hours until 16:00, in the dark theme, "
    "when the bar's count is clicked and the window captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesktop(
        tester,
        heldTeam(
          secondsFiveHours,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
        ),
        ChatState.designPages.id,
      );

      await tester.tap(
        barSays('5 interrupted · next try 16:00'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);
      final size = await captureWindow(tester, 'limit-wait-panel.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's team and Design pages with no subscription that has room until Sunday at 01:00, in the light theme, "
    'when the window is captured with Design pages open, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(
        tester,
        heldTeam(noRoom, subscription: 'Main', window: UsageWindowKind.week),
        ChatState.designPages.id,
      );

      final size = await captureWindow(tester, 'limit-room-chat.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages moved to Second after Main's week ran out, its run going on from Ruddr's resume, in the light theme, "
    'when the window is captured with Design pages open and its run opened, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = FakeBackend(
        chats: withChat(
          ChatState.atRest,
          ChatState.designPages.copyWith(
            agentId: 't3',
            state: AgentState.idle,
            running: false,
          ),
        ),
        projects: Projects.all,
        threads: {
          ChatState.designPages.id: [
            ...limitThread('Main', UsageWindowKind.week),
            SubscriptionChange(
              id: 'switch:1',
              at: at(14, 21),
              ranOut: false,
              subscription: 'Second',
              runsOn: const RunsOn('Opus', 'high'),
            ),
            Notice(
              id: 'resume',
              at: at(14, 21),
              text: 'Continue where you stopped.',
              resume: true,
            ),
            ToolCall(
              id: 'again',
              at: at(14, 22),
              name: 'Bash',
              summary: "Run the code view's tests again",
            ),
          ],
        },
      );
      await showDesktop(tester, backend, ChatState.designPages.id);

      await tester.tap(find.text("Run the code view's tests again"));
      await settle(tester);
      final size = await captureWindow(tester, 'limit-moved-chat.light');

      expect(size, desktopDrawing);
    },
  );
}
