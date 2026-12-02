import 'package:ruddr_server/src/agents/launch_recipe.dart';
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
  ruddr: '## ruddr: Run your team through Ruddr.\n\nUse `ruddr agent ls`.',
  quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
);

/// What a member on Antigravity in the role "You review the change." is
/// typed of its role and its skills, the ruddr skill's alone, as a member
/// isn't quiet: one message, its role's block, then its skills'.
const _taught =
    '<ruddr-role>\n'
    'You review the change.\n'
    '</ruddr-role>\n'
    '<ruddr-skills>\n'
    '## ruddr: Run your team through Ruddr.\n'
    '\n'
    'Use `ruddr agent ls`.\n'
    '</ruddr-skills>';

/// An Antigravity agent takes no instructions at launch, nor any file of
/// Ruddr's (S259's answer, Q1 B): its role and Ruddr's skills are the
/// chat's first message, in one (answer 1, A), ahead of its task, and go
/// again once its transcript tells a compaction, which the server labels
/// as Cursor's hook labels a summary, as no hook of Antigravity's tells
/// one (answer 2, A).
void main() {
  withServerpod(
    'Antigravity\'s role and skills as a message',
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
              late Teammate member;

              setUpAll(() async {
                final coordinator = await coordinatorIn(world);
                member = await startIn(
                  world,
                  coordinator,
                  'agy-reviewer',
                  task: 'Review the parser',
                );
                await readyIn(world, member);
                await until(() => world.typedInto(member.agent.id).length >= 2);
              });

              test(
                'then it is typed its role\'s block and its skills\' in one message, then its task.',
                () {
                  expect(world.typedInto(member.agent.id), [
                    _taught,
                    'Review the parser',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity member in its role "You review the change.", typed its role, its skills and its task, at work, its conversation\'s steps empty,',
        () {
          late ChatWorld world;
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
            final coordinator = await coordinatorIn(world);
            member = await startIn(
              world,
              coordinator,
              'agy-reviewer',
              task: 'Review the parser',
            );
            await readyIn(world, member);
            await until(() => world.typedInto(member.agent.id).length >= 2);
            steps = await world.recordFor(
              member.agent,
              const [],
              session: 'c0ffee00-0000-4000-8000-000000000259',
            );
            await world.report(member.agent.id, 'working');
          });

          group(
            'when its steps gain S259\'s probe compaction at 08:46:13, and its agent is ready again,',
            () {
              setUpAll(() async {
                await appendLines(steps, [
                  for (final line in Kit.named(
                    'antigravity',
                  ).lines('transcripts/probe.jsonl'))
                    if (line.contains('"CHECKPOINT"')) line,
                ]);
                await hcHolds(
                  world.agents.gateway,
                  address: member.agent.id,
                  shows: (terminal) =>
                      terminal.labels[LaunchRecipe.summarizedLabel] != null,
                );
                await world.report(member.agent.id, 'idle');
                await until(() => world.typedInto(member.agent.id).length >= 3);
                await hcHolds(
                  world.agents.gateway,
                  address: member.agent.id,
                  shows: (terminal) =>
                      terminal.labels[LaunchRecipe.roleAfterLabel] != null,
                );
              });

              test(
                'then it is typed its role and its skills again, after its task.',
                () {
                  expect(world.typedInto(member.agent.id), [
                    _taught,
                    'Review the parser',
                    _taught,
                  ]);
                },
              );

              test(
                'then its terminal is labelled summarized at the compaction\'s time, which its role answered.',
                () {
                  final labels =
                      world.agents.gateway.terminals[member.agent.id]?.labels;
                  final at = DateTime.utc(
                    2026,
                    11,
                    30,
                    8,
                    46,
                    13,
                  ).millisecondsSinceEpoch;

                  expect(
                    (
                      labels?[LaunchRecipe.summarizedLabel],
                      labels?[LaunchRecipe.roleAfterLabel],
                    ),
                    ('$at', '$at'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an Antigravity member whose role "You review the change." starts its agents fresh on a skills change, typed its role, its skills and its task, at work, its skills the same since, its conversation\'s steps empty,',
        () {
          late ChatWorld world;
          late Teammate member;
          late String steps;

          setUpAll(() async {
            world = await worldWithRole(
              sessionBuilder,
              agent: AgentKind.antigravity,
              name: 'agy-reviewer',
              body: 'You review the change.',
              startsFresh: 'on-skills-change',
            );
            world.agents.taughtSkills = _skills;
            final coordinator = await coordinatorIn(world);
            member = await startIn(
              world,
              coordinator,
              'agy-reviewer',
              task: 'Review the parser',
            );
            await readyIn(world, member);
            await until(() => world.typedInto(member.agent.id).length >= 2);
            steps = await world.recordFor(
              member.agent,
              const [],
              session: 'c0ffee00-0000-4000-8000-000000000260',
            );
            await world.report(member.agent.id, 'working');
          });

          group(
            'when its steps gain S259\'s probe compaction at 08:46:13, and its agent is ready again,',
            () {
              setUpAll(() async {
                await appendLines(steps, [
                  for (final line in Kit.named(
                    'antigravity',
                  ).lines('transcripts/probe.jsonl'))
                    if (line.contains('"CHECKPOINT"')) line,
                ]);
                await hcHolds(
                  world.agents.gateway,
                  address: member.agent.id,
                  shows: (terminal) =>
                      terminal.labels[LaunchRecipe.summarizedLabel] != null,
                );
                await world.report(member.agent.id, 'idle');
                await until(() => world.typedInto(member.agent.id).length >= 3);
              });

              test(
                'then its role and its skills are typed again into the same session, after its task.',
                () {
                  expect(world.typedInto(member.agent.id), [
                    _taught,
                    'Review the parser',
                    _taught,
                  ]);
                },
              );

              test('then no fresh start waits for it.', () {
                expect(world.agents.waitsForFresh(member.chatId), isFalse);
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
            world = await worldWithRole(
              sessionBuilder,
              agent: AgentKind.antigravity,
              name: 'agy-reviewer',
              body: 'You review the change.',
            );
            world.agents.taughtSkills = _skills;
          });

          test(
            'when an Antigravity chat you talk to, in no role, is launched, and its agent is ready, '
            'then it is typed the ruddr skill, then the quiet skill, in one skills\' block.',
            () async {
              final agent = await world.launch(kind: AgentKind.antigravity);
              await world.report(agent.id, 'idle');
              await until(() => world.typedInto(agent.id).isNotEmpty);

              expect(world.typedInto(agent.id), [
                '<ruddr-skills>\n'
                    '## ruddr: Run your team through Ruddr.\n'
                    '\n'
                    'Use `ruddr agent ls`.\n'
                    '\n'
                    '## quiet: Work quietly in Ruddr.\n'
                    '\n'
                    'Work quietly.\n'
                    '</ruddr-skills>',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
