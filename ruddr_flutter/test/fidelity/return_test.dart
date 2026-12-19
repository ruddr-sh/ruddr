import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// The return, after Resume all or after a crash (unbuilt/p1, items 8 to 10),
// as the app draws it before its page: the bar's line while Resume all
// brings the agents back, and a stopped agent's card in its chat, after an
// interruption, an error and an exit, on the desktop and the phone, each in
// both themes. Pause all's sheet, pausing and paused, is pause_all_test's.

/// A time on the pages' day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// [paused], every agent held by Pause all, once Resume all brought back
/// [count] of them, coordinators first, as the server resumes them: each
/// back in its own terminal, no longer held.
List<Chat> backFrom(List<Chat> paused, int count) {
  final order = [
    ...paused.where((chat) => chat.coordinator == null),
    ...paused.where((chat) => chat.coordinator != null),
  ];
  final back = {for (final chat in order.take(count)) chat.id};
  return [
    for (final chat in paused)
      back.contains(chat.id)
          ? chat.copyWith(
              agentId: 't${chat.id.value}',
              pausedAt: null,
              inPauseAll: false,
            )
          : chat,
  ];
}

/// Starts the app in a desktop window on every agent paused by Pause all,
/// on a server that brings none back yet, pulls Resume all, and lets the
/// server bring back [count] of them.
Future<void> showResuming(WidgetTester tester, {required int count}) async {
  setDesktopDrawingSize(tester);
  final backend = await showPauseAll(
    tester,
    PauseAllPage.paused,
    backend: LateResumeAll.new,
    frame: FakeFrame(),
  );
  await pullHold(tester, holdButton('Resume all'));
  backend.chats = backFrom(PauseAllPage.paused, count);
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Design pages' thread before its agent stopped: your ask and its word on
/// it.
final designPagesThread = <ThreadItem>[
  YourMessage(id: 'ask', at: at(14, 10), text: 'Draw the Projects view.'),
  AgentMessage(
    id: 'drawn',
    at: at(14, 26),
    text: 'The Projects view is drawn. Capturing it in both themes next.',
  ),
];

/// Design pages' agent, live in t3, stopped at 14:30 for [stop], its
/// screen showing [screen].
Chat designPagesStopped(AgentStop stop, {required String screen}) {
  final chat = ChatState.designPages;
  return Chat(
    id: chat.id,
    name: chat.name,
    project: chat.project,
    projectId: chat.projectId,
    palette: chat.palette,
    folder: chat.folder,
    seed: chat.seed,
    latest: chat.latest,
    latestAt: chat.latestAt,
    agentId: 't3',
    state: AgentState.stopped,
    stop: stop,
    word: 'stopped',
    since: at(14, 30),
    attention: screen,
  );
}

/// Every chat at rest, with Design pages as [designPages], on its thread.
FakeBackend withDesignPages(Chat designPages) => FakeBackend(
  chats: [
    for (final chat in ChatState.atRest)
      chat.id == designPages.id ? designPages : chat,
  ],
  projects: Projects.all,
  threads: {ChatState.designPages.id: designPagesThread},
);

/// Every chat at rest, Design pages' agent live in t3, tried for its 6
/// hours since 8:30 at Claude's capacity, now waiting for you (S146).
FakeBackend interruptedFor6Hours() =>
    withDesignPages(ChatState.designPages.copyWith(agentId: 't3'))..endsShort(
      ChatState.designPages.id,
      Interruption(
        cause: InterruptionCause.capacity,
        since: at(8, 30),
        attempt: 28,
        waitsForYouSince: at(14, 30),
      ),
    );

/// Design pages' screen as its agent stopped on an error.
const errorScreen =
    '⏺ The Projects view is drawn. Capturing it in both themes next.\n'
    '\n'
    '⏺ API Error: 500 Internal server error';

/// Design pages' screen as its program exited, back at the shell.
const exitScreen =
    '⏺ The Projects view is drawn. Capturing it in both themes next.\n'
    '\n'
    'you@desk:~/code/kestrel\$ ';

/// Starts the app on [backend] in a desktop window, with Design pages
/// open.
Future<void> showOnDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
}

/// Starts the app on [backend] on the phone, with Design pages pushed.
Future<void> showOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
}

/// What the stopped agent's card says, and the buttons it offers, in
/// order, each after a slash.
({String? says, String offers}) cardOf(WidgetTester tester) {
  final card = find.byType(AttentionPiece);
  return (
    says: [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: card, matching: find.byType(Text)),
      ))
        ?text.data,
    ].firstOrNull,
    offers: [
      for (final button in tester.widgetList<Button>(
        find.descendant(of: card, matching: find.byType(Button)),
      ))
        button.label,
    ].join(' / '),
  );
}

void main() {
  testWidgets(
    'Given every agent paused by Pause all, Resume all pulled, and 10 of its 16 agents back, in the light theme, '
    'when the window is captured, '
    'then the bar says Resuming · 10 of 16 back, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showResuming(tester, count: 10);

      final size = await captureWindow(tester, 'resuming.light');

      expect(
        (
          says: barSays('Resuming · 10 of 16 back').evaluate().length,
          size: size,
        ),
        (says: 1, size: desktopDrawing),
      );
    },
  );

  testWidgets(
    'Given every agent paused by Pause all, Resume all pulled, and 10 of its 16 agents back, in the dark theme, '
    'when the window is captured, '
    'then the bar says Resuming · 10 of 16 back, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showResuming(tester, count: 10);

      final size = await captureWindow(tester, 'resuming.dark');

      expect(
        (
          says: barSays('Resuming · 10 of 16 back').evaluate().length,
          size: size,
        ),
        (says: 1, size: desktopDrawing),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent waiting for you after 6 hours of tries at capacity, in the light theme, '
    'when the window is captured, '
    'then its card says so and offers Resume and Open screen, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnDesktop(tester, interruptedFor6Hours());

      final size = await captureWindow(tester, 'stopped-interrupted.light');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (
            says: 'Claude was at capacity for 6 hours',
            offers: 'Resume / Open screen',
          ),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent waiting for you after 6 hours of tries at capacity, in the dark theme, '
    'when the window is captured, '
    'then its card says so and offers Resume and Open screen, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnDesktop(tester, interruptedFor6Hours());

      final size = await captureWindow(tester, 'stopped-interrupted.dark');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (
            says: 'Claude was at capacity for 6 hours',
            offers: 'Resume / Open screen',
          ),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, in the light theme, '
    'when the window is captured, '
    'then its card says Stopped on an error and offers Open screen, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.error, screen: errorScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-error.light');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (says: 'Stopped on an error', offers: 'Open screen'),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, in the dark theme, '
    'when the window is captured, '
    'then its card says Stopped on an error and offers Open screen, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.error, screen: errorScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-error.dark');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (says: 'Stopped on an error', offers: 'Open screen'),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped as its program exited, in the light theme, '
    'when the window is captured, '
    'then its card says Its program exited and offers nothing, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.exited, screen: exitScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-exited.light');

      expect(
        (card: cardOf(tester), size: size),
        (card: (says: 'Its program exited', offers: ''), size: desktopDrawing),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped as its program exited, in the dark theme, '
    'when the window is captured, '
    'then its card says Its program exited and offers nothing, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.exited, screen: exitScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-exited.dark');

      expect(
        (card: cardOf(tester), size: size),
        (card: (says: 'Its program exited', offers: ''), size: desktopDrawing),
      );
    },
  );

  testWidgets(
    "Given Design pages pushed on the phone, its agent waiting for you after 6 hours of tries at capacity, in the light theme, "
    'when the screen is captured, '
    "then its card says so and offers Resume and Open screen, in a capture the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnPhone(tester, interruptedFor6Hours());

      final size = await captureWindow(
        tester,
        'stopped-interrupted.phone.light',
      );

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (
            says: 'Claude was at capacity for 6 hours',
            offers: 'Resume / Open screen',
          ),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    "Given Design pages pushed on the phone, its agent waiting for you after 6 hours of tries at capacity, in the dark theme, "
    'when the screen is captured, '
    "then its card says so and offers Resume and Open screen, in a capture the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnPhone(tester, interruptedFor6Hours());

      final size = await captureWindow(
        tester,
        'stopped-interrupted.phone.dark',
      );

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (
            says: 'Claude was at capacity for 6 hours',
            offers: 'Resume / Open screen',
          ),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, in the light theme, '
    'when the screen is captured, '
    "then its card says Stopped on an error and offers Open screen, in a capture the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnPhone(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.error, screen: errorScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-error.phone.light');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (says: 'Stopped on an error', offers: 'Open screen'),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, in the dark theme, '
    'when the screen is captured, '
    "then its card says Stopped on an error and offers Open screen, in a capture the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnPhone(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.error, screen: errorScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-error.phone.dark');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (says: 'Stopped on an error', offers: 'Open screen'),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped as its program exited, in the light theme, '
    'when the screen is captured, '
    "then its card says Its program exited and offers nothing, in a capture the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnPhone(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.exited, screen: exitScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-exited.phone.light');

      expect(
        (card: cardOf(tester), size: size),
        (card: (says: 'Its program exited', offers: ''), size: phoneDrawing),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped as its program exited, in the dark theme, '
    'when the screen is captured, '
    "then its card says Its program exited and offers nothing, in a capture the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnPhone(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.exited, screen: exitScreen),
        ),
      );

      final size = await captureWindow(tester, 'stopped-exited.phone.dark');

      expect(
        (card: cardOf(tester), size: size),
        (card: (says: 'Its program exited', offers: ''), size: phoneDrawing),
      );
    },
  );
}
