import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/phone.dart';
import '../support/stops.dart';
import '../support/system.dart';

// The return, after Resume all or after a crash (unbuilt/p1, items 8 to 10),
// as the app draws it before its page: the bar's line while Resume all
// brings the agents back, and a stopped agent's card in its chat, after an
// interruption, an error and an exit, on the desktop and the phone, each in
// both themes. Pause all's sheet, pausing and paused, is pause_all_test's.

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
    'then its card says so and offers Resume and Open its terminal, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showOnDesktop(tester, interruptedFor6Hours());

      final size = await captureWindow(tester, 'stopped-interrupted.light');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (
            says: 'Claude was at capacity for 6 hours',
            offers: 'Resume / Open its terminal',
          ),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent waiting for you after 6 hours of tries at capacity, in the dark theme, '
    'when the window is captured, '
    'then its card says so and offers Resume and Open its terminal, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showOnDesktop(tester, interruptedFor6Hours());

      final size = await captureWindow(tester, 'stopped-interrupted.dark');

      expect(
        (card: cardOf(tester), size: size),
        (
          card: (
            says: 'Claude was at capacity for 6 hours',
            offers: 'Resume / Open its terminal',
          ),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, in the light theme, '
    'when the window is captured, '
    'then its card says Stopped on an error and offers Resume, then Open its terminal, in a capture the size of a desktop drawing.',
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
          card: (
            says: 'Stopped on an error',
            offers: 'Resume / Open its terminal',
          ),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, in the dark theme, '
    'when the window is captured, '
    'then its card says Stopped on an error and offers Resume, then Open its terminal, in a capture the size of a desktop drawing.',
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
          card: (
            says: 'Stopped on an error',
            offers: 'Resume / Open its terminal',
          ),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped as its program exited, in the light theme, '
    'when the window is captured, '
    'then its card says Its program exited and offers Resume alone, in a capture the size of a desktop drawing.',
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
        (
          card: (says: 'Its program exited', offers: 'Resume'),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped as its program exited, in the dark theme, '
    'when the window is captured, '
    'then its card says Its program exited and offers Resume alone, in a capture the size of a desktop drawing.',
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
        (
          card: (says: 'Its program exited', offers: 'Resume'),
          size: desktopDrawing,
        ),
      );
    },
  );

  testWidgets(
    "Given Design pages pushed on the phone, its agent waiting for you after 6 hours of tries at capacity, in the light theme, "
    'when the screen is captured, '
    "then its card says so and offers Resume and Open its terminal, in a capture the size of the phone's drawing.",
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
            offers: 'Resume / Open its terminal',
          ),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    "Given Design pages pushed on the phone, its agent waiting for you after 6 hours of tries at capacity, in the dark theme, "
    'when the screen is captured, '
    "then its card says so and offers Resume and Open its terminal, in a capture the size of the phone's drawing.",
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
            offers: 'Resume / Open its terminal',
          ),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, in the light theme, '
    'when the screen is captured, '
    "then its card says Stopped on an error and offers Open its terminal, in a capture the size of the phone's drawing.",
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
          card: (
            says: 'Stopped on an error',
            offers: 'Resume / Open its terminal',
          ),
          size: phoneDrawing,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, in the dark theme, '
    'when the screen is captured, '
    "then its card says Stopped on an error and offers Open its terminal, in a capture the size of the phone's drawing.",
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
          card: (
            says: 'Stopped on an error',
            offers: 'Resume / Open its terminal',
          ),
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
        (
          card: (says: 'Its program exited', offers: 'Resume'),
          size: phoneDrawing,
        ),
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
        (
          card: (says: 'Its program exited', offers: 'Resume'),
          size: phoneDrawing,
        ),
      );
    },
  );
}
