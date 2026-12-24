import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/model_reads.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart'
    show agentError, failureOf, teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// models.yaml naming Claude's Opus 5.5 Opus, beside the models Claude's
/// kit lists.
const named = 'claude:\n  models:\n    Opus: claude-opus-5-5\n';

/// A model that takes no effort, picked (S324; picker.md, *Effort*: a
/// model that takes none shows no slider, and its pick types its model
/// alone): Claude's Haiku 4.5, whose list holds no effort, is picked with
/// none, typed `/model <id>` alone, and the chat runs on it, its words its
/// model alone; an effort for it is refused, and a model with efforts still
/// types both commands. Claude's status line names a model that takes none
/// with no effort, its effort's label gone, as StatusLines labels it.
void main() {
  /// The server's lists, Claude's models as Claude's kit recorded them
  /// (L274), Haiku 4.5's with no effort, with models.yaml's [text].
  Future<ModelLists> listedByClaude(String text) async {
    final reads = ModelReads(
      programs: {
        AgentKind.claude: Player(
          Kit.named('claude'),
        ).programTaking('models.jsonl'),
      },
    );
    addTearDown(reads.close);
    await reads.read(AgentKind.claude);
    final path = '${(await scratchFolder()).path}/models.yaml';
    await File(path).writeAsString(text);
    return ModelLists(path: path, reads: reads);
  }

  withServerpod(
    'A model that takes no effort, picked',
    (builder, _) {
      group(
        'Given a Claude chat on Opus · high, reporting session "s324-to-haiku", its turn ended, idle, '
        'and a server listing Claude\'s models as its kit recorded them, Haiku 4.5 with no effort, '
        'and its Claude naming on its status line the model /model sets, Haiku 4.5 with no effort,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listedByClaude(named),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's324-to-haiku',
              model: 'claude-opus-5-5',
              effort: 'high',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            takesPicks(
              world,
              agent,
              takingNoEffort: {'claude-haiku-4-5-20251001'},
            );
          });

          group('when you pick Haiku 4.5 with no effort,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Haiku 4.5',
                effort: '',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed /compact, then /model claude-haiku-4-5-20251001 alone.',
              () {
                expect(world.typedInto(agent.id), [
                  '/compact',
                  '/model claude-haiku-4-5-20251001',
                ]);
              },
            );

            test(
              'then its row runs on Haiku 4.5 with no effort, and no pick waits.',
              () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                  ('Haiku 4.5', '', null),
                );
              },
            );

            test(
              'then its chat\'s line says Haiku 4.5 from here, with no effort.',
              () {
                expect(said(world.agents.pickLinesOf(agent.chatId)), [
                  (ChatItemKind.runsOn, 'Haiku 4.5', ''),
                ]);
              },
            );

            test(
              'then its chat keeps claude-haiku-4-5-20251001 with no effort for its resumes.',
              () {
                final chat = world.chatOf(agent.chatId);

                expect(
                  (chat.model, chat.effort),
                  ('claude-haiku-4-5-20251001', ''),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat on Opus · high, reporting session "s324-haiku-high", its turn ended, idle, '
        'and a server listing Claude\'s models as its kit recorded them, Haiku 4.5 with no effort,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listedByClaude(named),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's324-haiku-high',
              model: 'claude-opus-5-5',
              effort: 'high',
              state: 'idle',
            );
          });

          group('when you pick Haiku 4.5 at high,', () {
            Object? refused;

            setUpAll(() async {
              refused = await failureOf(
                () => world.picks!.pick(
                  agent.chatId,
                  model: 'Haiku 4.5',
                  effort: 'high',
                ),
              );
            });

            test(
              'then it\'s refused: Haiku 4.5 takes no effort, so it\'s picked with none.',
              () {
                expect(
                  refused,
                  agentError(
                    AgentErrorKind.invalid,
                    'Haiku 4.5 takes no effort: pick it with none, not high',
                  ),
                );
              },
            );

            test(
              'then no pick waits, and nothing is typed into its agent.',
              () {
                expect(
                  [
                    world.list.rowOf(agent.chatId)?.pick,
                    world.typedInto(agent.id),
                  ],
                  [null, isEmpty],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat on Haiku 4.5, reporting session "s324-from-haiku", its turn ended, idle, its status line naming no effort, '
        'and a server listing Claude\'s models as its kit recorded them, Opus 5.6 at low to max, '
        'and its Claude naming on its status line the model /model sets and the effort /effort sets,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listedByClaude(named),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's324-from-haiku',
              model: 'claude-haiku-4-5-20251001',
              state: 'idle',
            );
            await statusLine(
              world,
              agent,
              model: 'claude-haiku-4-5-20251001',
              effort: '',
            );
            takesPicks(
              world,
              agent,
              takingNoEffort: {'claude-haiku-4-5-20251001'},
            );
          });

          group('when you pick Opus at high,', () {
            late ChatListRow? row;

            setUpAll(() async {
              await world.picks!.pick(
                agent.chatId,
                model: 'Opus',
                effort: 'high',
              );
              await until(
                () => world.agents.pickLinesOf(agent.chatId).isNotEmpty,
              );
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its agent is typed /compact, then /model claude-opus-5-6, then /effort high, back to back.',
              () {
                expect(world.typedInto(agent.id), [
                  '/compact',
                  '/model claude-opus-5-6',
                  '/effort high',
                ]);
              },
            );

            test('then its row runs on Opus · high.', () {
              expect(
                (row?.runsOn?.model, row?.runsOn?.effort),
                ('Opus', 'high'),
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "s324-paused", paused, '
        'and a server listing Claude\'s models as its kit recorded them, Haiku 4.5 with no effort, '
        'and the chat picked to run on Haiku 4.5 with no effort,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listedByClaude(named),
              picking: picking,
            );
            (paused, _) = await world.pausedChat('s324-paused');
            await world.picks!.pick(
              paused.chatId,
              model: 'Haiku 4.5',
              effort: '',
            );
          });

          group('when you resume it,', () {
            setUpAll(() async {
              await world.agents.resume(paused.chatId);
              await world.readyResumed(paused);
              await until(
                () => world.agents.pickLinesOf(paused.chatId).isNotEmpty,
              );
            });

            test(
              'then its resume\'s command runs it on claude-haiku-4-5-20251001, naming no effort.',
              () {
                final command = world.runsOf(paused.chatId).last;

                expect(
                  [
                    command.contains('--effort'),
                    command.sublist(command.indexOf('--model'))..length = 2,
                  ],
                  [
                    false,
                    ['--model', 'claude-haiku-4-5-20251001'],
                  ],
                );
              },
            );

            test(
              'then its chat\'s line says Haiku 4.5 from here, with no effort.',
              () {
                expect(said(world.agents.pickLinesOf(paused.chatId)), [
                  (ChatItemKind.runsOn, 'Haiku 4.5', ''),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer on Claude, its turn ended, idle, on Opus · high, '
        'and a server listing Claude\'s models as its kit recorded them, Haiku 4.5 with no effort, '
        'and its Claude naming on its status line the model /model sets, Haiku 4.5 with no effort,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listedByClaude(named),
              picking: picking,
            );
            coordinator = await claudeIn(
              world,
              session: 's324-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's324-member',
            );
            await statusLine(
              world,
              member,
              model: 'claude-opus-5-5',
              effort: 'high',
            );
            takesPicks(
              world,
              member,
              takingNoEffort: {'claude-haiku-4-5-20251001'},
            );
          });

          group(
            'when its coordinator picks Haiku 4.5 for it with `ruddr agent pick implementer "Haiku 4.5"`, giving no effort,',
            () {
              late String line;
              late ChatListRow? row;

              setUpAll(() async {
                line = await world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Haiku 4.5',
                );
                await until(
                  () => world.agents.pickLinesOf(member.chatId).isNotEmpty,
                );
                row = world.list.rowOf(member.chatId);
              });

              test(
                'then its line says the implementer runs on Haiku 4.5 from its next idle moment, naming no effort.',
                () {
                  expect(
                    line,
                    'implementer runs on Haiku 4.5 from its next idle '
                    'moment, chat ${member.chatId}',
                  );
                },
              );

              test('then its row runs on Haiku 4.5 with no effort.', () {
                expect(
                  (row?.runsOn?.model, row?.runsOn?.effort),
                  ('Haiku 4.5', ''),
                );
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat on Sonnet · high, reporting session "s324-unread", its turn ended, idle, '
        'and a server whose models.yaml names Claude\'s Opus with no efforts, Claude\'s own list not read yet,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              models: await listing(named),
              picking: picking,
            );
            agent = await claudeIn(
              world,
              session: 's324-unread',
              model: 'claude-sonnet-5-5',
              effort: 'high',
              state: 'idle',
            );
          });

          test(
            'when you pick Opus with no effort, '
            'then it\'s refused: only a model Claude lists with no effort takes none.',
            () async {
              final refused = await failureOf(
                () => world.picks!.pick(
                  agent.chatId,
                  model: 'Opus',
                  effort: '',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'Opus takes an effort: none listed',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
