@Timeout(Duration(minutes: 5))
library;

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/try_team.dart';

/// `ruddr unit try` (S679) from the review worktree of a unit whose
/// migration Ruddr made again after a sibling's (S496): the try takes the
/// migration made in that worktree, the one its registry names.
void main() {
  withServerpod(
    'A try of a unit with a migration',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose tables dock and buoy each have a name, whose tries run by try.yml, '
        'and S80, adding dock\'s berth with its migration, in review, that migration made again after the one of buoy\'s depth, which main took since,',
        () {
          late TryTeam team;
          late String folder;
          late String own;
          late String siblings;

          setUpAll(() async {
            final harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
            });
            final berth = await harbor.changing(
              'dock',
              'class: Dock\ntable: dock\nfields:\n'
                  '  name: String\n  berth: String?\n',
            );
            final depth = await harbor.changing(
              'buoy',
              'class: Buoy\ntable: buoy\nfields:\n'
                  '  name: String\n  depth: int?\n',
            );
            own = migrationsIn(berth).single;
            siblings = migrationsIn(depth).single;
            team = await TryTeam.start(
              sessionBuilder,
              tries: 'tries: { workflow: try.yml, machines: 20 }',
              committed: {
                ...harbor.committed,
                '.github/workflows/try.yml': 'on: push\n',
                'harbor_server/test/dock_test.dart': 'a dock\n',
              },
              remakes: await harbor.remakes(),
            );
            folder = await team.inReview('S80', berth, meanwhile: depth);
          });

          group(
            'when its server-reviewer asks for a try of harbor_server/test there,',
            () {
              late String printed;
              late List<String> registry;
              late List<String> migrations;

              setUpAll(() async {
                printed = await team.world.tries.ask(
                  team.reviewer.token,
                  folder,
                  ['harbor_server/test'],
                );
                final branch = 'try/server-reviewer-${numberIn(printed)}';
                registry = registryIn(
                  await team.world.git(team.lands.remote, [
                    'show',
                    '$branch:harbor_server/migrations/migration_registry.txt',
                  ]),
                );
                migrations = migrationsIn({
                  for (final path in (await team.world.git(team.lands.remote, [
                    'ls-tree',
                    '-r',
                    '--name-only',
                    branch,
                  ])).split('\n'))
                    path: '',
                });
              });

              test(
                'then GitHub\'s commit holds each migration its registry names, S80\'s made again after buoy\'s.',
                () {
                  expect(migrations, registry);
                  expect(registry, hasLength(3));
                  expect(registry[1], siblings);
                  expect(registry, isNot(contains(own)));
                },
              );

              test('then no file of S80\'s is left out.', () {
                expect(printed, isNot(contains('left out')));
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
