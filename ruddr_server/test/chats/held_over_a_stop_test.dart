import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/pull_world.dart' show claudeScreen;
import '../agents/support/timer_gate.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/cut_reads.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeTurnEnd;
import 'support/held_stops.dart';
import 'support/pause_chats.dart' show noEarlierChats;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart' show claudeIn;

/// What the server holds for an agent as it stops goes in once it's back,
/// however far its typing came (S938): refused by the stop, about to be asked of
/// hc, or, by a server that's killed, asked of nobody, or refused by hc with
/// nothing written after. It waits for no later rest of its agent, which one at
/// rest may never have. What hc was asked to type is never typed again.
void main() {
  withServerpod(
    'What is held as the server stops',
    (builder, _) {
      late HeldWrites writes;
      late List<String> typed;

      setUp(() async {
        await noEarlierChats(builder);
        writes = HeldWrites(builder);
      });

      Future<PauseWorld> server({
        Duration settleAfter = const Duration(seconds: 10),
        DateTime Function()? now,
      }) async {
        final world = await PauseWorld.start(
          builder,
          agentSessions: writes.call,
          settleAfter: settleAfter,
          now: now,
        );
        typed = typedBy(world.terminals);
        return world;
      }

      /// The server started again, on the hc that [before] left.
      Future<PauseWorld> startsAgain(PauseWorld before) => PauseWorld.start(
        builder,
        core: before.core,
        terminals: before.terminals,
      );

      /// Waits until hc typed [count], in [typed] (mechanics only).
      Future<void> untilTyped(int count) =>
          until(() => typed.length >= count, what: '$count typed');

      group(
        'Given your "Fix the parser." for an agent that has just come up, its typing refused as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await stopsRefusing(
              before,
              agent,
              writes: writes,
              rows: [('Fix the parser.', HeldState.waiting)],
            );
          });

          test(
            'when the server starts again, '
            'then it goes in (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['Fix the parser.']);
            },
          );

          test(
            'when the server starts again and you send "Then its tests.", '
            'then both go in once, in the order you sent them (S938).',
            () async {
              final after = await startsAgain(before);
              await after.agents.sendToChat(agent.chatId, 'Then its tests.');
              await untilTyped(2);

              expect(typed, ['Fix the parser.', 'Then its tests.']);
            },
          );

          test(
            'when its agent is at work as the server starts again, '
            'then it goes in (S938).',
            () async {
              before.terminals.status(agent.id, 'working');
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['Fix the parser.']);
            },
          );

          test(
            'when its agent ended while no server ran, and the server starts again, '
            'then it\'s Not sent, and goes in nowhere (S938).',
            () async {
              before.terminals.exit(agent.id);
              final after = await startsAgain(before);
              List<String?> notSent() => [
                for (final item in after.agents.heldOf(agent.chatId))
                  if (item.notSent != null) item.text,
              ];
              await until(
                () => notSent().isNotEmpty,
                what: 'its message Not sent',
              );

              expect(
                [...notSent(), ...typed],
                ['Fix the parser.'],
              );
            },
          );
        },
      );

      group(
        'Given your "Fix the parser." for an agent that has just come up, the server asked to end,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
          });

          test(
            'when its agent is ready for it before the server is gone, and the server starts again, '
            'then the next server alone types it, once (S983).',
            () async {
              late List<String> typedByFirst;
              await withReadsCut(() async {
                await before.status(agent.id, 'idle');
                // Its turn to go in comes: typed, or left for the next start.
                await until(
                  () =>
                      typed.isNotEmpty ||
                      before.logLines.any(
                        (line) => line.contains('wait for the next start'),
                      ),
                  what: 'its message typed, or left',
                );
                typedByFirst = [...typed];
                await before.close();
              });
              await startsAgain(before);
              await untilTyped(1);

              expect(
                [typedByFirst, typed],
                [
                  <String>[],
                  ['Fix the parser.'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given your "Fix the parser." for an agent that has just come up, the server stopped as it was about to type it,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await stopsAsking(before, agent, writes: writes);
          });

          test(
            'when the server starts again, '
            'then it goes in (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['Fix the parser.']);
            },
          );

          test(
            'when the server starts again and you send "Then its tests.", '
            'then both go in once, in the order you sent them (S938).',
            () async {
              final after = await startsAgain(before);
              await after.agents.sendToChat(agent.chatId, 'Then its tests.');
              await untilTyped(2);

              expect(typed, ['Fix the parser.', 'Then its tests.']);
            },
          );
        },
      );

      group(
        'Given your "Fix the parser." for an agent that has just come up, the server killed as it was about to type it,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await killedAsking(
              before,
              agent,
              writes: writes,
              comes: () => before.status(agent.id, 'idle'),
              rows: [('Fix the parser.', HeldState.going)],
            );
          });

          test(
            'when the server starts again, '
            'then it goes in (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['Fix the parser.']);
            },
          );

          test(
            'when the server starts again and you send "Then its tests.", '
            'then both go in once, in the order you sent them (S938).',
            () async {
              final after = await startsAgain(before);
              await after.agents.sendToChat(agent.chatId, 'Then its tests.');
              await untilTyped(2);

              expect(typed, ['Fix the parser.', 'Then its tests.']);
            },
          );
        },
      );

      group(
        'Given your "Fix the parser." for an agent that has just come up, hc refused it, and the server killed before it had it wait again,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await killedRefused(
              before,
              agent,
              writes: writes,
              rows: [('Fix the parser.', HeldState.going)],
            );
          });

          test(
            'when the server starts again, '
            'then it goes in (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['Fix the parser.']);
            },
          );

          test(
            'when the server starts again and you send "Then its tests.", '
            'then both go in once, in the order you sent them (S938).',
            () async {
              final after = await startsAgain(before);
              await after.agents.sendToChat(agent.chatId, 'Then its tests.');
              await untilTyped(2);

              expect(typed, ['Fix the parser.', 'Then its tests.']);
            },
          );
        },
      );

      group(
        'Given another agent\'s "Merge it." sent straight to a Claude at rest, its box empty, hc\'s answer lost and nothing of it typed, the server killed as it was about to type it again, and its box not to be read since,',
        () {
          late PauseWorld before;

          setUp(() async {
            // Its clock stands, so its look for the words waits for the test.
            final look = TimerGate(const Duration(hours: 3));
            final at = DateTime.now();
            before = await look.run(
              () => server(settleAfter: look.delay, now: () => at),
            );
            final agent = await claudeIn(
              before,
              session: 'held-again',
              state: 'idle',
            );
            before.terminals.screens[agent.id] = claudeScreen('');
            nextUnsure(before.core, typing, does: false);
            await look.run(
              () => before.agents.sendToChat(
                agent.chatId,
                'Merge it.',
                caller: 't7',
              ),
            );
            await killedAsking(
              before,
              agent,
              writes: writes,
              comes: () async {
                await until(() => look.pending, what: 'its look for the words');
                look.fire();
              },
              rows: [('Merge it.', HeldState.going)],
              // Its first ask names the same message.
              before: (ask) =>
                  ask.what == m.Typing.message &&
                  ask.phase == m.AskPhase.pulled &&
                  ask.held != null,
            );
            before.terminals.screens.remove(agent.id);
          });

          test(
            'when the server starts again, '
            'then it goes in once (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['<hc from="t7">Merge it.</hc>']);
            },
          );
        },
      );

      group(
        'Given your "First" and "Second" for an agent that has just come up, their typing refused as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.sendToChat(agent.chatId, 'First');
            await before.agents.sendToChat(agent.chatId, 'Second');
            await stopsRefusing(
              before,
              agent,
              writes: writes,
              rows: [
                ('First', HeldState.waiting),
                ('Second', HeldState.waiting),
              ],
            );
          });

          test(
            'when the server starts again, '
            'then both go in, in the order you sent them (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(2);

              expect(typed, ['First', 'Second']);
            },
          );
        },
      );

      group(
        'Given another agent\'s "The parser is mended." for an agent that has just come up, its typing refused as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            final other = await before.launch();
            await before.agents.sendToChat(
              agent.chatId,
              'The parser is mended.',
              caller: other.id,
            );
            await stopsRefusing(
              before,
              agent,
              writes: writes,
              rows: [('The parser is mended.', HeldState.waiting)],
            );
          });

          test(
            'when the server starts again, '
            'then it goes in (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, [contains('The parser is mended.')]);
            },
          );
        },
      );

      group(
        'Given Ruddr\'s own "Main moved on." for an agent that has just come up, its typing refused as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            await before.agents.keepFirstWith(agent.chatId, [
              'Main moved on.',
            ], (_, _) async {});
            await stopsRefusing(
              before,
              agent,
              writes: writes,
              rows: [('Main moved on.', HeldState.waiting)],
            );
          });

          test(
            'when the server starts again, '
            'then it goes in (S938).',
            () async {
              await startsAgain(before);
              await untilTyped(1);

              expect(typed, ['Main moved on.']);
            },
          );
        },
      );

      group(
        'Given your "Fix the parser." typed into an agent that has just come up, the server killed before hc answered it,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUp(() async {
            before = await server();
            agent = await before.launch();
            final path = '${(await scratchFolder()).path}/held-typed.jsonl';
            await writeLines(path, []);
            await before.labelSession(
              agent.id,
              sessionId: 'held-typed',
              path: path,
            );
            await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await killedTyped(
              before,
              agent,
              writes: writes,
              rows: [('Fix the parser.', HeldState.going)],
            );
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('held-typed-1', 'Fix the parser.', at),
              claudeTurnEnd('held-typed-end', at),
            ]);
          });

          test(
            'when the server starts again and you send "Then its tests.", '
            'then the first isn\'t typed again (S938).',
            () async {
              final after = await startsAgain(before);
              await after.agents.sendToChat(agent.chatId, 'Then its tests.');
              await untilTyped(2);

              expect(typed, ['Fix the parser.', 'Then its tests.']);
            },
          );
        },
      );
    },
    // Each scenario's servers write from their own sessions.
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
