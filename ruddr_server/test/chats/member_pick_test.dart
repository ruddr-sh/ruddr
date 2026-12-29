import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart'
    show agentError, failureOf, teamRoles, tokenOf;
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// Claude's Haiku and Opus, at low, high and max; Codex's luna and terra,
/// at low, high and xhigh.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high, max]
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high, xhigh]
''';

/// `ruddr agent pick` (L213): a coordinator has its member run on another
/// model and effort, by the model's name in its agent's list, through the
/// same picks as the owner's card: an idle member at once, compacted
/// first, a working one at its turn's end; its effort kept when none is
/// given. Only a coordinator, for its own members; a model or effort its
/// agent's lists don't have is refused with the lists.
void main() {
  withServerpod(
    'A coordinator picks its members\' model and effort',
    (builder, _) {
      group(
        'Given a coordinator on Claude and its member implementer on Claude, its turn ended, idle, on Haiku · low, on a server listing Claude\'s Haiku and Opus at low, high and max, whose Claude compacts on /compact and names on its status line what /model and /effort set,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(listed),
              picking: picking,
            );
            coordinator = await claudeIn(
              world,
              session: 'l213-idle-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 'l213-idle-member',
            );
            await statusLine(
              world,
              member,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            takesPicks(world, member);
          });

          group(
            'when its coordinator picks Opus at high for it with `ruddr agent pick implementer Opus high`,',
            () {
              late String line;
              late List<String> typed;
              late ChatListRow? row;

              setUpAll(() async {
                final before = world.typedInto(member.id).length;
                line = await world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Opus',
                  effort: 'high',
                );
                await until(
                  () => world.agents.pickLinesOf(member.chatId).isNotEmpty,
                );
                typed = world.typedInto(member.id).skip(before).toList();
                row = world.list.rowOf(member.chatId);
              });

              test(
                'then its line says the implementer runs on Opus · high from its next idle moment.',
                () {
                  expect(
                    line,
                    'implementer runs on Opus · high from its next idle '
                    'moment, chat ${member.chatId}',
                  );
                },
              );

              test(
                'then its agent is typed /compact, then /model claude-opus-5-5, then /effort high.',
                () {
                  expect(typed, [
                    '/compact',
                    '/model claude-opus-5-5',
                    '/effort high',
                  ]);
                },
              );

              test(
                'then its row runs on Opus · high, with no pick waiting.',
                () {
                  expect(
                    (row?.runsOn?.model, row?.runsOn?.effort, row?.pick),
                    ('Opus', 'high', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer on Claude on Haiku · low, hc saying it works, on a server listing Claude\'s Haiku and Opus at low, high and max,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(listed),
              picking: picking,
            );
            coordinator = await claudeIn(
              world,
              session: 'l213-working-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 'l213-working-member',
            );
            await statusLine(
              world,
              member,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            await world.status(member.id, 'working');
          });

          group(
            'when its coordinator picks Opus for it with no effort, `ruddr agent pick implementer Opus`,',
            () {
              late String line;
              late List<String> typed;
              late ChatListRow? row;

              setUpAll(() async {
                final before = world.typedInto(member.id).length;
                line = await world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Opus',
                );
                typed = world.typedInto(member.id).skip(before).toList();
                row = world.list.rowOf(member.chatId);
              });

              test(
                'then its line says the implementer runs on Opus at low, the effort it runs at.',
                () {
                  expect(
                    line,
                    'implementer runs on Opus · low from its next idle '
                    'moment, chat ${member.chatId}',
                  );
                },
              );

              test(
                'then its row carries Opus · low waiting, and still runs on Haiku · low.',
                () {
                  expect(
                    (
                      row?.pick?.model,
                      row?.pick?.effort,
                      row?.runsOn?.model,
                      row?.runsOn?.effort,
                    ),
                    ('Opus', 'low', 'Haiku', 'low'),
                  );
                },
              );

              test('then nothing is typed into its agent.', () {
                expect(typed, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer, at work on Claude\'s Haiku · low, on a server that writes Claude\'s models Haiku and Opus and its efforts low, high and max,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(listed),
              picking: picking,
            );
            coordinator = await claudeIn(
              world,
              session: 'l702-case-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 'l702-case-member',
            );
            await statusLine(
              world,
              member,
              model: 'claude-haiku-5-5',
              effort: 'low',
            );
            await world.status(member.id, 'working');
          });

          group(
            'when its coordinator picks for it with `ruddr agent pick implementer opus HIGH`,',
            () {
              late String line;
              late ChatListRow? row;

              setUpAll(() async {
                line = await world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'opus',
                  effort: 'HIGH',
                );
                row = world.list.rowOf(member.chatId);
              });

              test(
                'then its line says the implementer runs on Opus · high from its next idle moment, as the lists write them (L702).',
                () {
                  expect(
                    line,
                    'implementer runs on Opus · high from its next idle '
                    'moment, chat ${member.chatId}',
                  );
                },
              );

              test('then its row carries Opus · high waiting.', () {
                expect(
                  (row?.pick?.model, row?.pick?.effort),
                  ('Opus', 'high'),
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer on Claude, idle, another coordinator and its member reviewer on Claude, and a chat of its own on Claude, on a server listing Claude\'s Haiku and Opus at low, high and max,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;
          late AgentView own;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(listed),
              picking: picking,
            );
            coordinator = await claudeIn(
              world,
              session: 'l213-refused-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 'l213-refused-member',
            );
            final other = await claudeIn(
              world,
              session: 'l213-other-lead',
              state: 'idle',
            );
            await memberIn(
              world,
              other,
              role: 'implementer',
              name: 'reviewer',
              task: 'Review the parser',
              session: 'l213-other-member',
            );
            own = await claudeIn(world, session: 'l213-own', state: 'idle');
          });

          test(
            'when the coordinator picks Opus at high for reviewer, the other team\'s member, '
            'then it\'s refused as not found: no reviewer in its team.',
            () async {
              final error = await failureOf(
                () => world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'reviewer',
                  'Opus',
                  effort: 'high',
                ),
              );

              expect(
                error,
                agentError(
                  AgentErrorKind.notFound,
                  'no reviewer in your team',
                ),
              );
            },
          );

          test(
            'when the coordinator picks Opus at high for the chat of its own, by its number, '
            'then it\'s refused as not found: no such member in its team.',
            () async {
              final name = 'chat:${own.chatId}';

              final error = await failureOf(
                () => world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  name,
                  'Opus',
                  effort: 'high',
                ),
              );

              expect(
                error,
                agentError(AgentErrorKind.notFound, 'no $name in your team'),
              );
            },
          );

          test(
            'when the chat of its own picks Opus at high for implementer, '
            'then it\'s refused as not found: it has no team of its own.',
            () async {
              final error = await failureOf(
                () => world.team.pick(
                  tokenOf(world.core, own.chatId),
                  'implementer',
                  'Opus',
                  effort: 'high',
                ),
              );

              expect(
                error,
                agentError(
                  AgentErrorKind.notFound,
                  'no implementer in your team',
                ),
              );
            },
          );

          test(
            'when the member picks Opus at high for itself, '
            'then it\'s refused as invalid: only its coordinator picks what members run on.',
            () async {
              final error = await failureOf(
                () => world.team.pick(
                  tokenOf(world.core, member.chatId),
                  'implementer',
                  'Opus',
                  effort: 'high',
                ),
              );

              expect(
                error,
                agentError(
                  AgentErrorKind.invalid,
                  'only your coordinator picks what members run on',
                ),
              );
            },
          );

          test(
            'when the coordinator picks Sonnet at high for its implementer, '
            'then it\'s refused as invalid, with Claude\'s models: Haiku and Opus.',
            () async {
              final error = await failureOf(
                () => world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Sonnet',
                  effort: 'high',
                ),
              );

              expect(
                error,
                agentError(
                  AgentErrorKind.invalid,
                  "Sonnet isn't one of claude's models: Haiku, Opus",
                ),
              );
            },
          );

          test(
            'when the coordinator picks Opus at xhigh for its implementer, '
            'then it\'s refused as invalid, with Claude\'s efforts: low, high and max.',
            () async {
              final error = await failureOf(
                () => world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Opus',
                  effort: 'xhigh',
                ),
              );

              expect(
                error,
                agentError(
                  AgentErrorKind.invalid,
                  "xhigh isn't one of claude's efforts: low, high, max",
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
