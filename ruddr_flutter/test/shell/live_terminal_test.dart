import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell/live_terminal.dart' show TerminalScreen;
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';
import 'package:ruddr_flutter/src/shell/window_bar.dart' show WindowDrag;
import 'package:xterm2/xterm.dart' show TerminalThemes;

import '../support/app.dart';
import '../support/builds.dart' show buildsOf, workUnder;
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/terminal.dart';
import 'attention_test.dart' show inThread;

/// The screen view, where the agent's live terminal shows.
Finder get screenView => find.byType(ScreenView);

/// Starts the app on [backend] in a desktop window the size of a drawing,
/// opens Retry fix, and taps Open its terminal on its Allow?'s card, letting its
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
  await tester.tap(find.text('Open its terminal'));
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

/// Lines numbered from 1 to [count], as a program prints them, one under
/// the other.
String numberedLines(int count) =>
    [for (var line = 1; line <= count; line++) 'line $line'].join('\n');

/// Retry fix's agent, its screen showing [screen].
FakeBackend retryFixShowing(String screen) => FakeBackend(
  chats: FailedState.atRest(FailedState.blocked),
  threads: {ChatState.retryFix.id: FailedState.thread},
)..screens[ChatState.retryFix.id] = screen;

/// Turns the mouse's wheel over the middle of the screen view's terminal,
/// [by] pixels down, or up when it's less than 0, and lets it settle.
Future<void> wheelOverTerminal(WidgetTester tester, double by) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(
    mouse.hover(terminalShows(tester, screenView).center),
  );
  await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
  await settle(tester);
}

/// Turns the mouse's wheel over the middle of the cell at [column] on
/// [line] of the screen view's terminal, [by] pixels across and down, up
/// and left being less than 0, and lets it settle.
Future<void> wheelOverCell(
  WidgetTester tester, {
  required int line,
  required int column,
  required Offset by,
}) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(
    mouse.hover(terminalCell(tester, screenView, line: line, column: column)),
  );
  await tester.sendEventToBinding(mouse.scroll(by));
  await settle(tester);
}

/// Watches Retry fix's terminal from a second view [cols] by [rows], as a
/// phone's, until the test ends or it lets go.
StreamSubscription<TerminalEvent> watchFromAnotherView(
  FakeBackend backend, {
  required int cols,
  required int rows,
}) {
  final watch = backend
      .terminal(
        ChatState.retryFix.id,
        Stream.value(TerminalViewSized(cols: cols, rows: rows)),
      )
      .listen((_) {});
  addTearDown(watch.cancel);
  return watch;
}

/// The narrow line on the screen view's terminal.
Finder get narrowLine => find.descendant(
  of: screenView,
  matching: find.text('A narrow terminal might lead Ruddr to miss a question'),
);

void main() {
  readsSemantics();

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
    "Given Retry fix's screen open, its terminal full of lines, "
    'when its agent prints another, '
    'then the terminal draws it alone, no scrollbar built and nothing around it painted (A623).',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);
      backend.printOnTerminal(
        ChatState.retryFix.id,
        [for (var line = 1; line <= 90; line++) '\r\nLine $line.'].join(),
      );
      await letItDraw(tester);
      await settle(tester);

      late final int bars;
      final around = await workUnder(screenView, () async {
        bars = await buildsOf<QuietScrollbar>(() async {
          backend.printOnTerminal(ChatState.retryFix.id, '\r\nLine 91.');
          await letItDraw(tester);
        });
      }, apart: find.byType(TerminalScreen));

      expect(
        (
          shown: terminalText(tester, screenView).endsWith('Line 91.'),
          bars: bars,
          painted: around.painted,
        ),
        (shown: true, bars: 0, painted: 0),
      );
    },
  );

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
      "when you choose Agent's terminal in its ⋯, "
      'then its live terminal shows in place of its thread.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.blocked),
      threads: {ChatState.retryFix.id: FailedState.thread},
    )..screens[ChatState.retryFix.id] = FailedState.screen;
    await openChatOf(tester, backend, ChatState.retryFix.id);

    await chooseInChatMenu(tester, "Agent's terminal");
    await letItDraw(tester);

    expect(find.byType(ThreadView), findsNothing);
    expect(terminalText(tester, screenView), FailedState.screen);
  });

  testWidgets('Given Search open, its agent with no terminal, '
      'when you open its ⋯, '
      "then it offers no Agent's terminal.", (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openChatOf(tester, backend, ChatState.search.id);

    await tester.tap(headerMenu);
    await settle(tester);

    expect(chatMenu, findsOneWidget);
    expect(menuItem("Agent's terminal"), findsNothing);
  });

  testWidgets(
    "Given Retry fix open, its agent's program exited, its terminal's id t7 kept, "
    'when you open its ⋯, '
    "then it offers no Agent's terminal.",
    (tester) async {
      final backend = FakeBackend(
        chats: [FailedState.blocked.copyWith(stop: AgentStop.exited)],
      );
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await tester.tap(headerMenu);
      await settle(tester);

      expect(chatMenu, findsOneWidget);
      expect(menuItem("Agent's terminal"), findsNothing);
    },
  );

  testWidgets(
    "Given Retry fix's agent stopped as its program exited, its terminal's id t7 kept, "
    'when its chat opens, '
    'then its card says so and offers no Open its terminal.',
    (tester) async {
      final backend = FakeBackend(
        chats: [FailedState.blocked.copyWith(stop: AgentStop.exited)],
      );

      await openChatOf(tester, backend, ChatState.retryFix.id);

      expect(inThread('Its program exited'), findsOneWidget);
      expect(inThread('Open its terminal'), findsNothing);
    },
  );

  testWidgets("Given Retry fix open and paused, its terminal's id t7 kept, "
      'when you open its ⋯, '
      "then it offers no Agent's terminal.", (tester) async {
    final backend = FakeBackend(
      chats: [FailedState.blocked.copyWith(pausedAt: FailedState.drawnAt)],
    );
    await openChatOf(tester, backend, ChatState.retryFix.id);

    await tester.tap(headerMenu);
    await settle(tester);

    expect(chatMenu, findsOneWidget);
    expect(menuItem("Agent's terminal"), findsNothing);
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

  testWidgets(
    "Given Retry fix's agent, its screen showing ready on its first row, "
    'when its screen opens, '
    'then ready stands on the last row its room draws, at its foot.',
    (tester) async {
      final backend = retryFixShowing('ready');

      await openRetryFixScreen(tester, backend);

      final room = terminalShows(tester, screenView);
      final ready = terminalCell(tester, screenView, line: 0, column: 0);
      final cell = terminalCellSize(tester, screenView);
      expect(
        room.bottom - (ready.dy + cell.height / 2),
        moreOrLessEquals(terminalPadding(tester, screenView).bottom),
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its terminal showing ready on its first row, "
    'when you turn the wheel up over it, '
    'then ready stays where it stood, no blank row above it to scroll through.',
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      final before = terminalCell(tester, screenView, line: 0, column: 0);

      await wheelOverTerminal(tester, -2000);

      expect(terminalCell(tester, screenView, line: 0, column: 0), before);
    },
  );

  group(
    "Given Retry fix's agent, 120 numbered lines printed on its terminal before its screen opens,",
    () {
      testWidgets('when its screen opens, '
          'then its last line shows and its first is out of sight, above.', (
        tester,
      ) async {
        final backend = retryFixShowing(numberedLines(120));

        await openRetryFixScreen(tester, backend);

        final shows = terminalShows(tester, screenView);
        expect(
          (
            first: shows.contains(
              terminalCell(tester, screenView, line: 0, column: 0),
            ),
            last: shows.contains(
              terminalCell(tester, screenView, line: 119, column: 0),
            ),
          ),
          (first: false, last: true),
        );
      });

      testWidgets('when you turn the wheel up over its screen, '
          'then its first line comes into sight.', (tester) async {
        final backend = retryFixShowing(numberedLines(120));
        await openRetryFixScreen(tester, backend);

        await wheelOverTerminal(tester, -100000);

        expect(
          terminalShows(
            tester,
            screenView,
          ).contains(terminalCell(tester, screenView, line: 0, column: 0)),
          isTrue,
        );
      });

      testWidgets(
        'and its program turning on mouse reporting once it opened, '
        "when you turn the wheel up over the third column of its last line, the last row of its screen, "
        'then the agent gets the wheel as its input at that cell, as the program asked for it.',
        (tester) async {
          final backend = retryFixShowing(numberedLines(120));
          await openRetryFixScreen(tester, backend);
          backend.printOnTerminal(
            ChatState.retryFix.id,
            '\x1b[?1000h\x1b[?1006h',
          );
          await letItDraw(tester);
          final rows = terminalSize(tester, screenView).rows;

          await wheelOverCell(
            tester,
            line: 119,
            column: 2,
            by: const Offset(0, -100),
          );

          expect(
            backend.typedIn(ChatState.retryFix.id),
            matches(RegExp('^(\x1b\\[<64;3;${rows}M)+\$')),
          );
        },
      );

      testWidgets('and its program turning on mouse reporting once it opened, '
          'when you turn the wheel up over its screen, '
          'then the view stays, its first line out of sight.', (tester) async {
        final backend = retryFixShowing(numberedLines(120));
        await openRetryFixScreen(tester, backend);
        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\x1b[?1000h\x1b[?1006h',
        );
        await letItDraw(tester);

        await wheelOverTerminal(tester, -100000);

        expect(
          terminalShows(
            tester,
            screenView,
          ).contains(terminalCell(tester, screenView, line: 0, column: 0)),
          isFalse,
        );
      });
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its program on the alternate screen with mouse reporting on, "
    'when you turn the wheel up over the second column of its third row, '
    'then the agent gets the wheel as its input at that cell, as the program asked for it.',
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      backend.printOnTerminal(
        ChatState.retryFix.id,
        '\x1b[?1049h\x1b[?1000h\x1b[?1006h',
      );
      await letItDraw(tester);

      await wheelOverCell(
        tester,
        line: 2,
        column: 1,
        by: const Offset(0, -100),
      );

      expect(
        backend.typedIn(ChatState.retryFix.id),
        matches(RegExp(r'^(\x1b\[<64;2;3M)+$')),
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open, its program on the alternate screen with mouse reporting on, "
    'when you scroll sideways over the second column of its third row, '
    'then nothing goes to the agent.',
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      backend.printOnTerminal(
        ChatState.retryFix.id,
        '\x1b[?1049h\x1b[?1000h\x1b[?1006h',
      );
      await letItDraw(tester);

      await wheelOverCell(tester, line: 2, column: 1, by: const Offset(100, 0));

      expect(backend.typedIn(ChatState.retryFix.id), isEmpty);
    },
  );

  testWidgets(
    "Given Retry fix's terminal 220 columns wide, wider than its screen's room in the window, 20 lines on it, its program turning on mouse reporting once it opened, "
    'when you turn the wheel with Shift held over its first line, '
    'then its last column comes into sight, and nothing goes to the agent.',
    (tester) async {
      final backend = retryFixShowing(numberedLines(20))
        ..terminalSizes[ChatState.retryFix.id] = (220, 30);
      await openRetryFixScreen(tester, backend);
      backend.printOnTerminal(ChatState.retryFix.id, '\x1b[?1000h\x1b[?1006h');
      await letItDraw(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        mouse.hover(terminalCell(tester, screenView, line: 0, column: 2)),
      );
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 4000)));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await settle(tester);

      expect(
        (
          inSight: terminalShows(
            tester,
            screenView,
          ).contains(terminalCell(tester, screenView, line: 0, column: 219)),
          typed: backend.typedIn(ChatState.retryFix.id),
        ),
        (inSight: true, typed: ''),
      );
    },
  );

  testWidgets(
    "Given Retry fix's agent, "
    'when its screen opens in a desktop window, '
    "then it tells the server its room's size, in the whole cells it holds, once.",
    (tester) async {
      final backend = retryFixShowing('ready');

      await openRetryFixScreen(tester, backend);

      final inside = terminalPadding(
        tester,
        screenView,
      ).deflateRect(terminalShows(tester, screenView));
      final cell = terminalCellSize(tester, screenView);
      expect(backend.terminalViewSizes[ChatState.retryFix.id], [
        (
          (inside.width / cell.width).floor(),
          (inside.height / cell.height).floor(),
        ),
      ]);
    },
  );

  testWidgets(
    "Given Retry fix's screen open in a desktop window, "
    'when the window widens, '
    "then it tells the server its room's new size, in the whole cells it holds.",
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      final opened = backend.terminalViewSizes[ChatState.retryFix.id]!.single;

      setWindowSize(tester, const Size(1600, 800));
      await tester.pump();
      await tester.pump();

      final inside = terminalPadding(
        tester,
        screenView,
      ).deflateRect(terminalShows(tester, screenView));
      final cell = terminalCellSize(tester, screenView);
      expect(backend.terminalViewSizes[ChatState.retryFix.id], [
        opened,
        (
          (inside.width / cell.width).floor(),
          (inside.height / cell.height).floor(),
        ),
      ]);
    },
  );

  testWidgets(
    "Given Retry fix's screen open in a desktop window, "
    "when a phone's view 56 columns wide watches its terminal too, "
    'then the desktop draws it 56 columns wide at its own type size, with room to its right.',
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      final cell = terminalCellSize(tester, screenView);

      watchFromAnotherView(backend, cols: 56, rows: 40);
      await letItDraw(tester);

      expect(
        (
          size: terminalSize(tester, screenView),
          cell: terminalCellSize(tester, screenView),
          roomRight:
              terminalCell(tester, screenView, line: 0, column: 55).dx <
              terminalShows(tester, screenView).right - cell.width,
        ),
        (size: (cols: 56, rows: 40), cell: cell, roomRight: true),
      );
    },
  );

  testWidgets("Given Retry fix's screen open in a desktop window, "
      "when a phone's view 56 columns wide watches its terminal too, "
      "then the narrow line shows at its terminal's top right.", (
    tester,
  ) async {
    final backend = retryFixShowing('ready');
    await openRetryFixScreen(tester, backend);

    watchFromAnotherView(backend, cols: 56, rows: 40);
    await letItDraw(tester);
    await tester.pump(motionLimit);

    final room = terminalShows(tester, screenView);
    final line = tester.getRect(narrowLine);
    expect(
      (
        inside: room.contains(line.topLeft) && room.contains(line.bottomRight),
        right: line.center.dx > room.center.dx,
        top: line.center.dy < room.center.dy,
        drawn: drawnOpacityOf(tester, narrowLine),
      ),
      (inside: true, right: true, top: true, drawn: 1),
    );
  });

  testWidgets("Given Retry fix's screen open in a desktop window, "
      "when a phone's view 56 columns wide watches its terminal too, "
      'then the narrow line fades in, partway at mid-motion.', (tester) async {
    final backend = retryFixShowing('ready');
    await openRetryFixScreen(tester, backend);

    watchFromAnotherView(backend, cols: 56, rows: 40);
    await letItDraw(tester);
    await tester.pump(midMotion);

    expect(drawnOpacityOf(tester, narrowLine), inExclusiveRange(0, 1));
  });

  testWidgets(
    "Given Retry fix's screen open in a desktop window, a phone's view 56 columns wide watching its terminal too, "
    'when the phone lets go, '
    'then the narrow line is gone once its fade ends.',
    (tester) async {
      final backend = retryFixShowing('ready');
      await openRetryFixScreen(tester, backend);
      final phone = watchFromAnotherView(backend, cols: 56, rows: 40);
      await letItDraw(tester);
      await tester.pump(motionLimit);

      unawaited(phone.cancel());
      await letItDraw(tester);
      await tester.pump(motionLimit);

      expect(narrowLine, findsNothing);
    },
  );

  testWidgets(
    "Given Retry fix's screen open in a desktop window, "
    'when it shows, '
    "then its terminal spans the chat's area from edge to edge, from its header down to the docked box.",
    (tester) async {
      final backend = retryFixShowing('ready');

      await openRetryFixScreen(tester, backend);

      final room = terminalShows(tester, screenView);
      final area = tester.getRect(screenView);
      final header = tester.getRect(
        find.descendant(of: screenView, matching: find.byType(WindowDrag)),
      );
      final sliver = tester.getRect(find.byType(BoxSliver));
      expect(
        (
          left: room.left,
          right: room.right,
          top: room.top,
          aboveSliver: room.bottom <= sliver.top,
        ),
        (
          left: area.left,
          right: area.right,
          top: header.bottom,
          aboveSliver: true,
        ),
      );
    },
  );

  testWidgets(
    "Given Retry fix's screen open in a desktop window, "
    'when it shows, '
    "then its terminal's corners show the chat's own ground, with no card on it.",
    (tester) async {
      final backend = retryFixShowing('ready');

      await openRetryFixScreen(tester, backend);

      final room = terminalShows(tester, screenView);
      final painted = await paintWindow(tester);
      expect(
        (
          topLeft: painted.at(room.topLeft + const Offset(1, 1)),
          topRight: painted.at(room.topRight + const Offset(-2, 1)),
        ),
        (topLeft: Palette.light.page, topRight: Palette.light.page),
      );
    },
  );
}
