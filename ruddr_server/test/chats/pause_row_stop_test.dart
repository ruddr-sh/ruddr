import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A pause ends its agent's terminal (SPEC §21), as a relaunch's does
/// (§8.6): hc tells it finished, then removed. That end is the pause,
/// never a stop, so the rail's row never says its program exited, which
/// the app would keep as a line in the chat (the owner, K3, 2026-11-09).
void main() {
  withServerpod(
    'The row of a chat whose agent ends for a pause',
    (builder, _) {
      group(
        'Given an idle Claude chat reporting session "s-rail", whose row the app follows on the rail,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late List<ChatListRow> told;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            agent = await world.launch();
            final at = DateTime.now().toUtc().subtract(
              const Duration(seconds: 5),
            );
            final path = '${(await scratchFolder()).path}/chat.jsonl';
            await writeLines(path, [
              claudeReply('reply', 'Ready.', at, tokens: 40000),
              claudeTurnEnd('end', at),
            ]);
            await world.labelSession(agent.id, sessionId: 's-rail', path: path);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == at,
            );
            await world.status(agent.id, 'idle');
            told = [];
            final changes = world.list.changes.listen((event) {
              if (event.row case final row? when row.chatId == agent.chatId) {
                told.add(row);
              }
            });
            addTearDown(changes.cancel);
          });

          group('when you pause it,', () {
            setUpAll(() async {
              await world.pauses.pause(agent.chatId);
              // Its terminal gone and its chat paused: the last the rail
              // is told of it.
              await until(
                () =>
                    told.isNotEmpty &&
                    told.last.agentId == null &&
                    told.last.pausedAt != null,
              );
            });

            test('then no row the rail is told says its agent stopped.', () {
              expect(
                [for (final row in told) row.stopped],
                [
                  for (final _ in told) null,
                ],
              );
            });

            test('then its row says it paused, with no agent and no stop.', () {
              final row = world.list.rowOf(agent.chatId)!;
              expect(
                [row.pausedAt != null, row.agentId, row.stopped],
                [true, null, null],
              );
            });
          });
        },
      );

      group(
        'Given Claude launched under launch 1, reporting session "s-launch", in a turn, on a server whose launch is newer, its row followed on the rail,',
        () {
          late PauseWorld after;
          late AgentView old;
          late List<ChatListRow> told;

          setUpAll(() async {
            final before = await PauseWorld.start(builder);
            old = await claudeIn(before, session: 's-launch', state: 'working');
            asLaunchedUnder(before, old, 1);
            await before.close();
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            told = [];
            final changes = after.list.changes.listen((event) {
              if (event.row case final row? when row.chatId == old.chatId) {
                told.add(row);
              }
            });
            addTearDown(changes.cancel);
          });

          group(
            'when its turn ends, and it follows the launch for your "Go on.",',
            () {
              setUpAll(() async {
                after.terminals.status(old.id, 'done');
                await workFor(after, old);
                // Back in a terminal of its own: the last the rail is told.
                await until(
                  () =>
                      after.resumedAgentOf(old) != null &&
                      told.isNotEmpty &&
                      told.last.agentId == after.resumedAgentOf(old)!.id,
                  what: 'the rail told of its agent back',
                );
              });

              test('then no row the rail is told says its agent stopped.', () {
                expect(
                  [for (final row in told) row.stopped],
                  [
                    for (final _ in told) null,
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given a paused Claude chat, reporting session "s-replaced", whose next terminal exits before hc answers its run,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            old = await claudeIn(world, session: 's-replaced', state: 'idle');
            await world.pauses.pause(old.chatId);
            world.terminals.onRun = (address) {
              world.terminals.records[address]!
                ..['state'] = 'finished'
                ..['reason'] = 'exited'
                ..['exit_code'] = 1;
              world.terminals.push(address, 'finished', {
                'exit_code': 1,
                'reason': 'exited',
                'finished_ms': DateTime.now().millisecondsSinceEpoch,
              });
            };
            final answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              final result = await Future<Object?>.value(
                answer(method, params),
              );
              if (method == 'terminal.run') {
                // Its exit is in before hc's answer names it.
                final address = (result as Map)['address'] as String;
                await terminalEnds(world.agents, old.chatId, address)();
              }
              return result;
            };
          });

          group('when you resume it,', () {
            late AgentView replacement;

            setUpAll(() async {
              replacement = await world.agents.resume(old.chatId);
              await until(
                () => world.list.rowOf(old.chatId)?.stopped != null,
                what: 'its row\'s stop',
              );
            });

            test('then its row says that terminal\'s program exited.', () {
              final row = world.list.rowOf(old.chatId)!;
              expect(
                [row.agentId, row.stopped, row.pausedAt],
                [replacement.id, AgentStop.exited, null],
              );
            });

            test(
              'then its exit, code 1, needs you: its program failed on its own (S213).',
              () {
                final row = world.list.rowOf(old.chatId)!;
                expect(
                  world.list.stopNeedingYou(row)?.item,
                  'exited:${replacement.id}',
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
