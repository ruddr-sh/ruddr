import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/drafts.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'ctrl_enter_test.dart' show yours;
import 'list_order_test.dart' show rowTexts;
import 'live_line_test.dart' show chatsWith, lineStop, onLine, onLineSaying;
import 'queue_test.dart' show bubbleRect;

// A chat's live line reads at work from its agent's machine, never from
// hc's word (A162; shell.md, *At work is the agent's own turn*,
// chat-list/p2 A): a turn that ended with a command left running in the
// background names that command and since when it runs, as the row's line
// does, with no Thinking and no Stop, while hc still says the agent works;
// what you send it then goes in at once. A turn its machine says is at
// work shows what it does, with its Stop, whatever hc says; a move begun
// at rest, which its machine counts at rest (L237), none, on either side
// of it.

void main() {
  group(
    'Given Design pages, its turn ended after a thinking at 14:26 with flutter build web left running in the background since 14:25, its machine at rest, while hc still says it works, since 14:10,',
    () {
      late List<Chat> chats;
      late Map<ChatId, List<ThreadItem>> threads;
      late FakeBackend backend;

      setUp(() {
        chats = chatsWith(
          ChatState.designPages.copyWith(
            state: AgentState.working,
            word: 'working',
            since: DateTime(2026, 11, 6, 14, 10),
            machineAtWork: false,
            running: true,
            command: 'flutter build web',
            commandSince: DateTime(2026, 11, 6, 14, 25),
          ),
        );
        threads = {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 10),
              text: 'Build the web app.',
            ),
            ToolCall(
              id: 'build',
              at: DateTime(2026, 11, 6, 14, 25),
              name: 'Bash',
              summary: 'flutter build web',
              callId: 'toolu-build',
            ),
            Thinking(id: 'thought', at: DateTime(2026, 11, 6, 14, 26)),
          ],
        };
        backend = FakeBackend(chats: chats, threads: threads);
      });

      testWidgets(
        'when its chat opens, '
        'then its thread ends on a line naming flutter build web and since when it runs, 14:25 (held/p1 A).',
        (tester) async {
          await pumpApp(tester, backend: backend);

          await showChat(tester, ChatState.designPages.id);

          expect(
            [
              onLine('flutter build web').evaluate().length,
              onLine(' · since 14:25').evaluate().length,
            ],
            [1, 1],
          );
        },
      );

      testWidgets('when its chat opens, '
          'then the line says no Thinking and shows no Stop.', (tester) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, ChatState.designPages.id);

        expect(
          [
            onLineSaying('Thinking').evaluate().length,
            lineStop.evaluate().length,
          ],
          [0, 0],
        );
      });

      testWidgets('when the list shows, '
          "then Design pages' row reads the command and since when it runs.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);

        // The command is cut short where the rail leaves it no room, its
        // time kept whole (L386).
        expect(
          rowTexts(tester, 'Design pages · kestrel').last,
          allOf(startsWith('flutter build'), endsWith(' · since 14:25')),
        );
      });

      testWidgets(
        'when its chat opens and you send a message, still on its way to the server, '
        'then it stands over the line naming flutter build web, not under it with what waits.',
        (tester) async {
          final held = HeldSends(chats: chats, threads: threads);
          await pumpApp(tester, backend: held);
          await showChat(tester, ChatState.designPages.id);

          await sendFromComposer(tester, 'Ship it once it builds.');
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            bubbleRect(tester, 'Ship it once it builds.').bottom,
            lessThanOrEqualTo(tester.getRect(onLine('flutter build web')).top),
          );
        },
      );

      testWidgets(
        'when its chat opens, you send a message and it reaches the server, '
        'then it lands over the line naming flutter build web, not queued.',
        (tester) async {
          final held = HeldSends(chats: chats, threads: threads);
          await pumpApp(tester, backend: held);
          await showChat(tester, ChatState.designPages.id);

          await sendFromComposer(tester, 'Ship it once it builds.');
          await tester.pump();
          held.letThrough();
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            [
              held.reached.last,
              bubbleRect(tester, 'Ship it once it builds.').bottom <=
                  tester.getRect(onLine('flutter build web')).top,
              find.textContaining('Queued').evaluate().length,
            ],
            [('send', 'Ship it once it builds.'), true, 0],
          );
        },
      );

      testWidgets(
        'when its chat opens, a message of yours is queued and you press Ctrl+Enter with nothing written, '
        'then its stop key stays unpressed.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            yours('q', 'Ship it once it builds.'),
          ]);
          await deliver(tester);
          await tester.showKeyboard(composerField);
          await ctrlEnter(tester);
          await tester.pump();

          expect(backend.interrupted, isEmpty);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages on a turn in its terminal t3 as its machine and hc both tell it, since 14:30:54, its latest step a thinking, '
    'when its chat opens, '
    'then its thread ends on a line saying Thinking, with a Stop.',
    (tester) async {
      final backend = FakeBackend(
        chats: chatsWith(
          ChatState.designPages.copyWith(
            agentId: 't3',
            state: AgentState.working,
            since: DateTime(2026, 11, 6, 14, 30, 54),
            machineAtWork: true,
          ),
        ),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'Draw the Projects view.',
            ),
            Thinking(id: 'thought', at: DateTime(2026, 11, 6, 14, 30, 54)),
          ],
        },
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        [onLine('Thinking…').evaluate().length, lineStop.evaluate().length],
        [1, 1],
      );
    },
  );

  testWidgets(
    'Given Design pages on a turn in its terminal t3 as its machine tells it, running dart test in it since 14:29:48, while hc says it is done, '
    'when its chat opens, '
    'then its thread ends on a line saying Working… until its thread has the call, with a Stop.',
    (tester) async {
      final backend = FakeBackend(
        chats: chatsWith(
          ChatState.designPages.copyWith(
            agentId: 't3',
            state: AgentState.idle,
            word: 'done',
            machineAtWork: true,
            running: true,
            command: 'dart test',
            commandSince: DateTime(2026, 11, 6, 14, 29, 48),
          ),
        ),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 29),
              text: 'Run the tests.',
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        [onLine('Working…').evaluate().length, lineStop.evaluate().length],
        [1, 1],
      );
    },
  );

  group(
    'Given Design pages at rest on an older version, moving onto a newer one, its old terminal gone and the new one not in yet, its machine counting it at rest, as L237 sends it, while hc says it is at rest,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              agentId: null,
              hadTerminal: true,
              machineAtWork: false,
              state: AgentState.idle,
              word: 'idle',
              running: false,
            ),
          ),
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 10),
                text: 'Build the web app.',
              ),
            ],
          },
        ),
      );

      testWidgets('when its chat opens, '
          'then its thread shows no Stop.', (tester) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, ChatState.designPages.id);

        expect(lineStop, findsNothing);
      });

      testWidgets(
        'when its chat opens, a message of yours is queued and you press Ctrl+Enter with nothing written, '
        'then its stop key stays unpressed.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            yours('q', 'Ship it once it builds.'),
          ]);
          await deliver(tester);
          await tester.showKeyboard(composerField);
          await ctrlEnter(tester);
          await tester.pump();

          expect(backend.interrupted, isEmpty);
        },
      );
    },
  );

  group(
    'Given Design pages at rest on an older version, moving onto a newer one, its old terminal t3 still in, its machine counting it at rest, as L237 sends it, while hc says it works, since 14:30:54, its latest step a thinking,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              agentId: 't3',
              machineAtWork: false,
              state: AgentState.working,
              since: DateTime(2026, 11, 6, 14, 30, 54),
              running: false,
            ),
          ),
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 30),
                text: 'Draw the Projects view.',
              ),
              Thinking(id: 'thought', at: DateTime(2026, 11, 6, 14, 30, 54)),
            ],
          },
        ),
      );

      testWidgets('when its chat opens, '
          'then its thread shows neither Thinking nor a Stop.', (tester) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, ChatState.designPages.id);

        expect(
          [
            onLineSaying('Thinking').evaluate().length,
            lineStop.evaluate().length,
          ],
          [0, 0],
        );
      });

      testWidgets(
        'when its chat opens, a message of yours is queued and you press Ctrl+Enter with nothing written, '
        'then its stop key stays unpressed.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            yours('q', 'Ship it once it builds.'),
          ]);
          await deliver(tester);
          await tester.showKeyboard(composerField);
          await ctrlEnter(tester);
          await tester.pump();

          expect(backend.interrupted, isEmpty);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages on a turn as its machine tells it, drawing the Projects view since 14:30:54, its row saying pausing, its pause waiting for that turn to end, '
    'when its chat opens and you send a message, still on its way to the server, '
    'then it stands under the line of that turn, with what waits.',
    (tester) async {
      final held = HeldSends(
        chats: chatsWith(
          ChatState.designPages.copyWith(
            agentId: 't3',
            state: AgentState.working,
            status: 'Drawing the Projects view',
            since: DateTime(2026, 11, 6, 14, 30, 54),
            machineAtWork: true,
            pausing: true,
          ),
        ),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'Draw the Projects view.',
            ),
          ],
        },
      );
      await pumpApp(tester, backend: held);
      await showChat(tester, ChatState.designPages.id);

      await sendFromComposer(tester, 'And the same in dark theme.');
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        bubbleRect(tester, 'And the same in dark theme.').top,
        greaterThanOrEqualTo(
          tester.getRect(onLine('Ending its turn, then pausing…')).bottom,
        ),
      );
    },
  );

  testWidgets(
    'Given Design pages pausing while the turn it drew the Projects view on since 14:30:54 is open, as its machine tells it, at rest though, and hc reporting it idle before its transcript ends that turn, '
    'when its chat opens and you send a message, still on its way to the server, '
    'then it stands under the line of that turn, with what waits (S379).',
    (tester) async {
      final held = HeldSends(
        chats: chatsWith(
          ChatState.designPages.copyWith(
            agentId: 't3',
            state: AgentState.idle,
            status: 'Drawing the Projects view',
            since: DateTime(2026, 11, 6, 14, 30, 54),
            machineAtWork: false,
            machineTurnOpen: true,
            pausing: true,
          ),
        ),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'Draw the Projects view.',
            ),
          ],
        },
      );
      await pumpApp(tester, backend: held);
      await showChat(tester, ChatState.designPages.id);

      await sendFromComposer(tester, 'And the same in dark theme.');
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        bubbleRect(tester, 'And the same in dark theme.').top,
        greaterThanOrEqualTo(
          tester.getRect(onLine('Ending its turn, then pausing…')).bottom,
        ),
      );
    },
  );
}
