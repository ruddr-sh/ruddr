import 'dart:io';

import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/project_renames.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A project's land after its rename (S129; agents.md, Rename): the team's
/// settings name each project's land by the project's name, the folder's,
/// and the rename carries its entry there to the new name, so its units
/// land as they did, with nothing for you to mend.
void main() {
  withServerpod(
    'A land after its project\'s rename',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its coordinator and members paused, and S80 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late ProjectRenames renames;
          late int projectId;
          late String parent;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(
              world.teamYaml,
            ).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            for (final teammate in [coordinator, implementer, reviewer]) {
              await world.chats.pause(
                teammate.chatId,
                session: 'session-${teammate.chatId}',
              );
            }
            final projects = ProjectService(
              withSession: world.chats.withSession,
            );
            await projects.start();
            projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
            final folder = (await projects.project(projectId)).folder;
            parent = folder.substring(0, folder.lastIndexOf('/'));
            final pauses = Pauses(
              agents: world.chats.agents,
              list: world.chats.list,
              compactor: world.compactor,
              team: world.chats.team,
            );
            addTearDown(pauses.close);
            renames = ProjectRenames(
              projects: projects,
              agents: world.chats.agents,
              pauses: pauses,
              keeps: AgentKeeps(),
              teamSettings: world.teamYaml,
            );
          });

          group(
            'when you rename the project to ruddlet, resume its coordinator, and it lands S80,',
            () {
              late String line;
              late String subject;

              setUpAll(() async {
                await renames.rename(projectId, 'ruddlet');
                await world.chats.agents.resume(coordinator.chatId);
                line = await world.units.land(
                  tokenOf(world.chats.core, coordinator.chatId),
                  ['S80'],
                  message: 'feat: Add S80',
                );
                await world.units.lands;
                subject = await world.git('$parent/ruddlet', [
                  'log',
                  '-1',
                  '--format=%s',
                  'main',
                ]);
              });

              test('then the land goes on, on main.', () {
                expect(line, 'S80 · landing on main: a failure wakes you');
              });

              test('then main in ruddlet holds S80\'s commit.', () {
                expect(subject, 'feat: Add S80');
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
