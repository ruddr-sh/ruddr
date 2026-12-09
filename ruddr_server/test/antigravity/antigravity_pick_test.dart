import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';

/// Antigravity's Flash and Hydrogen, at low, medium and high.
const listed = '''
antigravity:
  models:
    Flash: gemini-3.8-flash
    Hydrogen: gemini-4-hydrogen
  efforts: [low, medium, high]
''';

/// An Antigravity chat's pick (S259, L274, L330;
/// AgentProgram.picksByRelaunch): a typed `/model` saves your default, and
/// its launch names the model with its effort, so a pick waits on its row
/// until its agent's rest, and then relaunches it there, its conversation
/// resumed on the pick, typing nothing into it; once it runs, one line
/// says it in the chat. Its resumed conversation's earlier steps name what
/// it ran on before, and the pick stands until a step written after the
/// relaunch names otherwise.
void main() {
  withServerpod('An Antigravity chat\'s pick', (builder, _) {
    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000010, its turn ended, idle, on a server listing Antigravity\'s Flash and Hydrogen,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000010',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'idle',
          );
        });

        group(
          'when you pick Hydrogen at medium, and its agent comes back ready, as hc tells it idle,',
          () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Hydrogen',
                effort: 'medium',
              );
              await until(() => world.runsOf(agent.chatId).length == 2);
              await until(
                () =>
                    (world.agents.agentOf(agent.chatId)?.id ?? agent.id) !=
                    agent.id,
              );
              await world.status(
                world.agents.agentOf(agent.chatId)!.id,
                'idle',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              await rowRead(
                world.list,
                agent.chatId,
                (row) => row.runsOn?.model == 'Hydrogen' && row.pick == null,
                what: 'its row to run on its pick, none waiting',
              );
              row = world.list.rowOf(agent.chatId);
            });

            test('then nothing is typed into its agent.', () {
              expect(world.typedInto(agent.id), isEmpty);
            });

            test(
              'then hc ran it again, resuming its conversation on Hydrogen\'s medium slug.',
              () {
                final runs = world.runsOf(agent.chatId);

                expect(runs, hasLength(2));
                expect(
                  runs.last.skipWhile((word) => word != '--model').toList(),
                  [
                    '--model',
                    'gemini-4-hydrogen-medium',
                    '--conversation',
                    'c0ffee00-0000-4000-8000-000000000010',
                  ],
                );
              },
            );

            test('then its chat\'s line says Hydrogen · medium from here.', () {
              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, 'Hydrogen', 'medium'),
              ]);
            });

            test(
              'then its row runs on Hydrogen · medium, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('Hydrogen', 'medium', null),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000011, hc saying it works, on a server listing Antigravity\'s Flash and Hydrogen,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000011',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'working',
          );
        });

        group('when you pick Hydrogen at medium,', () {
          late ChatListRow? row;

          setUpAll(() async {
            await world.picks!.pick(
              agent.chatId,
              model: 'Hydrogen',
              effort: 'medium',
            );
            row = world.list.rowOf(agent.chatId);
          });

          test(
            'then its row carries Hydrogen · medium waiting, and still runs on Flash · low.',
            () {
              expect(
                (
                  row?.pick?.model,
                  row?.pick?.effort,
                  row?.runsOn?.model,
                  row?.runsOn?.effort,
                ),
                ('Hydrogen', 'medium', 'Flash', 'low'),
              );
            },
          );

          test('then hc ran it once only: no relaunch while it works.', () {
            expect(world.runsOf(agent.chatId), hasLength(1));
          });
        });
      },
    );

    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000012, hc saying it works, picked to run on Hydrogen at medium,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000012',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'working',
          );
          await world.picks!.pick(
            agent.chatId,
            model: 'Hydrogen',
            effort: 'medium',
          );
        });

        test(
          'when its turn ends, '
          'then hc runs it again, resuming its conversation on Hydrogen\'s medium slug, typing nothing into it.',
          () async {
            final ended = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, agent), [
              antigravityStep(2, 'USER_INPUT', ended, content: 'Go on'),
              antigravityStep(
                3,
                'PLANNER_RESPONSE',
                ended,
                content: 'Went on.',
                model: 'gemini-3.8-flash-low',
              ),
            ]);
            await world.status(agent.id, 'idle');
            await until(() => world.runsOf(agent.chatId).length == 2);

            expect(
              world
                  .runsOf(agent.chatId)
                  .last
                  .skipWhile(
                    (word) => word != '--model',
                  ),
              [
                '--model',
                'gemini-4-hydrogen-medium',
                '--conversation',
                'c0ffee00-0000-4000-8000-000000000012',
              ],
            );
            expect(world.typedInto(agent.id), isEmpty);
          },
        );
      },
    );

    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000330, whose steps name it ran on gemini-3.8-flash-low, idle, picked to run on Hydrogen at medium and relaunched there, resuming its conversation, ready,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000330',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'idle',
          );
          final path = transcriptOf(world, agent);
          await world.picks!.pick(
            agent.chatId,
            model: 'Hydrogen',
            effort: 'medium',
          );
          await until(() => world.runsOf(agent.chatId).length == 2);
          await until(
            () =>
                (world.agents.agentOf(agent.chatId)?.id ?? agent.id) !=
                agent.id,
          );
          // Its launch labels the conversation it resumes.
          await world.labelSession(
            world.agents.agentOf(agent.chatId)!.id,
            sessionId: 'c0ffee00-0000-4000-8000-000000000330',
            path: path,
            source: 'resume',
          );
          await world.status(world.agents.agentOf(agent.chatId)!.id, 'idle');
          await until(() => world.agents.pickLinesOf(agent.chatId).isNotEmpty);
        });

        test(
          'when it\'s paused, before its agent wrote a step since its relaunch, '
          'then it still runs on Hydrogen · medium, never the Flash · low its earlier step names.',
          () async {
            await world.pauses.pause(agent.chatId);

            final runsOn = world.agents.runsOnOf(agent.chatId);
            expect((runsOn?.model, runsOn?.effort), ('Hydrogen', 'medium'));
          },
        );
      },
    );

    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000331, whose steps name it ran on gemini-3.8-flash-low, idle, picked to run on Hydrogen at medium and relaunched there, resuming its conversation, ready, and the server restarted before its agent wrote a step,',
      () {
        late PauseWorld after;
        late AgentView agent;

        setUpAll(() async {
          final before = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            before,
            session: 'c0ffee00-0000-4000-8000-000000000331',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'idle',
          );
          final path = transcriptOf(before, agent);
          await before.picks!.pick(
            agent.chatId,
            model: 'Hydrogen',
            effort: 'medium',
          );
          await until(() => before.runsOf(agent.chatId).length == 2);
          await until(
            () =>
                (before.agents.agentOf(agent.chatId)?.id ?? agent.id) !=
                agent.id,
          );
          // Its launch labels the conversation it resumes.
          await before.labelSession(
            before.agents.agentOf(agent.chatId)!.id,
            sessionId: 'c0ffee00-0000-4000-8000-000000000331',
            path: path,
            source: 'resume',
          );
          await before.status(before.agents.agentOf(agent.chatId)!.id, 'idle');
          await until(
            () => before.agents.pickLinesOf(agent.chatId).isNotEmpty,
          );
          await before.close();
          after = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
            core: before.core,
            terminals: before.terminals,
          );
          await until(() => after.agents.agentOf(agent.chatId) != null);
        });

        test(
          'when it\'s paused, '
          'then it still runs on Hydrogen · medium, never the Flash · low its earlier step names.',
          () async {
            await after.pauses.pause(agent.chatId);

            final runsOn = after.agents.runsOnOf(agent.chatId);
            expect((runsOn?.model, runsOn?.effort), ('Hydrogen', 'medium'));
          },
        );
      },
    );

    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000385, its turn ended, idle, '
      'and your pick of Hydrogen at medium, whose relaunch couldn\'t run, a file standing where its folder of rules goes,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late File standing;

        setUp(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000385',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'idle',
          );
          final folder = '${world.agents.rulesFolders}/${agent.chatId}';
          await Directory(folder).delete(recursive: true);
          standing = await File(folder).writeAsString('');
          await world.picks!.pick(
            agent.chatId,
            model: 'Hydrogen',
            effort: 'medium',
          );
          await world.agents.until(
            agent.chatId,
            (record) => record.stand is m.Paused,
          );
        });

        tearDown(() => world.close());

        test(
          'when the file goes and you resume it, '
          'then its agent runs again on Hydrogen at medium, with its folder of rules (S385).',
          () async {
            await standing.delete();
            await world.agents.resume(agent.chatId);

            expect(
              world.runsOf(agent.chatId).last,
              containsAllInOrder([
                '--add-dir',
                standing.path,
                '--model',
                'gemini-4-hydrogen-medium',
              ]),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
