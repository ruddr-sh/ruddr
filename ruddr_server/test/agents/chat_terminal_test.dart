import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/live_terminal.dart'
    show terminalHistory;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/terminal_watch.dart';

/// A chat's live terminal (S142; shell.md, The agent's live terminal):
/// its live agent's terminal, which hc is asked to watch only, never
/// typing into it or resizing it; one whose agent's program ended, its last
/// screen and its end (A627); no chat at all, refused.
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

        group(
          'when the app watches the chat\'s live terminal from a view of 90 × 30,',
          () {
            late TerminalWatch watch;

            setUp(() async {
              watch = TerminalWatch.sized(
                (view) => world.agents.sizedTerminal(agent.chatId, view),
              )..size(90, 30);
              addTearDown(watch.close);
              await watch.untilOutputHas('ready');
            });

            test(
              'then hc is asked to size its agent\'s terminal at 90 × 30, and then to watch it with hc\'s history.',
              () {
                expect(
                  [
                    for (final (method, params) in world.core.calls)
                      if (method == 'terminal.attach')
                        params['observe'] == false
                            ? (
                                params['terminal'],
                                'sizes at',
                                params['cols'],
                                params['rows'],
                              )
                            : (
                                params['terminal'],
                                'watches with history',
                                params['history'],
                              ),
                  ],
                  [
                    (agent.id, 'sizes at', 90, 30),
                    (agent.id, 'watches with history', terminalHistory),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group('Given a Claude chat whose agent\'s terminal ended,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.screens[agent.id] = 'all done';
        world.terminals.exit(agent.id, exitCode: 3);
        await until(
          () => world.list.rowOf(agent.chatId)?.stopped == AgentStop.exited,
        );
      });

      test(
        'when the app watches the chat\'s live terminal, '
        'then it gets its last screen and its end, and hc is asked to watch nothing.',
        () async {
          final watch = TerminalWatch(
            (drawn) => world.agents.terminal(agent.chatId, drawn),
          );
          final error = await untilDone(watch.ended, 'the end');

          final end = watch.events.last;
          expect(error, isNull);
          expect(watch.text, contains('all done'));
          expect(
            (end.kind, end.reason, end.exitCode),
            (TerminalEventKind.ended, 'exited', 3),
          );
          expect([
            for (final (method, _) in world.core.calls)
              if (method == 'terminal.attach') method,
          ], isEmpty);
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
