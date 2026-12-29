import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../support/app.dart';
import '../support/captures.dart' show desktopDrawing;
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/images.dart' show setSlowClipboardText;
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/terminal.dart';
import 'live_terminal_test.dart';

// A terminal from a drop of its watch until its screen is drawn again, and
// one whose program ended (A627; terminal.md, *The message box and the
// keys*): what it shows, what its keys do, and what it says of them.

/// The note in the agent's terminal while its keys go to it, and while it
/// takes none.
const goes =
    'Your keys go to the terminal as you type.\n'
    'Press Ctrl+` to give the input back.';
const takesNone =
    "The terminal takes no keys until it's back.\n"
    'Press Ctrl+` to give the input back.';

/// What a terminal your PC's restart ended at 14:20 says.
const endedByRestart = 'Ended at 14:20, as your PC restarted';

/// What of [notes] the window draws now, as opaque as it draws it.
Map<String, double> notesDrawn(WidgetTester tester, List<String> notes) => {
  for (final note in notes)
    if (find.text(note).evaluate().isNotEmpty)
      note: drawnOpacityOf(tester, find.text(note)),
};

/// What was typed into Retry fix's agent's terminal, without what the
/// terminal itself reports as it takes the focus.
String typedIn(FakeBackend backend) =>
    backend.typedIn(ChatState.retryFix.id).replaceAll(focusInReport, '');

/// Drops the watch of Retry fix's agent's terminal, the new one's size told
/// and its screen still on its way.
Future<void> dropUndrawn(WidgetTester tester, FakeBackend backend) async {
  backend.screens.remove(ChatState.retryFix.id);
  backend.dropTerminal(ChatState.retryFix.id);
  await letItDraw(tester);
}

/// Brings [screen] to Retry fix's agent's terminal, watched again.
Future<void> bringScreen(
  WidgetTester tester,
  FakeBackend backend,
  String screen,
) async {
  backend.printOnTerminal(
    ChatState.retryFix.id,
    screen.replaceAll('\n', '\r\n'),
  );
  await letItDraw(tester);
  await settle(tester);
}

/// The first and the last line in sight in Retry fix's agent's terminal.
String linesInSight(WidgetTester tester) {
  final shows = terminalShows(tester, screenView);
  final seen = [
    for (final (at, line) in terminalText(
      tester,
      screenView,
    ).split('\n').indexed)
      if (shows.contains(terminalCell(tester, screenView, line: at, column: 0)))
        line,
  ];
  return '${seen.first} to ${seen.last}';
}

/// Search with bash, a terminal of yours, at t-bash, port 3000 is taken on
/// its screen.
FakeBackend searchWithBash() => FakeBackend(chats: ChatState.chats)
  ..yourScreens['t-bash'] = 'port 3000 is taken'
  ..addChatTerminal(
    ChatTerminal(
      address: 't-bash',
      chat: ChatState.search.id,
      name: 'bash',
      startedAt: ChatState.drawnAt.subtract(const Duration(hours: 1)),
    ),
  );

void main() {
  group(
    "Given Retry fix's screen open, ready on it, its terminal holding your keys, "
    'and its watch dropped, its new screen still on its way,',
    () {
      late FakeBackend backend;

      setUp(() => backend = retryFixShowing('ready'));

      Future<void> dropped(WidgetTester tester) async {
        await openRetryFixScreen(tester, backend);
        await clickIntoTerminal(tester, screenView);
        await settle(tester);
        await dropUndrawn(tester, backend);
      }

      testWidgets('when you press Enter three times and its screen then comes, '
          'then none of them reaches the agent.', (tester) async {
        await dropped(tester);

        for (var press = 0; press < 3; press++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
        }
        await bringScreen(tester, backend, 'Delete the branch?');

        expect(typedIn(backend), isEmpty);
      });

      testWidgets(
        'when you press Ctrl+V and its screen comes before the clipboard answers with git push, '
        'then the agent gets none of it.',
        (tester) async {
          final clipboard = setSlowClipboardText(tester, 'git push');
          await dropped(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await bringScreen(tester, backend, 'Delete the branch?');
          clipboard.complete();
          await letItDraw(tester);

          expect(typedIn(backend), isEmpty);
        },
      );

      testWidgets('when its screen comes and you press Enter, '
          'then the agent gets Enter.', (tester) async {
        await dropped(tester);

        await bringScreen(tester, backend, 'Delete the branch?');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(typedIn(backend), keyBytes.enter);
      });

      testWidgets(
        'when its new screen has come and you press Enter before it is drawn, '
        'then the agent gets none of it.',
        (tester) async {
          await dropped(tester);

          backend.printOnTerminal(ChatState.retryFix.id, 'Delete the branch?');
          await tester.idle();
          final before = terminalText(tester, screenView);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await letItDraw(tester);
          await settle(tester);

          expect(before, 'ready');
          expect(terminalText(tester, screenView), 'Delete the branch?');
          expect(typedIn(backend), isEmpty);
        },
      );

      testWidgets('when you press Ctrl+C, '
          'then nothing asks to send it.', (tester) async {
        await dropped(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);

        expect(find.text('Send Ctrl+C to the agent?'), findsNothing);
      });

      testWidgets('when its screen comes, '
          'then that takes the place of ready.', (tester) async {
        await dropped(tester);

        await bringScreen(tester, backend, 'Delete the branch?');

        expect(terminalText(tester, screenView), 'Delete the branch?');
      });

      testWidgets(
        'when it has been on its way as long as a view says it is, '
        "then the terminal's note says that it takes no keys until it's back.",
        (tester) async {
          await dropped(tester);

          await tester.pump(onItsWayAfter);
          await settle(tester);

          expect(notesDrawn(tester, [goes, takesNone]), {takesNone: 1});
        },
      );

      testWidgets('when it has been on its way as long as a view says it is, '
          'then one note fades out as the other fades in, in its place.', (
        tester,
      ) async {
        await dropped(tester);
        final before = tester.getTopRight(find.text(goes));

        await tester.pump(onItsWayAfter);
        await tester.pump();
        await tester.pump(motionLimit ~/ 4);

        expect(notesDrawn(tester, [goes, takesNone]), {
          goes: allOf(greaterThan(0), lessThan(1)),
          takesNone: allOf(greaterThan(0), lessThan(1)),
        });
        expect(tester.getTopRight(find.text(takesNone)), before);
      });

      testWidgets(
        'when its screen comes sooner than a view says it is on its way, '
        "then the terminal's note never changed.",
        (tester) async {
          await dropped(tester);
          final seen = <Map<String, double>>[];

          await tester.pump(onItsWayAfter ~/ 2);
          seen.add(notesDrawn(tester, [goes, takesNone]));
          await bringScreen(tester, backend, 'Delete the branch?');
          seen.add(notesDrawn(tester, [goes, takesNone]));
          await tester.pump(onItsWayAfter);
          await settle(tester);
          seen.add(notesDrawn(tester, [goes, takesNone]));

          expect(seen, [
            {goes: 1},
            {goes: 1},
            {goes: 1},
          ]);
        },
      );

      testWidgets(
        'when its screen comes once the note said that it takes no keys, '
        'then the note says again that they go to it.',
        (tester) async {
          await dropped(tester);
          await tester.pump(onItsWayAfter);
          await settle(tester);

          await bringScreen(tester, backend, 'Delete the branch?');

          expect(notesDrawn(tester, [goes, takesNone]), {goes: 1});
        },
      );
    },
  );

  testWidgets("Given Retry fix's screen open, ready on it, "
      'when its watch drops and its new size comes, its screen still on its way, '
      'then ready still shows on it.', (tester) async {
    final backend = retryFixShowing('ready');
    await openRetryFixScreen(tester, backend);

    await dropUndrawn(tester, backend);

    expect(terminalText(tester, screenView), 'ready');
  });

  testWidgets(
    "Given Retry fix's screen open on 120 numbered lines, scrolled up from the last, "
    'when its watch drops and its screen comes after its size, '
    'then the same lines are in sight.',
    (tester) async {
      final backend = retryFixShowing(numberedLines(120));
      await openRetryFixScreen(tester, backend);
      await wheelOverTerminal(tester, -900);
      final before = linesInSight(tester);

      await dropUndrawn(tester, backend);
      await bringScreen(tester, backend, numberedLines(120));

      expect(before, isNot(endsWith('line 120')));
      expect(linesInSight(tester), before);
    },
  );

  group("Given Retry fix's screen open at 14:20,", () {
    late FakeBackend backend;

    setUp(() => backend = retryFixShowing('ready'));

    Future<void> openAt1420(WidgetTester tester) async {
      setWindowSize(tester, desktopDrawing);
      await pumpApp(
        tester,
        backend: backend,
        clock: drawingClock(DateTime(2026, 11, 6, 14, 20)),
      );
      openChat(tester, ChatState.retryFix.id);
      await tester.pump();
      await settle(tester);
      await tester.tap(find.text('Open its terminal'));
      await tester.pump();
      await settle(tester);
    }

    testWidgets("when its agent's program ends, "
        'then its terminal says that it ended at 14:20.', (tester) async {
      await openAt1420(tester);

      backend.endTerminal(ChatState.retryFix.id);
      await letItDraw(tester);
      await settle(tester);

      expect(notesDrawn(tester, ['Ended at 14:20']), {'Ended at 14:20': 1});
    });

    testWidgets(
      "when its agent's program ends with your keys in its terminal and you press Enter, "
      'then its terminal says that it ended in place of where your keys go, and gets no key.',
      (tester) async {
        await openAt1420(tester);
        await clickIntoTerminal(tester, screenView);

        backend.endTerminal(ChatState.retryFix.id);
        await letItDraw(tester);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(notesDrawn(tester, [goes, 'Ended at 14:20']), {
          'Ended at 14:20': 1,
        });
        expect(typedIn(backend), isEmpty);
      },
    );

    testWidgets(
      "when its watch drops and comes back on an agent that your PC's restart ended at 14:05, "
      'then ready stays, and its terminal says that it ended at 14:05, as your PC restarted.',
      (tester) async {
        await openAt1420(tester);

        await dropUndrawn(tester, backend);
        backend.endTerminal(
          ChatState.retryFix.id,
          TerminalEnded(at: DateTime(2026, 11, 6, 14, 5), restarted: true),
        );
        await letItDraw(tester);
        await settle(tester);

        const ended = 'Ended at 14:05, as your PC restarted';
        expect(notesDrawn(tester, [ended]), {ended: 1});
        expect(terminalText(tester, screenView), 'ready');
      },
    );
  });

  testWidgets(
    "Given Retry fix's agent at rest since your PC restarted, no screen left of it, "
    'when its screen opens, which starts it again, '
    'then nothing says that it ended.',
    (tester) async {
      final backend = retryFixShowing('');
      await openRetryFixScreen(tester, backend);

      backend.endTerminal(
        ChatState.retryFix.id,
        TerminalEnded(at: DateTime(2026, 11, 6, 14, 5), restarted: true),
      );
      await letItDraw(tester);
      await settle(tester);

      expect(find.textContaining('Ended'), findsNothing);
    },
  );

  group(
    'Given bash, a terminal of yours of Search, port 3000 is taken on its screen,',
    () {
      late FakeBackend backend;

      setUp(() => backend = searchWithBash());

      testWidgets('when its shell exits at 14:20 while it shows, '
          'then it says that it ended at 14:20, its last screen as it was.', (
        tester,
      ) async {
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);

        backend.exitChatTerminal('t-bash', at: DateTime(2026, 11, 6, 14, 20));
        await letItDraw(tester);
        await settle(tester);

        expect(notesDrawn(tester, ['Ended at 14:20']), {'Ended at 14:20': 1});
        expect(terminalText(tester, yourTerminal), 'port 3000 is taken');
      });

      testWidgets(
        "when your PC restarts at 14:20, which leaves no screen of it, and you open the chat's terminals, "
        'then it says that it ended at 14:20, as your PC restarted.',
        (tester) async {
          backend.exitChatTerminal(
            't-bash',
            at: DateTime(2026, 11, 6, 14, 20),
            restarted: true,
          );
          await startOnTerminals(tester, backend, chat: ChatState.search.id);

          await openTerminals(tester);
          await letItDraw(tester);
          await settle(tester);

          expect(notesDrawn(tester, [endedByRestart]), {endedByRestart: 1});
        },
      );

      testWidgets(
        'when your PC restarts at 14:20 while it shows, '
        'then its last screen stays, and it says that it ended at 14:20, as your PC restarted.',
        (tester) async {
          await startOnTerminals(tester, backend, chat: ChatState.search.id);
          await openTerminals(tester);

          backend.yourScreens.remove('t-bash');
          backend.dropChatTerminal('t-bash');
          await letItDraw(tester);
          backend.exitChatTerminal(
            't-bash',
            at: DateTime(2026, 11, 6, 14, 20),
            restarted: true,
          );
          await letItDraw(tester);
          await settle(tester);

          expect(notesDrawn(tester, [endedByRestart]), {endedByRestart: 1});
          expect(terminalText(tester, yourTerminal), 'port 3000 is taken');
        },
      );
    },
  );
}
