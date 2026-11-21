import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:xterm/xterm.dart' show TerminalThemes;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/terminal.dart';

/// The screen view, where the agent's live terminal shows.
Finder get screenView => find.byType(ScreenView);

/// Starts the app on [backend] in a desktop window the size of a drawing,
/// opens Retry fix, and taps Open screen on its Allow?'s card, letting its
/// screen come in.
Future<void> openRetryFixScreen(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setWindowSize(tester, desktopDrawing);
  final start = clock.now();
  await pumpApp(
    tester,
    backend: backend,
    clock: Clock(() => FailedState.drawnAt.add(clock.now().difference(start))),
  );
  openChat(tester, ChatState.retryFix.id);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(find.text('Open screen'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Starts the app on [backend] in a desktop window the size of a drawing,
/// and opens [chat], its thread in place.
Future<void> openChatOf(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setWindowSize(tester, desktopDrawing);
  await pumpApp(tester, backend: backend);
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Presses Ctrl+` and lets what it opens come in.
Future<void> pressCtrlBackquote(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Lets what the terminal's watch brings come, and the frame that draws it.
Future<void> letItDraw(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets("Given Retry fix's screen open, "
      'when its agent prints a line on its terminal, '
      'then its terminal shows the line under its screen.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    backend.printOnTerminal(
      ChatState.retryFix.id,
      '\r\n⏺ The retry fix is pushed.',
    );
    await letItDraw(tester);

    expect(
      terminalText(tester, screenView),
      '${FailedState.screen}\n⏺ The retry fix is pushed.',
    );
  });

  testWidgets(
    "Given Retry fix's screen open, its terminal 100 by 30, "
    'when its agent prints a block in red, one in its own orange and a space on blue on its 30th row, '
    "then its terminal draws the terminal's red, that orange and the terminal's blue there.",
    (tester) async {
      final backend =
          FakeBackend(
              chats: FailedState.atRest(FailedState.blocked),
              threads: {ChatState.retryFix.id: FailedState.thread},
            )
            ..terminalSizes[ChatState.retryFix.id] = (100, 30)
            ..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);

      backend.printOnTerminal(
        ChatState.retryFix.id,
        '\x1b[30;1H\x1b[31m█\x1b[38;2;215;119;87m█\x1b[0m\x1b[44m \x1b[0m',
      );
      await letItDraw(tester);
      final painted = await paintWindow(tester);

      expect(
        (
          red: painted.at(
            terminalCell(tester, screenView, line: 29, column: 0),
          ),
          orange: painted.at(
            terminalCell(tester, screenView, line: 29, column: 1),
          ),
          blue: painted.at(
            terminalCell(tester, screenView, line: 29, column: 2),
          ),
        ),
        (
          red: TerminalThemes.defaultTheme.red,
          orange: const Color(0xFFD77757),
          blue: TerminalThemes.defaultTheme.blue,
        ),
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open, "
    'when its agent prints a line on its terminal, '
    'then once the line is drawn the server hears how much of the output was.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);

      backend.printOnTerminal(ChatState.retryFix.id, '\r\n⏺ Pushed.');
      await letItDraw(tester);

      expect(
        backend.terminalDrawn[ChatState.retryFix.id],
        utf8.encode(FailedState.screen.replaceAll('\n', '\r\n')).length +
            utf8.encode('\r\n⏺ Pushed.').length,
      );
    },
  );

  testWidgets("Given Retry fix's screen open, showing ready, "
      'when its agent prints a colour with its values missing, followed by " after", '
      'then its terminal shows ready after.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = 'ready';
    await openRetryFixScreen(tester, backend);

    backend.printOnTerminal(ChatState.retryFix.id, '\x1b[38m after');
    await letItDraw(tester);

    expect(terminalText(tester, screenView), 'ready after');
  });

  testWidgets(
    "Given Retry fix's screen open, showing ready, "
    'when its agent prints a colour with its values missing, followed by " after", '
    'then the server hears that all of its output was drawn.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = 'ready';
      await openRetryFixScreen(tester, backend);

      backend.printOnTerminal(ChatState.retryFix.id, '\x1b[38m after');
      await letItDraw(tester);

      expect(
        backend.terminalDrawn[ChatState.retryFix.id],
        utf8.encode('ready').length + utf8.encode('\x1b[38m after').length,
      );
    },
  );

  testWidgets("Given Retry fix's screen open, "
      "when its terminal's watch drops and the backend watches it again, "
      'then it shows the screen painted afresh, once.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    backend.dropTerminal(ChatState.retryFix.id);
    await letItDraw(tester);

    expect(terminalText(tester, screenView), FailedState.screen);
  });

  testWidgets(
    "Given Retry fix's screen open, a line printed on it after its screen and drawn, "
    "when its terminal's watch drops and the backend watches it again, "
    "then the server hears how much of the new watch's output was drawn, from its start.",
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);
      backend.printOnTerminal(ChatState.retryFix.id, '\r\n⏺ Pushed.');
      await letItDraw(tester);

      backend.dropTerminal(ChatState.retryFix.id);
      await letItDraw(tester);

      expect(
        backend.terminalDrawn[ChatState.retryFix.id],
        utf8.encode(FailedState.screen.replaceAll('\n', '\r\n')).length,
      );
    },
  );

  testWidgets("Given Retry fix's screen open, "
      "when its terminal's program ends, "
      'then it keeps showing the screen, and is watched no more.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    backend.endTerminal(ChatState.retryFix.id);
    await letItDraw(tester);

    expect(
      (
        watching: backend.watchingTerminal[ChatState.retryFix.id],
        shows: terminalText(tester, screenView),
      ),
      (watching: 0, shows: FailedState.screen),
    );
  });

  testWidgets("Given Retry fix's screen open, "
      'when its terminal is resized to 140 by 40, '
      'then its terminal is drawn at 140 by 40.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openRetryFixScreen(tester, backend);

    backend.resizeTerminal(ChatState.retryFix.id, 140, 40);
    await letItDraw(tester);

    expect(terminalSize(tester, screenView), (cols: 140, rows: 40));
  });

  group(
    "Given Retry fix's terminal 220 columns wide, wider than its screen's room in the window, a red block at the end of its first line,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
                chats: FailedState.atRest(FailedState.blocked),
                threads: {ChatState.retryFix.id: FailedState.thread},
              )
              ..terminalSizes[ChatState.retryFix.id] = (220, 30)
              ..screens[ChatState.retryFix.id] =
                  'The retry fix is in.${' ' * 199}\x1b[31m█\x1b[0m';
      });

      testWidgets('when its screen opens, '
          'then it shows from its left edge, its last column out of sight.', (
        tester,
      ) async {
        await openRetryFixScreen(tester, backend);

        final shows = terminalShows(tester, screenView);
        expect(
          (
            first: shows.contains(
              terminalCell(tester, screenView, line: 0, column: 0),
            ),
            last: shows.contains(
              terminalCell(tester, screenView, line: 0, column: 219),
            ),
          ),
          (first: true, last: false),
        );
      });

      testWidgets('when you turn the wheel with Shift held over it, '
          'then its last column comes into sight, its red block drawn.', (
        tester,
      ) async {
        await openRetryFixScreen(tester, backend);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        final mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(
          mouse.hover(terminalShows(tester, screenView).center),
        );
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 4000)));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await settle(tester);
        final last = terminalCell(tester, screenView, line: 0, column: 219);
        final painted = await paintWindow(tester);

        expect(
          (
            inSight: terminalShows(tester, screenView).contains(last),
            // Out of sight, it isn't drawn in the window to read.
            drawn: terminalShows(tester, screenView).contains(last)
                ? painted.at(last)
                : null,
          ),
          (inSight: true, drawn: TerminalThemes.defaultTheme.red),
        );
      });

      testWidgets("when you scroll sideways on a trackpad over it, "
          'then its last column comes into sight, its red block drawn.', (
        tester,
      ) async {
        await openRetryFixScreen(tester, backend);

        final trackpad = await tester.createGesture(
          kind: PointerDeviceKind.trackpad,
        );
        final over = terminalShows(tester, screenView).center;
        await trackpad.panZoomStart(over);
        await trackpad.panZoomUpdate(over, pan: const Offset(-4000, 0));
        await trackpad.panZoomEnd();
        await settle(tester);
        final last = terminalCell(tester, screenView, line: 0, column: 219);
        final painted = await paintWindow(tester);

        expect(
          (
            inSight: terminalShows(tester, screenView).contains(last),
            // Out of sight, it isn't drawn in the window to read.
            drawn: terminalShows(tester, screenView).contains(last)
                ? painted.at(last)
                : null,
          ),
          (inSight: true, drawn: TerminalThemes.defaultTheme.red),
        );
      });
    },
  );

  testWidgets('Given Retry fix open, its agent in t7, '
      'when you choose Terminal in its ⋯, '
      'then its live terminal shows in place of its thread.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openChatOf(tester, backend, ChatState.retryFix.id);

    await chooseInChatMenu(tester, 'Terminal');
    await letItDraw(tester);

    expect(find.byType(ThreadView), findsNothing);
    expect(terminalText(tester, screenView), FailedState.screen);
  });

  testWidgets('Given Search open, its agent with no terminal, '
      'when you open its ⋯, '
      'then it offers no Terminal.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openChatOf(tester, backend, ChatState.search.id);

    await tester.tap(headerMenu);
    await settle(tester);

    expect(chatMenu, findsOneWidget);
    expect(menuItem('Terminal'), findsNothing);
  });

  testWidgets(
    "Given Retry fix open, its agent's program exited, its terminal's id t7 kept, "
    'when you open its ⋯, '
    'then it offers no Terminal.',
    (tester) async {
      final backend = FakeBackend(
        chats: [FailedState.blocked.copyWith(stop: AgentStop.exited)],
      );
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await tester.tap(headerMenu);
      await settle(tester);

      expect(chatMenu, findsOneWidget);
      expect(menuItem('Terminal'), findsNothing);
    },
  );

  testWidgets("Given Retry fix open and paused, its terminal's id t7 kept, "
      'when you open its ⋯, '
      'then it offers no Terminal.', (tester) async {
    final backend = FakeBackend(
      chats: [FailedState.blocked.copyWith(pausedAt: FailedState.drawnAt)],
    );
    await openChatOf(tester, backend, ChatState.retryFix.id);

    await tester.tap(headerMenu);
    await settle(tester);

    expect(chatMenu, findsOneWidget);
    expect(menuItem('Terminal'), findsNothing);
  });

  testWidgets('Given Retry fix open, its agent in t7, '
      'when you press Ctrl+`, '
      'then its live terminal shows in place of its thread.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openChatOf(tester, backend, ChatState.retryFix.id);

    await pressCtrlBackquote(tester);
    await letItDraw(tester);

    expect(find.byType(ThreadView), findsNothing);
    expect(terminalText(tester, screenView), FailedState.screen);
  });

  testWidgets('Given Search open, its agent with no terminal, '
      'when you press Ctrl+`, '
      'then its thread stays.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openChatOf(tester, backend, ChatState.search.id);

    await pressCtrlBackquote(tester);

    expect(screenView, findsNothing);
    expect(find.byType(ThreadView), findsOneWidget);
  });

  testWidgets(
    "Given Retry fix open, its agent's program exited, its terminal's id t7 kept, "
    'when you press Ctrl+`, '
    'then its thread stays.',
    (tester) async {
      final backend = FakeBackend(
        chats: [FailedState.blocked.copyWith(stop: AgentStop.exited)],
      );
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressCtrlBackquote(tester);

      expect(screenView, findsNothing);
      expect(find.byType(ThreadView), findsOneWidget);
    },
  );
}
