import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../support/motion.dart';
import '../support/moving_chat.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/transcript.dart' show agents, sendWithButton, yours;

// A chat handed to another agent reads in order on the phone as it moves, as
// on the desktop (A525; test/shell/moving_chat_test.dart): the phone frames
// the same thread.

void main() {
  const claude = wire.AgentKind.claude;
  const codex = wire.AgentKind.codex;

  group(
    "Given Retry fix open on the phone, Claude at rest on it after it told you 'Twelve.', and Codex picked to take it over,",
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
        setPhoneDrawingSize(tester);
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
    "Given Retry fix open on the phone, Claude at work on your 'Sweep the quay.' with a command running, and Codex picked to take it over,",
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
        setPhoneDrawingSize(tester);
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
    "Given Retry fix open on the phone on a server that gives a message it keeps the id of one that went in, as one from before A525, its Claude having told you 'Twelve.' of a message kept so, and Codex picked to take it over,",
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
        setPhoneDrawingSize(tester);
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
    "Given Retry fix, a member of a team, open on the phone, Claude at work in it on your 'Sweep the quay.', and Codex picked by its coordinator to take it over,",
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
        "then the coordinator's message stands under what Claude said and the line of the move, as when the chat is opened again.",
        (tester) async {
          setPhoneDrawingSize(tester);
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

          expect(shown.live, [
            asked,
            swept,
            'Switched from Claude to Codex',
            'From coordinator',
          ]);
          expect(shown.openedAgain, shown.live);
        },
      );
    },
  );
}
