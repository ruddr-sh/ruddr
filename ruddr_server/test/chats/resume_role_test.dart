import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A role's instructions reach who runs in it at their next launch (S101;
/// agents.md, A role: "its instructions are its body, edited in place,
/// reaching who runs in the role at their next launch"): a resume reads
/// the role's file again, as a new chat's launch does.
void main() {
  withServerpod(
    'A role edited, at the next launch',
    (builder, _) {
      group(
        'Given Claude in the implementer role, "You implement the task.", paused on session "s101-role-update", and the implementer\'s file edited since to "You implement with the new rule.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            final roles = await teamRoles();
            world = await PauseWorld.start(builder, roles: roles);
            old = await claudeIn(
              world,
              session: 's101-role-update',
              role: 'implementer',
              state: 'idle',
            );
            await world.pauses.pause(old.chatId);
            await until(() => world.stateOf(old.chatId).pausedAt != null);
            await File('${roles.directory}/implementer.md').writeAsString(
              '---\nagent: claude\n---\nYou implement with the new rule.\n',
            );
          });

          group('when it resumes,', () {
            late List<String> run;
            late Chat row;

            setUpAll(() async {
              await world.agents.resume(old.chatId);
              run = world.runsOf(old.chatId).last;
              row = (await Chat.db.findById(builder.build(), old.chatId))!;
            });

            test(
              'then its session comes back with the edited instructions.',
              () {
                expect(
                  run,
                  containsAllInOrder([
                    '--append-system-prompt',
                    'You implement with the new rule.',
                    '--resume',
                    's101-role-update',
                  ]),
                );
              },
            );

            test('then its chat keeps them for its launches after.', () {
              expect(row.roleBody, 'You implement with the new rule.');
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
