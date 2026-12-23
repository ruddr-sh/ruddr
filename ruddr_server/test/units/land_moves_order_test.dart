import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_teams.dart';
import 'support/unit_world.dart';

/// The land queue's order after many moves (S599): a move writes its own
/// land's turn by its key and shifts the turns of the lands behind it in
/// one statement, so the queue the server keeps and the one its rows say,
/// read again as it starts, are the same.
void main() {
  withServerpod(
    'The land queue after many moves',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, S80 landing, its check waiting at a gate, passing once the gate says long, '
        'and S81, S82, S83, S84 and S85 passed, each writing a file of its own, and queued to land behind it in that order,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            scripts = await gatedFolder();
            final team = await passedUnit(
              world,
              'S80',
              round: 1,
              projects: gatedFor(
                scripts,
                unit: 'S80',
                passingWord: 'long',
                failureExit: 3,
              ),
            );
            coordinator = team.coordinator;
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S81', 'S82', 'S83', 'S84', 'S85']) {
              await world.passedWith(
                coordinator,
                team.implementer,
                team.reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            for (final name in ['S81', 'S82', 'S83', 'S84', 'S85']) {
              await world.units.land(coordinator.token, [
                name,
              ], message: 'feat: Add $name');
            }
          });

          group(
            'when you move S85 first, S83 after S81, S82 after S85 and S84 first, the server restarts, and the gate then says long,',
            () {
              late String landed;

              setUpAll(() async {
                await world.units.move(coordinator.token, 'S85', first: true);
                await world.units.move(coordinator.token, 'S83', after: 'S81');
                await world.units.move(coordinator.token, 'S82', after: 'S85');
                await world.units.move(coordinator.token, 'S84', first: true);
                await world.restart();
                await say(scripts, 'long');
                await world.units.lands;
                landed = await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$before..main',
                ]);
              });

              test(
                'then main holds S80, then S84, S85, S82, S81 and S83, one commit each, in the order the moves left (S599).',
                () {
                  expect(
                    landed,
                    'feat: Add S80\nfeat: Add S84\nfeat: Add S85\n'
                    'feat: Add S82\nfeat: Add S81\nfeat: Add S83',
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
