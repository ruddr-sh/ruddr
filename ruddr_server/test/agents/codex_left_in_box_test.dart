import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/sends.dart' show fateOnce;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_boxes.dart';
import 'support/agent_chat.dart';

/// A command Codex doesn't know stays in its box (S752's probe of 0.180.0:
/// "Unrecognized command '/foo'"), and what's typed next would join it. It
/// goes by the rule of Claude's box (S335): Not sent, and yours after it is
/// refused while the box holds it. A skill or a file that ends a message opens
/// a list there, which would take its Enter: a space after it closes the list.
void main() {
  withServerpod(
    'A command Codex keeps in its box',
    (builder, _) {
      group(
        'Given a resting Codex chat, which keeps "/foo", no command of its own, in its box,',
        () {
          late AgentChat world;
          late List<String> typed;

          /// What refused "Go on.", sent to it with the id [sendId]; null for
          /// none (mechanics only).
          Future<String?> refusalOfGoOn(String sendId) async {
            try {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Go on.',
                sendId: sendId,
              );
              return null;
            } on AgentException catch (error) {
              return error.message;
            }
          }

          setUp(() async {
            world = await agentChat(
              builder,
              AgentKind.codex,
              state: 'idle',
              session: 's752-kept-${DateTime.now().microsecondsSinceEpoch}',
              pasteHold: const Duration(milliseconds: 600),
            );
            typed = [];
            final terminals = world.chats.terminals;
            terminals.screens[world.agent.id] = codexScreen('');
            terminals.answeringSend = (terminal, text) {
              typed.add(text);
              terminals.screens[terminal] = codexScreen(
                text == '/foo' ? '/foo' : '',
              );
            };
          });

          test(
            'when you send it "/foo", '
            'then the app is told it wasn\'t sent.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                '/foo',
                sendId: 'app-1',
              );
              final fate = await fateOnce(
                world.chats,
                'app-1',
                SendFateKind.none,
              );

              expect(fate.kind, SendFateKind.none);
            },
          );

          test(
            'when you send it "/foo", '
            'then it rests.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                '/foo',
                sendId: 'app-2',
              );
              await world.chats.agents.until(
                world.agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(
                world.chats.agents.recordOf(world.agent.chatId)?.phase,
                m.AgentPhase.resting,
              );
            },
          );

          test(
            'when you send it "/foo", then "Go on.", '
            'then "Go on." is refused, saying what the box holds.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                '/foo',
                sendId: 'app-3',
              );
              await fateOnce(world.chats, 'app-3', SendFateKind.none);
              final refusal = await refusalOfGoOn('app-4');

              expect(
                refusal,
                'Codex\'s box still holds your message that wasn\'t sent: send '
                'it again, or clear it in its terminal',
              );
            },
          );

          test(
            'when you send it "/foo", clear its box in its terminal and send "Go on.", '
            'then "Go on." goes in by itself.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                '/foo',
                sendId: 'app-5',
              );
              await fateOnce(world.chats, 'app-5', SendFateKind.none);
              world.chats.terminals.screens[world.agent.id] = codexScreen('');
              final refusal = await refusalOfGoOn('app-6');

              expect([refusal, typed.last], [null, 'Go on.']);
            },
          );
        },
      );

      Future<AgentChat> withCompletion({
        required String word,
        required String kept,
        required List<String> delivered,
      }) async {
        final world = await agentChat(
          builder,
          AgentKind.codex,
          state: 'idle',
          session: 's752-lists-${DateTime.now().microsecondsSinceEpoch}',
          pasteHold: const Duration(milliseconds: 600),
        );
        final terminals = world.chats.terminals;
        terminals.screens[world.agent.id] = codexScreen('');
        terminals.answeringSend = (terminal, text) {
          if (text.endsWith(word)) {
            terminals.screens[terminal] = codexScreen(kept);
            return;
          }
          delivered.add(text.trimRight());
          terminals.screens[terminal] = codexScreen('');
        };
        return world;
      }

      group(
        'Given a resting Codex chat where Enter would pick the skill "\$tide" and leave it in the box,',
        () {
          late AgentChat world;
          late List<String> delivered;

          setUp(() async {
            delivered = [];
            world = await withCompletion(
              word: r'$tide',
              kept: r'$tide',
              delivered: delivered,
            );
          });

          test(
            'when you send it "\$tide" alone, '
            'then Codex submits the skill and clears its box.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                r'$tide',
                sendId: 'app-7',
              );

              expect(delivered, [r'$tide']);
              expect(
                world.chats.terminals.screens[world.agent.id],
                codexScreen(''),
              );
            },
          );
        },
      );

      group(
        'Given a resting Codex chat where Enter would pick "@harbor.md" and leave "Read harbor.md" in the box,',
        () {
          late AgentChat world;
          late List<String> delivered;

          setUp(() async {
            delivered = [];
            world = await withCompletion(
              word: '@harbor.md',
              kept: 'Read harbor.md',
              delivered: delivered,
            );
          });

          test(
            'when you send it "Read @harbor.md", '
            'then Codex submits the prompt and clears its box.',
            () async {
              await world.chats.agents.sendToChat(
                world.agent.chatId,
                'Read @harbor.md',
                sendId: 'app-8',
              );

              expect(delivered, ['Read @harbor.md']);
              expect(
                world.chats.terminals.screens[world.agent.id],
                codexScreen(''),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
