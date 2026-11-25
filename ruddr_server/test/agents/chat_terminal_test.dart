import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/terminal_watch.dart';

/// A chat's live terminal (S142; shell.md, The agent's live terminal):
/// its live agent's terminal, which hc is asked to watch only, never
/// typing into it or resizing it; a chat with no live agent, or none at
/// all, refused.
void main() {
  withServerpod('A chat\'s live terminal', (sessionBuilder, _) {
    group(
      'Given a working Claude chat whose agent\'s terminal shows "ready" to a viewer,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.status(agent.id, 'working');
          world.core.afterReply['terminal.attach'] = [
            HcFrame(
              FakeTerminals.attachChannel,
              HcFrameKind.data,
              utf8.encode('ready'),
            ),
          ];
        });

        group('when the app watches the chat\'s live terminal,', () {
          late TerminalWatch watch;

          setUp(() async {
            watch = TerminalWatch(
              (drawn) => world.agents.terminal(agent.chatId, drawn),
            );
            addTearDown(watch.close);
            await watch.untilOutputHas('ready');
          });

          test('then it gets "ready".', () {
            expect(watch.text, 'ready');
          });

          test(
            'then hc is asked to watch its agent\'s terminal, only watching: never typing into it or resizing it.',
            () {
              expect(
                [
                  for (final (method, params) in world.core.calls)
                    if (method == 'terminal.attach')
                      (params['terminal'], params['observe']),
                ],
                [(agent.id, true)],
              );
            },
          );
        });
      },
    );

    group('Given a Claude chat whose agent\'s terminal ended,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.exit(agent.id);
        await until(
          () => world.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
        );
      });

      test(
        'when the app watches the chat\'s live terminal, '
        'then it is refused as stopped, and hc is asked to watch nothing.',
        () async {
          final watch = TerminalWatch(
            (drawn) => world.agents.terminal(agent.chatId, drawn),
          );
          final error = await untilDone(watch.ended, 'the refusal');

          expect(
            [
              (error! as AgentException).kind,
              [
                for (final (method, _) in world.core.calls)
                  if (method == 'terminal.attach') method,
              ],
            ],
            [AgentErrorKind.stopped, isEmpty],
          );
        },
      );
    });

    group('Given no chat 999999,', () {
      late ChatWorld world;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
      });

      test(
        'when the app watches its live terminal, '
        'then it is refused as not found.',
        () async {
          final watch = TerminalWatch(
            (drawn) => world.agents.terminal(999999, drawn),
          );
          final error = await untilDone(watch.ended, 'the refusal');

          expect((error! as AgentException).kind, AgentErrorKind.notFound);
        },
      );
    });
    // Its records move one at a time per chat, each stored in a
    // transaction, two chats' at once (S168).
  }, rollbackDatabase: RollbackDatabase.disabled);
}
