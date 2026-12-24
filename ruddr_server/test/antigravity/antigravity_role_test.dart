import 'dart:convert';

import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';

/// The skills of a test's server: the ruddr skill's section and the quiet
/// skill's.
const _skills = TaughtSkills(
  ruddr:
      '## ruddr: Run your team through Ruddr.\n\nReport with `ruddr agent send <name> <<\'MD\'`.',
  quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
);

/// Where Ruddr's plugin keeps its rules in a chat's folder of rules.
const _rules = '.agents/plugins/ruddr/rules/AGENTS.md';

/// Where Ruddr's plugin names itself in a chat's folder of rules.
const _plugin = '.agents/plugins/ruddr/plugin.json';

/// An Antigravity agent takes no instructions at launch, nor any file of
/// Ruddr's in its home (S259's answer, Q1 B): its role and Ruddr's skills
/// are the rules of Ruddr's plugin, in a folder of its chat's own that its
/// launch adds to its session (agy-instructions/p1 A; S337), which agy
/// reads at each turn and through a compaction (S337's probe). Nothing is
/// typed of them.
void main() {
  withServerpod(
    'Antigravity\'s role and skills as its plugin\'s rules',
    (
      sessionBuilder,
      _,
    ) {
      group(
        'Given a server whose role "agy-reviewer" runs on Antigravity, its body "You review the change.", and whose skills are "## ruddr: …" and "## quiet: …",',
        () {
          late ChatWorld world;

          setUpAll(() async {
            world = await worldWithRole(
              sessionBuilder,
              agent: AgentKind.antigravity,
              name: 'agy-reviewer',
              body: 'You review the change.',
            );
            world.agents.taughtSkills = _skills;
          });

          group(
            'when a coordinator starts its member "agy-reviewer" on the task "Review the parser", '
            'and its agent is ready,',
            () {
              late Teammate coordinator;
              late Teammate member;

              setUpAll(() async {
                coordinator = await coordinatorIn(world);
                member = await startIn(
                  world,
                  coordinator,
                  'agy-reviewer',
                  task: 'Review the parser',
                );
                await readyIn(world, member);
              });

              test(
                'then its launch adds its chat\'s own folder of rules to its session.',
                () {
                  final argv = world.runsOf(member.chatId).single;
                  final at = argv.indexOf('--add-dir');

                  expect(
                    at < 0 ? null : argv[at + 1],
                    world.rulesFolderOf(member.chatId),
                  );
                },
              );

              test(
                'then that folder holds Ruddr\'s plugin alone, its rules its role\'s body, then the ruddr skill.',
                () {
                  final files = world.rulesOf(member.chatId);

                  expect(
                    [
                      files.keys.toSet(),
                      (jsonDecode(files[_plugin] ?? '{}') as Map)['name'],
                      files[_rules],
                    ],
                    [
                      {_plugin, _rules},
                      'ruddr',
                      'You review the change.\n'
                          '\n'
                          '## ruddr: Run your team through Ruddr.\n'
                          '\n'
                          'Report with `ruddr agent send <name> <<\'MD\'`.\n',
                    ],
                  );
                },
              );

              test('then only its task is typed into it.', () {
                expect(world.typedInto(member.agent.id), [
                  '<hc from="${coordinator.agent.id}">Review the parser</hc>',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a server whose skills are "## ruddr: …" and "## quiet: …",',
        () {
          late ChatWorld world;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            world.agents.taughtSkills = _skills;
          });

          group(
            'when an Antigravity chat you talk to, in no role, is launched with "Fix the parser.", and its agent is ready,',
            () {
              late AgentView agent;

              setUpAll(() async {
                agent = await world.launch(
                  kind: AgentKind.antigravity,
                  task: 'Fix the parser.',
                );
                await world.report(agent.id, 'idle');
                await until(
                  () => world.typedInto(agent.id).isNotEmpty,
                  what: 'its first message typed',
                );
              });

              test('then your message is all that is typed into it.', () {
                expect(world.typedInto(agent.id), ['Fix the parser.']);
              });

              test(
                'then its rules are the ruddr skill, then the quiet skill.',
                () {
                  expect(
                    world.rulesOf(agent.chatId)[_rules],
                    '## ruddr: Run your team through Ruddr.\n'
                    '\n'
                    'Report with `ruddr agent send <name> <<\'MD\'`.\n'
                    '\n'
                    '## quiet: Work quietly in Ruddr.\n'
                    '\n'
                    'Work quietly.\n',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity member in its role "You review the change.", its task typed, at work, its conversation\'s steps empty,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate member;
          late String steps;

          setUpAll(() async {
            world = await worldWithRole(
              sessionBuilder,
              agent: AgentKind.antigravity,
              name: 'agy-reviewer',
              body: 'You review the change.',
            );
            world.agents.taughtSkills = _skills;
            coordinator = await coordinatorIn(world);
            member = await startIn(
              world,
              coordinator,
              'agy-reviewer',
              task: 'Review the parser',
            );
            await readyIn(world, member);
            steps = await world.recordFor(
              member.agent,
              const [],
              session: 'c0ffee00-0000-4000-8000-000000000337',
            );
            await world.report(member.agent.id, 'working');
          });

          group(
            'when its steps gain S259\'s probe compaction at 08:46:13, its agent is ready again, and you send it "Check the tests.",',
            () {
              setUpAll(() async {
                await appendLines(steps, [
                  for (final line in Kit.named(
                    'antigravity',
                  ).lines('transcripts/probe.jsonl'))
                    if (line.contains('"CHECKPOINT"')) line,
                ]);
                await world.readThrough(member.chatId, steps);
                await world.report(member.agent.id, 'idle');
                await world.agents.sendToChat(
                  member.chatId,
                  'Check the tests.',
                );
                await until(
                  () => world
                      .typedInto(member.agent.id)
                      .contains('Check the tests.'),
                  what: 'your message typed',
                );
              });

              test(
                'then nothing of its role or the skills is typed again, your message going in after its task.',
                () {
                  expect(world.typedInto(member.agent.id), [
                    '<hc from="${coordinator.agent.id}">Review the parser</hc>',
                    'Check the tests.',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a settled Antigravity chat you talk to, in no role, its turn recorded, on a server whose role "agy-planner" runs on Antigravity, its body "You plan the change.", and whose skills are "## ruddr: …" and "## quiet: …",',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await worldWithRole(
              sessionBuilder,
              agent: AgentKind.antigravity,
              name: 'agy-planner',
              body: 'You plan the change.',
            );
            world.agents.taughtSkills = _skills;
            agent = await world.launch(kind: AgentKind.antigravity);
            await world.recordFor(
              agent,
              Kit.named('antigravity').lines('transcripts/turn.jsonl'),
              session: 'c0ffee00-0000-4000-8000-000000000339',
            );
            await world.report(agent.id, 'done');
            // Settled, a role's change would relaunch it at once.
            await until(() {
              final record = world.agents.recordOf(agent.chatId);
              final terminal = record?.liveTerminal;
              return record != null &&
                  record.hasSession &&
                  record.settled &&
                  terminal != null &&
                  terminal.tasksRead &&
                  terminal.tasks.isEmpty;
            }, what: 'a settled agent, its session known, no work left');
          });

          group('when you give it the role "agy-planner",', () {
            setUpAll(() async {
              await world.agents.setRole(agent.chatId, 'agy-planner');
            });

            test(
              'then its rules are the role\'s body, then the ruddr skill, then the quiet skill, for its next turn.',
              () {
                expect(
                  world.rulesOf(agent.chatId)[_rules],
                  'You plan the change.\n'
                  '\n'
                  '## ruddr: Run your team through Ruddr.\n'
                  '\n'
                  'Report with `ruddr agent send <name> <<\'MD\'`.\n'
                  '\n'
                  '## quiet: Work quietly in Ruddr.\n'
                  '\n'
                  'Work quietly.\n',
                );
              },
            );

            test(
              'then its chat is in that role now, none left to take at a launch.',
              () {
                expect(
                  (
                    world.agents.chats[agent.chatId]?.role,
                    world.agents.takesRole(agent.chatId),
                  ),
                  ('agy-planner', false),
                );
              },
            );

            test(
              'then it goes on in the terminal it ran in, launched once, never ended, no move open, nothing typed into it.',
              () {
                expect(
                  [
                    world.runsOf(agent.chatId).length,
                    world.agents.agentOf(agent.chatId)?.id,
                    world.core.calls
                        .where(
                          (call) =>
                              call.$1 == 'terminal.kill' &&
                              call.$2['terminal'] == agent.id,
                        )
                        .length,
                    world.agents.recordOf(agent.chatId)?.openMove,
                    world.typedInto(agent.id),
                  ],
                  [1, agent.id, 0, null, <String>[]],
                );
              },
            );
          });
        },
      );

      group(
        'Given an Antigravity member in its role "You review the change.", its task typed, at work, on a server whose skills are "## ruddr: …" and "## quiet: …",',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate member;

          setUpAll(() async {
            world = await worldWithRole(
              sessionBuilder,
              agent: AgentKind.antigravity,
              name: 'agy-reviewer',
              body: 'You review the change.',
            );
            world.agents.taughtSkills = _skills;
            coordinator = await coordinatorIn(world);
            member = await startIn(
              world,
              coordinator,
              'agy-reviewer',
              task: 'Review the parser',
            );
            await readyIn(world, member);
          });

          group(
            'when the server\'s skills become "## ruddr: Work through Ruddr.",',
            () {
              setUpAll(() async {
                world.agents.taughtSkills = const TaughtSkills(
                  ruddr: '## ruddr: Work through Ruddr.',
                  quiet: '## quiet: Work quietly.',
                );
                await until(
                  () =>
                      world
                          .rulesOf(member.chatId)[_rules]
                          ?.contains(
                            'Work through Ruddr.',
                          ) ??
                      false,
                  what: 'its rules written again',
                );
              });

              test(
                'then its rules are its role\'s body, then the new ruddr skill, nothing typed.',
                () {
                  expect(
                    [
                      world.rulesOf(member.chatId)[_rules],
                      world.typedInto(member.agent.id),
                    ],
                    [
                      'You review the change.\n'
                          '\n'
                          '## ruddr: Work through Ruddr.\n',
                      [
                        '<hc from="${coordinator.agent.id}">Review the parser</hc>',
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
