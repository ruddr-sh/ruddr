import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The coordinator role's round 3 lines reach the Claudes already running
/// in it (SPEC §8.6; S367; state-r3/p1 A, p4 A): launch 37 changed Claude's
/// launch alone, as a running Claude takes its role's body only as the
/// prompt its launch appends, so one launched under 36 is relaunched at its
/// next rest, with no call of yours, on its own session, its prompt the
/// role's file as it reads now.
void main() {
  withServerpod(
    "The coordinator role's round 3 reaches running Claudes",
    (builder, _) {
      group(
        "Given a chat's own Claude in the coordinator role Ruddr ships, launched under launch 36, reporting session \"s367-old\", its turn ended, with the role's earlier instructions,",
        () {
          late PauseWorld before;
          late Roles roles;
          late File coordinatorRole;
          late AgentView old;

          setUpAll(() async {
            final folder = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => folder.delete(recursive: true));
            coordinatorRole = File('${folder.path}/coordinator.md');
            await coordinatorRole.writeAsString(
              '---\nagent: claude\n---\nWrite your blocks as work changes.\n',
            );
            roles = Roles(directory: folder.path);
            before = await PauseWorld.start(builder, roles: roles);
            old = await claudeIn(
              before,
              session: 's367-old',
              role: 'coordinator',
              state: 'done',
            );
            asLaunchedUnder(before, old, 36);
            await before.close();
          });

          group('when the server starts with the shipped round 3 role,', () {
            late List<String> resumed;

            setUpAll(() async {
              await File('roles/coordinator.md').copy(coordinatorRole.path);
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                roles: roles,
                relaunching: true,
              );
              await until(
                () =>
                    after.resumedAgentOf(old) != null &&
                    after.stateOf(old.chatId).hcAddress ==
                        after.resumedAgentOf(old)!.id,
              );
              resumed = after.runsOf(old.chatId).last;
            });

            test(
              'then its agent comes back on its session, its appended prompt holding the role\'s round 3 lines (state-r3/p1 A, p4 A).',
              () {
                final prompt =
                    resumed[resumed.indexOf('--append-system-prompt') + 1];

                expect(
                  [
                    resumed.sublist(resumed.length - 2),
                    prompt.contains(
                      '- Write your headline as where things stand changes, '
                      'with `ruddr state set now`. Ruddr writes each item '
                      'from your units (state-r3/p1 A).',
                    ),
                    prompt.contains(
                      '- An edge the owner would meet in normal use, found '
                      'and left as it is at a land, becomes a unit.',
                    ),
                  ],
                  [
                    ['--resume', 's367-old'],
                    true,
                    true,
                  ],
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
