import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/motion.dart';
import '../support/moving_chat.dart';
import '../support/transcript.dart' show agents, sendWithButton, yours;

// A chat handed to another agent reads in order as it moves (A525;
// other-agents.md, *A chat moves to another agent*): the line stands just
// before the message that moved the chat, each stretch is its own agent's,
// and what the chat shows live is what it shows when it's opened again. The
// phone's are in test/phone/moving_chat_test.dart.

void main() {
  const claude = wire.AgentKind.claude;
  const codex = wire.AgentKind.codex;

  group(
    "Given Retry fix open on the desktop, Claude at rest on it after it told you 'Twelve.', and Codex picked to take it over,",
    () {
      const asked = 'Count the lamps.';
      const told = 'Twelve.';
      const words = 'Name the two that are out.';
      const reply = 'The seventh and the ninth.';
      late MovingChat chat;

      setUp(() {
        chat = MovingChat(
          kind: claude,
          state: wire.AgentState.idle,
          lines: [yours('m1', asked, second: 0), agents('r1', told, second: 1)],
        );
      });

      Future<void> picked(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await chat.open(tester);
        await chat.picks(tester, codex);
      }

      testWidgets(
        "when you send 'Name the two that are out.' and Codex takes it and answers, "
        'then the line of the move stands just above yours, as when the chat is opened again.',
        (tester) async {
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 11),
          );
          await chat.takes(
            tester,
            kept: 'held:2',
            line: yours('m2', words, second: 12),
          );
          await chat.tells(tester, items: [agents('r2', reply, second: 13)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            told,
            'Switched from Claude to Codex',
            words,
            reply,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        "when you send 'Name the two that are out.' and the server tells the chat's turn again as Codex comes in, before it takes yours, "
        'then the line of the move stands just above yours, as when the chat is opened again.',
        (tester) async {
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 11),
          );
          await chat.tellsItsTurnAgain(tester);
          await chat.takes(
            tester,
            kept: 'held:2',
            line: yours('m2', words, second: 12),
          );
          await chat.tells(tester, items: [agents('r2', reply, second: 13)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            told,
            'Switched from Claude to Codex',
            words,
            reply,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        "when you send 'Name the two that are out.' and Codex is on its way, "
        'then the line under yours says that it waits to go in from the moment the server keeps it until Codex takes it.',
        (tester) async {
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          final asKept = underKept(tester);
          await chat.leavesItsAgentFor(tester, codex);
          final asClaudeLeft = underKept(tester);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 11),
          );
          final asCodexCame = underKept(tester);

          expect(
            [asKept, asClaudeLeft, asCodexCame],
            [
              ['Waiting to be sent · ', 'Cancel'],
              ['Waiting to be sent · ', 'Cancel'],
              ['Waiting to be sent · ', 'Cancel'],
            ],
          );
        },
      );

      testWidgets(
        "when you send 'Name the two that are out.', Claude leaves the chat, and you open it again before Codex is in, "
        'then the line under yours says that it waits to go in.',
        (tester) async {
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.liveThenOpenedAgain(tester);

          expect(underKept(tester), ['Waiting to be sent · ', 'Cancel']);
        },
      );

      testWidgets(
        "when you send 'Name the two that are out.', Codex takes it, and you send 'And light them.' for Claude, picked again, "
        'then each line stands just above the message that moved the chat, as when the chat is opened again.',
        (tester) async {
          const again = 'And light them.';
          const lit = 'Both are lit.';
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 11),
          );
          await chat.takes(
            tester,
            kept: 'held:2',
            line: yours('m2', words, second: 12),
          );
          await chat.tells(tester, items: [agents('r2', reply, second: 13)]);
          await chat.goesTo(tester, wire.AgentState.idle);
          await chat.picks(tester, claude);
          await sendWithButton(tester, again);
          await chat.tells(tester, items: [kept('held:3', again, second: 20)]);
          await chat.leavesItsAgentFor(tester, claude);
          await chat.comesIn(
            tester,
            moved('handover:2', from: codex, to: claude, second: 21),
          );
          await chat.tellsItsTurnAgain(tester);
          await chat.takes(
            tester,
            kept: 'held:3',
            line: yours('m3', again, second: 22),
          );
          await chat.tells(tester, items: [agents('r3', lit, second: 23)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            told,
            'Switched from Claude to Codex',
            words,
            reply,
            'Switched from Codex to Claude',
            again,
            lit,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  group(
    "Given Retry fix open on the desktop, Claude at work on your 'Sweep the quay.' with a command running, and Codex picked to take it over,",
    () {
      const asked = 'Sweep the quay.';
      const swept = 'Swept.';
      const words = 'Then rinse it.';
      const rinsed = 'Rinsed.';
      late MovingChat chat;

      setUp(() {
        chat = MovingChat(
          kind: claude,
          state: wire.AgentState.working,
          lines: [
            yours('m1', asked, second: 0),
            command('c1', 'sleep 25; echo swept', second: 1),
          ],
        );
      });

      Future<void> picked(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await chat.open(tester);
        await chat.picks(tester, codex);
      }

      testWidgets(
        "when you send 'Then rinse it.', the command ends, Claude says 'Swept.', and Codex takes yours and answers, "
        "then yours stands under what Claude said and the line of the move, Codex's answer a reply under it, as when the chat is opened again.",
        (tester) async {
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await chat.tells(
            tester,
            items: [
              command('c1', 'sleep 25; echo swept', second: 1, runs: false),
              agents('r1', swept, second: 26),
            ],
          );
          await chat.goesTo(tester, wire.AgentState.idle);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 27),
          );
          await chat.tellsItsTurnAgain(tester);
          await chat.takes(
            tester,
            kept: 'held:2',
            line: yours('m2', words, second: 28),
          );
          await chat.tells(tester, items: [agents('r2', rinsed, second: 29)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            swept,
            'Switched from Claude to Codex',
            words,
            rinsed,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        "when you send 'Then rinse it.' and Claude works on, "
        'then the line under yours says that it waits to go in, with Cancel after it.',
        (tester) async {
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await settle(tester);

          expect(underKept(tester), ['Waiting to be sent · ', 'Cancel']);
        },
      );
    },
  );

  group(
    "Given Retry fix open on the desktop on Codex, which Claude's stretch with 'Twelve.' stands above, at rest after it told you 'Two are out.', and Claude picked to take it back,",
    () {
      const asked = 'Count the lamps.';
      const told = 'Twelve.';
      const then = 'How many are out?';
      const out = 'Two are out.';
      const words = 'Light them.';
      const lit = 'Both are lit.';
      late MovingChat chat;

      setUp(() {
        chat = MovingChat(
          kind: codex,
          state: wire.AgentState.idle,
          lines: [
            yours('m1', asked, second: 0),
            agents('r1', told, second: 1),
            moved('handover:1', from: claude, to: codex, second: 2),
            yours('m2', then, second: 3),
            agents('r2', out, second: 4),
          ],
        );
      });

      testWidgets(
        "when you send 'Light them.' and Claude takes it and answers, "
        'then the line back to Claude stands just above yours, as when the chat is opened again.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await chat.open(tester);
          await chat.picks(tester, claude);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:2', words, second: 10)]);
          await chat.leavesItsAgentFor(tester, claude);
          await chat.comesIn(
            tester,
            moved('handover:2', from: codex, to: claude, second: 11),
          );
          await chat.tellsItsTurnAgain(tester);
          await chat.takes(
            tester,
            kept: 'held:2',
            line: yours('m3', words, second: 12),
          );
          await chat.tells(tester, items: [agents('r3', lit, second: 13)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            told,
            'Switched from Claude to Codex',
            then,
            out,
            'Switched from Codex to Claude',
            words,
            lit,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  group(
    "Given Retry fix open on the desktop on a server that gives a message it keeps the id of one that went in, as one from before A525, its Claude having told you 'Twelve.' of a message kept so, and Codex picked to take it over,",
    () {
      const asked = 'Count the lamps.';
      const told = 'Twelve.';
      const words = 'Name the two that are out.';
      late MovingChat chat;

      setUp(() {
        chat = MovingChat(
          kind: claude,
          state: wire.AgentState.idle,
          lines: const [],
        );
      });

      Future<void> picked(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await chat.open(tester);
        await sendWithButton(tester, asked);
        await chat.tells(tester, items: [kept('held:1', asked, second: 8)]);
        await chat.takes(
          tester,
          kept: 'held:1',
          line: yours('m1', asked, second: 8),
        );
        await chat.tells(tester, items: [agents('r1', told, second: 9)]);
        await chat.picks(tester, codex);
      }

      testWidgets(
        "when Claude is at rest, you send 'Name the two that are out.' and Codex takes it and answers, "
        'then the line of the move stands just above yours, as when the chat is opened again.',
        (tester) async {
          const reply = 'The seventh and the ninth.';
          await picked(tester);
          await chat.goesTo(tester, wire.AgentState.idle);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:1', words, second: 13)]);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 14),
          );
          await chat.tellsItsTurnAgain(tester);
          await chat.takes(
            tester,
            kept: 'held:1',
            line: yours('m2', words, second: 15),
          );
          await chat.tells(tester, items: [agents('r2', reply, second: 16)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            told,
            'Switched from Claude to Codex',
            words,
            reply,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        "when Claude works on, you send 'Name the two that are out.', Claude says 'Thirteen, with the mole.' and Codex takes yours and answers, "
        "then yours stands under what Claude said and the line of the move, Codex's answer a reply under it, as when the chat is opened again.",
        (tester) async {
          const more = 'Thirteen, with the mole.';
          const reply = 'The seventh and the ninth.';
          await picked(tester);

          await sendWithButton(tester, words);
          await chat.tells(tester, items: [kept('held:1', words, second: 13)]);
          await chat.tells(tester, items: [agents('r2', more, second: 20)]);
          await chat.goesTo(tester, wire.AgentState.idle);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 21),
          );
          await chat.tellsItsTurnAgain(tester);
          await chat.takes(
            tester,
            kept: 'held:1',
            line: yours('m2', words, second: 22),
          );
          await chat.tells(tester, items: [agents('r3', reply, second: 23)]);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            told,
            more,
            'Switched from Claude to Codex',
            words,
            reply,
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  group(
    "Given Retry fix, a member of a team, open on the desktop, Claude at work in it on your 'Sweep the quay.', and Codex picked by its coordinator to take it over,",
    () {
      const asked = 'Sweep the quay.';
      const swept = 'Swept.';
      const words = 'Rinse it too.';
      late MovingChat chat;

      setUp(() {
        chat = MovingChat(
          kind: claude,
          state: wire.AgentState.working,
          coordinator: 2,
          lines: [yours('m1', asked, second: 0)],
        );
      });

      testWidgets(
        "when its coordinator's 'Rinse it too.' waits, Claude says 'Swept.' and ends its turn, and Codex takes the coordinator's message and ends its own, "
        "then the coordinator's message stands under what Claude said as it waits, and under the line of the move once taken, as when the chat is opened again.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await chat.open(tester);
          await chat.picks(tester, codex);

          await chat.tells(
            tester,
            items: [
              fromCoordinator(
                'held:2',
                words,
                second: 10,
              ).copyWith(queued: true, held: true),
            ],
          );
          await chat.tells(tester, items: [agents('r1', swept, second: 20)]);
          await chat.goesTo(tester, wire.AgentState.idle);
          await settle(tester);
          final waiting = shownIn(tester);
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 21),
          );
          await chat.takes(
            tester,
            kept: 'held:2',
            line: fromCoordinator('m2', words, second: 22),
          );
          await chat.goesTo(tester, wire.AgentState.idle);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(waiting, [asked, swept, 'From coordinator']);
          expect(shown.live, [
            asked,
            swept,
            'Switched from Claude to Codex',
            'From coordinator',
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        "when its coordinator's 'Rinse it too.' waits, the window's connection drops, Codex is in and has taken it by the time it's back, and you ask Codex 'And now?', "
        "then the coordinator's message stands once, between the line of the move and yours, as when the chat is opened again.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await chat.open(tester);
          await chat.picks(tester, codex);

          await chat.tells(
            tester,
            items: [
              fromCoordinator(
                'held:2',
                words,
                second: 10,
              ).copyWith(queued: true, held: true),
            ],
          );
          await chat.dropsAndComesBack(
            tester,
            on: codex,
            items: [
              agents('r1', swept, second: 20),
              moved('handover:1', from: claude, to: codex, second: 21),
              fromCoordinator('m2', words, second: 22),
            ],
            gone: ['held:2'],
          );
          await chat.tells(
            tester,
            items: [yours('m3', 'And now?', second: 30)],
          );
          await chat.tells(
            tester,
            items: [agents('r3', 'Rinsed.', second: 31)],
          );
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            swept,
            'Switched from Claude to Codex',
            'From coordinator',
            'And now?',
            'Rinsed.',
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );

      testWidgets(
        "when its coordinator's 'Rinse it too.' waits, the server is updated, which gives it a new id, and Codex comes in and answers it, "
        "then the coordinator's message stands once, between the line of the move and Codex's answer, as when the chat is opened again.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await chat.open(tester);
          await chat.picks(tester, codex);

          await chat.tells(
            tester,
            items: [
              fromCoordinator(
                'held:2',
                words,
                second: 10,
              ).copyWith(queued: true, held: true),
            ],
          );
          await chat.dropsAndComesBack(
            tester,
            on: claude,
            items: [
              fromCoordinator(
                'held:2:1794067150000',
                words,
                second: 10,
              ).copyWith(queued: true, held: true),
            ],
            gone: ['held:2'],
          );
          await chat.leavesItsAgentFor(tester, codex);
          await chat.comesIn(
            tester,
            moved('handover:1', from: claude, to: codex, second: 21),
          );
          await chat.takes(
            tester,
            kept: 'held:2:1794067150000',
            line: fromCoordinator('m2', words, second: 22),
          );
          await chat.tells(
            tester,
            items: [agents('r2', 'Rinsed.', second: 23)],
          );
          await chat.goesTo(tester, wire.AgentState.idle);
          final shown = await chat.liveThenOpenedAgain(tester);

          expect(shown.live, [
            asked,
            'Switched from Claude to Codex',
            'From coordinator',
            'Rinsed.',
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );

  testWidgets(
    "Given Retry fix open on the desktop, Claude's usage limit run out on Main in it, and Codex picked to take it over, "
    'when your message goes and Codex is on its way, '
    "then the limit's line still names Claude.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final chat = MovingChat(
        kind: claude,
        state: wire.AgentState.idle,
        lines: [
          yours('m1', 'Count the lamps.', second: 0),
          limitOut('limit:1', on: 'Main', second: 1),
        ],
      );
      await chat.open(tester);
      await chat.picks(tester, codex);
      await sendWithButton(tester, 'Go on from there.');
      await chat.tells(
        tester,
        items: [kept('held:2', 'Go on from there.', second: 10)],
      );

      await chat.leavesItsAgentFor(tester, codex);
      await settle(tester);

      expect(shownIn(tester), contains("Claude's usage limit ran out on Main"));
    },
  );

  testWidgets(
    "Given Retry fix open on the desktop on Codex, which took it over from Claude, its clock at 15:59 on November 6, "
    "when the server says that Claude's part of its history goes from November 18, "
    "then the thread says that Claude deletes this chat's history, not Codex.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final chat = MovingChat(
        kind: codex,
        state: wire.AgentState.idle,
        lines: [
          yours('m1', 'Count the lamps.', second: 0),
          moved('handover:1', from: claude, to: codex, second: 1),
          yours('m2', 'How many are out?', second: 2),
        ],
      );
      await chat.open(tester);

      await chat.tellsItsHistoryGoes(tester, DateTime.utc(2026, 11, 18, 12));
      await settle(tester);

      expect(
        find.text(
          "Claude deletes this chat's history from Nov 18, in 12 days",
          findRichText: true,
        ),
        findsOneWidget,
      );
    },
  );
}
