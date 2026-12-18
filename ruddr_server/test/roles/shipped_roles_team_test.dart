import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// The roles Ruddr ships carry checks 3, 4 and 5 of misses/p1 (S515;
/// checks.md), as a team every project runs reads them: a rule for every
/// place is briefed, built and reviewed with a test in each place; a
/// settled page's drawings are compared with the app's captures once its
/// units have all landed; and a test names the decision it pins, a settled
/// glide's frames tested too. Each member takes its role's body as its
/// launch gives it: Claude's appended prompt, Codex's developer
/// instructions.
void main() {
  withServerpod(
    'The shipped roles',
    (sessionBuilder, _) {
      group(
        'Given your roles as Ruddr ships them, read from this checkout\'s roles/ as the server reads its own, and a repository,',
        () {
          late ChatWorld world;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await ChatWorld.start(
              sessionBuilder,
              roles: Roles(directory: '${Directory.current.path}/roles'),
              projects: ProjectService(
                withSession: <T>(action) => action(sessionBuilder.build()),
                environment: scratchGit,
              ),
            );
          });

          /// What chat [chatId]'s latest launch gives its agent as its own
          /// instructions (SPEC §19): Claude's appended system prompt,
          /// Codex's developer instructions, as its setting holds them.
          String instructionsOf(int chatId) {
            final argv = (runOf(world.core, chatId)['argv']! as List)
                .cast<String>();
            final appended = argv.indexOf('--append-system-prompt');
            if (appended >= 0) return argv[appended + 1];
            return argv.singleWhere(
              (arg) => arg.startsWith('developer_instructions='),
            );
          }

          group(
            'when a team starts there from a template: its coordinator in the coordinator role, and an implementer, a reviewer and a navigator, each in its role,',
            () {
              late String coordinator;
              late Map<String, String> members;

              setUpAll(() async {
                final lead = await world.team.startTeam(
                  repository,
                  TeamTemplate(
                    name: 'build',
                    coordinator: TeamTemplateAgent(role: 'coordinator'),
                    members: [
                      TeamTemplateAgent(role: 'implementer'),
                      TeamTemplateAgent(role: 'reviewer'),
                      TeamTemplateAgent(role: 'navigator'),
                    ],
                    about: 'Builds the app.',
                  ),
                );
                List<Chat> led() => world.agents.chats.values
                    .where((chat) => chat.coordinatorChatId == lead.chatId)
                    .toList();
                await until(
                  () =>
                      led().length == 3 &&
                      led().every(
                        (chat) => world.agents.agentOf(chat.id!) != null,
                      ),
                  what: 'the three members, each with its agent',
                );
                coordinator = instructionsOf(lead.chatId);
                members = {
                  for (final chat in led())
                    chat.role!: instructionsOf(chat.id!),
                };
              });

              test(
                'then the coordinator\'s launch gives it that a brief building a rule for every place lists each place with the test that pins it there, and names each place\'s row (misses/p1 3).',
                () {
                  expect(
                    coordinator,
                    contains(
                      '- **A rule for every place is built in each.** A '
                      'place is each device, each agent, each way into the '
                      'same thing, or the server\'s half and the app\'s. A '
                      'brief that builds a rule for every place lists each '
                      'place with the test that pins it there, and names '
                      'each place\'s row in its `Builds:` line.',
                    ),
                  );
                },
              );

              test(
                'then the implementer\'s launch gives it a test for each place its brief lists (misses/p1 3).',
                () {
                  expect(
                    members['implementer'],
                    contains(
                      'Write a test for each place your brief lists, such '
                      'as each device or each agent its rule holds in.',
                    ),
                  );
                },
              );

              test(
                'then the implementer\'s launch gives it that a test pinning a settled rule names its decision in its description (misses/p1 5).',
                () {
                  expect(
                    members['implementer'],
                    contains(
                      'A test that pins a settled rule names its decision '
                      'in its description, as `(state-r3/p1 A)`.',
                    ),
                  );
                },
              );

              test(
                'then the implementer\'s launch gives it that a glide the owner settled gets a test of its frames (misses/p1 5).',
                () {
                  expect(
                    members['implementer'],
                    contains(
                      'A glide the owner settled, how a transition moves, '
                      'gets a test of its frames, so a later change can\'t '
                      'slow it unseen.',
                    ),
                  );
                },
              );

              test(
                'then the reviewer\'s launch gives it that each place a unit\'s brief lists has a test that pins the rule there (misses/p1 3).',
                () {
                  expect(
                    members['reviewer'],
                    contains(
                      'When you review a unit, check that each place its '
                      'brief lists, such as each device or each agent its '
                      'rule holds in, has a test that pins the rule there.',
                    ),
                  );
                },
              );

              test(
                'then the navigator\'s launch gives it that a settled page whose units have all landed is compared, state by state, with the app\'s captures on the five criteria, each difference reported (misses/p1 4).',
                () {
                  expect(
                    members['navigator'],
                    contains(
                      'Once Ruddr says a settled page\'s units have all '
                      'landed, and your coordinator sends you the page, '
                      'compare each chosen state it draws with the app\'s '
                      'capture of that state, element by element, on five '
                      'criteria: every element there and none added, the '
                      'same words, each edge within 2 px, the same sizes, '
                      'the same colours. Report each difference to your '
                      'coordinator, as what the page draws and what the '
                      'capture shows.',
                    ),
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
