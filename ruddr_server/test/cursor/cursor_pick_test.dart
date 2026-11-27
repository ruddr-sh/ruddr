import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';

/// Cursor's Luna and Sol, at low, medium and high.
const listed = '''
cursor:
  models:
    Luna: gpt-5.6-luna
    Sol: gpt-5.6-sol
  efforts: [low, medium, high]
''';

/// A Cursor chat's pick (S187; AgentProgram.picksByRelaunch): Cursor's
/// `/model` takes no effort, and its launch names both, so a pick waits
/// on its row until its agent's rest, and then relaunches it there, its
/// chat resumed on the pick, typing nothing into it; once it runs, one
/// line says it in the chat.
void main() {
  withServerpod('A Cursor chat\'s pick', (builder, _) {
    group(
      'Given a Cursor chat on Luna · low, reporting chat c0ffee00-0000-4000-8000-000000000010, its turn ended, idle, on a server listing Cursor\'s Luna and Sol,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await cursorIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000010',
            model: 'gpt-5.6-luna',
            effort: 'low',
            state: 'idle',
          );
        });

        group(
          'when you pick Sol at medium, and its agent comes back ready as Cursor\'s first title tells it,',
          () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Sol',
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
                (row) => row.runsOn?.model == 'Sol' && row.pick == null,
                what: 'its row to run on its pick, none waiting',
              );
              row = world.list.rowOf(agent.chatId);
            });

            test('then nothing is typed into its agent.', () {
              expect(world.typedInto(agent.id), isEmpty);
            });

            test(
              'then hc ran it again, resuming its chat on Sol\'s medium slug.',
              () {
                final runs = world.runsOf(agent.chatId);

                expect(runs, hasLength(2));
                expect(
                  runs.last.skipWhile((word) => word != '--model').toList(),
                  [
                    '--model',
                    'gpt-5.6-sol-medium',
                    '--resume',
                    'c0ffee00-0000-4000-8000-000000000010',
                  ],
                );
              },
            );

            test('then its chat\'s line says Sol · medium from here.', () {
              expect(said(world.agents.pickLinesOf(agent.chatId)), [
                (ChatItemKind.runsOn, 'Sol', 'medium'),
              ]);
            });

            test(
              'then its row runs on Sol · medium, with no pick waiting.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('Sol', 'medium', null),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Cursor chat on Luna · low, reporting chat c0ffee00-0000-4000-8000-000000000011, hc saying it works, on a server listing Cursor\'s Luna and Sol,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await cursorIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000011',
            model: 'gpt-5.6-luna',
            effort: 'low',
            state: 'working',
          );
        });

        group('when you pick Sol at medium,', () {
          late ChatListRow? row;

          setUpAll(() async {
            await world.picks!.pick(
              agent.chatId,
              model: 'Sol',
              effort: 'medium',
            );
            row = world.list.rowOf(agent.chatId);
          });

          test(
            'then its row carries Sol · medium waiting, and still runs on Luna · low.',
            () {
              expect(
                (
                  row?.pick?.model,
                  row?.pick?.effort,
                  row?.runsOn?.model,
                  row?.runsOn?.effort,
                ),
                ('Sol', 'medium', 'Luna', 'low'),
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
      'Given a Cursor chat on Luna · low, reporting chat c0ffee00-0000-4000-8000-000000000012, hc saying it works, picked to run on Sol at medium,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await cursorIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000012',
            model: 'gpt-5.6-luna',
            effort: 'low',
            state: 'working',
          );
          await world.picks!.pick(
            agent.chatId,
            model: 'Sol',
            effort: 'medium',
          );
        });

        test(
          'when its turn ends, '
          'then hc runs it again, resuming its chat on Sol\'s medium slug, typing nothing into it.',
          () async {
            final ended = DateTime.now().toUtc().toIso8601String();
            await appendLines(transcriptOf(world, agent), [
              jsonEncode({
                'type': 'userText',
                'id': 'next',
                'at': ended,
                'text': 'Go on',
              }),
              jsonEncode({'type': 'turnEnded', 'id': 'went-end', 'at': ended}),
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
                'gpt-5.6-sol-medium',
                '--resume',
                'c0ffee00-0000-4000-8000-000000000012',
              ],
            );
            expect(world.typedInto(agent.id), isEmpty);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
