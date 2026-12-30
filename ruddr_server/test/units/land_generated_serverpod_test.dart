@Timeout(Duration(minutes: 5))
library;

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/generated_serverpod.dart';
import 'support/harbor.dart';

/// Two units of a Serverpod project that meet in what Serverpod generates
/// (S759): each adds a model or a call, and the second lands with no round
/// for it, its generated code what the project's own `serverpod_cli` writes
/// of the two. Those that add a table too, whose migration is made after it,
/// are land_generated_serverpod_tables_test.dart's (S939). What any
/// generator's patch goes through is land_generated_test.dart's.
void main() {
  withServerpod(
    'Serverpod\'s code made again',
    (sessionBuilder, _) {
      group(
        'Given harbor, a Serverpod project whose table dock has a name, with the code its generator writes, and a team whose project app lands it on main,',
        () {
          late Harbor harbor;
          late MigrationRemakes remakes;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
            }, generates: true);
            remakes = await harbor.remakes();
          });

          group(
            'when S80, adding a model Buoy, lands, and S81, adding a model Cleat over the same main, is handed in,',
            () {
              const buoy = {
                'harbor_server/lib/src/buoy.spy.yaml':
                    'class: Buoy\nfields:\n  depth: int\n',
              };
              const cleat = {
                'harbor_server/lib/src/cleat.spy.yaml':
                    'class: Cleat\nfields:\n  load: int\n',
              };
              late String line;
              late Map<String, String> reviewed;
              late Map<String, String> written;

              setUpAll(() async {
                final s80 = await harbor.generating(buoy);
                final s81 = await harbor.generating(cleat);
                ((pool: _, :line, :reviewed), written) = await (
                  handedIn(
                    sessionBuilder,
                    harbor: harbor,
                    remakes: remakes,
                    s80: s80,
                    s81: s81,
                  ),
                  harbor.writing({...buoy, ...cleat}),
                ).wait;
              });

              test(
                'then its reviewer is told its generated code was made again.',
                () {
                  expect(line, contains(' · its generated code made again · '));
                },
              );

              test(
                'then its review worktree holds what Serverpod writes of both models.',
                () {
                  expect(reviewed, written);
                },
              );
            },
          );

          group(
            'when S80, adding a call that counts, lands, and S81, adding a call that names over the same main, is handed in,',
            () {
              const counts = {
                'harbor_server/lib/src/counts_endpoint.dart': countsEndpoint,
              };
              const names = {
                'harbor_server/lib/src/names_endpoint.dart': namesEndpoint,
              };
              late String line;
              late Map<String, String> reviewed;
              late Map<String, String> written;

              setUpAll(() async {
                final s80 = await harbor.generating(counts);
                final s81 = await harbor.generating(names);
                ((pool: _, :line, :reviewed), written) = await (
                  handedIn(
                    sessionBuilder,
                    harbor: harbor,
                    remakes: remakes,
                    s80: s80,
                    s81: s81,
                  ),
                  harbor.writing({...counts, ...names}),
                ).wait;
              });

              test(
                'then its reviewer is told its generated code was made again.',
                () {
                  expect(line, contains(' · its generated code made again · '));
                },
              );

              test(
                'then its review worktree holds what Serverpod writes of both calls.',
                () {
                  expect(reviewed, written);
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
