import 'dart:io';

import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// The skills of a test's server: the ruddr skill's section and the quiet
/// skill's.
const _skills = TaughtSkills(
  ruddr:
      '## ruddr: Run your team through Ruddr.\n\nReport with `ruddr agent send <name> <<\'MD\'`.',
  quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
);

/// Grok's role is its launch's `--rules`, with Ruddr's skills after it
/// (S317; other-agents.md, Grok's column): a resume keeps the rules its
/// session began with, so a role edited since reaches it as a message,
/// its role's block and its skills', once its agent is ready.
void main() {
  withServerpod(
    'Grok\'s role',
    (builder, _) {
      group(
        'Given a server whose role "grok-reviewer" runs on Grok, its body "You review the change.", and whose skills are "## ruddr: …" and "## quiet: …",',
        () {
          late ChatWorld world;

          setUpAll(() async {
            world = await worldWithRole(
              builder,
              agent: AgentKind.grok,
              name: 'grok-reviewer',
              body: 'You review the change.',
            );
            world.agents.taughtSkills = _skills;
          });

          group(
            'when a coordinator starts its member "grok-reviewer" on the task "Review the parser", '
            'and its agent is ready,',
            () {
              late Teammate coordinator;
              late Teammate member;

              setUpAll(() async {
                coordinator = await coordinatorIn(world);
                member = await startIn(
                  world,
                  coordinator,
                  'grok-reviewer',
                  task: 'Review the parser',
                );
                await readyIn(world, member);
              });

              test(
                'then its launch gives it its role\'s body, then the ruddr skill, as its rules.',
                () {
                  final argv =
                      (runOf(world.core, member.chatId)['argv']! as List)
                          .cast<String>();

                  expect(
                    argv[argv.indexOf('--rules') + 1],
                    'You review the change.\n\n${_skills.ruddr}',
                  );
                },
              );

              test('then it is typed its task alone.', () {
                expect(world.typedInto(member.agent.id), [
                  '<hc from="${coordinator.agent.id}">Review the parser</hc>',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given Grok in the role "grok-implementer", "You implement the task.", on a server whose skills are "## ruddr: …" and "## quiet: …", paused on session c0ffee00-0000-4000-8000-000000000317, and the role\'s file edited since to "You implement with the new rule.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            final roles = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => roles.delete(recursive: true));
            final file = File('${roles.path}/grok-implementer.md');
            await file.writeAsString(
              '---\nagent: grok\n---\nYou implement the task.\n',
            );
            world = await PauseWorld.start(
              builder,
              roles: Roles(directory: roles.path),
            );
            world.agents.taughtSkills = _skills;
            old = await grokIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000000317',
              role: 'grok-implementer',
              state: 'idle',
            );
            await world.pauses.pause(old.chatId);
            await until(() => world.stateOf(old.chatId).pausedAt != null);
            await file.writeAsString(
              '---\nagent: grok\n---\nYou implement with the new rule.\n',
            );
          });

          group(
            'when it resumes, its agent is ready, and you send it "Fix the parser.",',
            () {
              late List<String> run;
              late List<String> typed;

              setUpAll(() async {
                await world.agents.resume(old.chatId);
                await until(
                  () => world.agentOf(old.chatId)?.id != old.id,
                  what: 'its agent back',
                );
                final resumed = world.agentOf(old.chatId)!;
                await world.status(resumed.id, 'idle');
                await world.agents.sendToChat(
                  resumed.chatId,
                  'Fix the parser.',
                );
                run = world.runsOf(old.chatId).last;
                typed = world.typedInto(resumed.id);
              });

              test(
                'then its session comes back with no rules of the launch\'s.',
                () {
                  expect(run.skip(3), [
                    'grok',
                    '--resume',
                    'c0ffee00-0000-4000-8000-000000000317',
                    '--trust',
                  ]);
                },
              );

              test(
                'then it is typed the edited role\'s block, its skills\', then your message, in one.',
                () {
                  expect(typed, [
                    '<ruddr-role>\n'
                        'You implement with the new rule.\n'
                        '</ruddr-role>\n'
                        '<ruddr-skills>\n'
                        '## ruddr: Run your team through Ruddr.\n'
                        '\n'
                        'Report with `ruddr agent send <name> <<\'MD\'`.\n'
                        '\n'
                        '## quiet: Work quietly in Ruddr.\n'
                        '\n'
                        'Work quietly.\n'
                        '</ruddr-skills>\n'
                        'Fix the parser.',
                  ]);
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
