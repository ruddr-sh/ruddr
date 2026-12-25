import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/unit_world.dart';

/// The index of what landed as the units start (S597; S730): a land that a
/// server from before it wrote, which left its entries behind, has them
/// made again from its row, and no other land's are touched.
void main() {
  withServerpod(
    'The index of what landed at a start',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, and S80 and S81, built by server-implementer, landed there one after the other,',
        () {
          late UnitWorld world;
          late UnitLand first;
          late UnitLand second;

          setUp(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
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
            await File(world.teamYaml).writeAsString(
              '$quietTeam\nprojects:\n  app:\n    branch: main\n',
            );
            const files = {'S80': 'a.txt', 'S81': 'b.txt'};
            for (final MapEntry(key: name, value: file) in files.entries) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {file: '$name\n'}),
              );
            }
            for (final MapEntry(key: name, value: file) in files.entries) {
              await world.units.land(coordinator.token, [
                name,
              ], message: 'feat: Add $file');
              await world.units.lands;
            }
            [first, second] = await world.landsOf(coordinator);
          });

          /// The names of the units that landed [land]'s one commit, as a
          /// review's read finds them.
          Future<List<String>> unitsOf(UnitLand land) async {
            final commit = land.entries!.single.commit!;
            final landed = await world.units.landedIn({commit});
            return [
              for (final each in landed[commit] ?? const []) each.unit.name,
            ];
          }

          test(
            'when the server starts again, S80\'s land out of the index meanwhile, as one it never wrote, '
            'then S80\'s commit is found as S80\'s.',
            () async {
              await world.restart(
                whileDown: () => LandEntryIndex.db.deleteWhere(
                  sessionBuilder.build(),
                  where: (t) => t.landId.equals(first.id!),
                ),
              );

              expect(await unitsOf(first), ['S80']);
            },
          );

          test(
            'when the server starts again, S80\'s entry without its commit meanwhile, as from before it landed, '
            'then S80\'s commit is found as S80\'s.',
            () async {
              await world.restart(
                whileDown: () => LandEntryIndex.db.updateWhere(
                  sessionBuilder.build(),
                  where: (t) => t.landId.equals(first.id!),
                  columnValues: (t) => [t.commit(null)],
                ),
              );

              expect(await unitsOf(first), ['S80']);
            },
          );

          group(
            'when the server starts again, S80\'s land deleted meanwhile and its entry left,',
            () {
              /// The rows of S81's entries in the index, by their ids.
              Future<List<int>> secondEntries() async => [
                for (final entry in await LandEntryIndex.db.find(
                  sessionBuilder.build(),
                  where: (t) => t.landId.equals(second.id!),
                  orderBy: (t) => t.id,
                ))
                  entry.id!,
              ];

              late List<int> before;
              late List<int> after;
              late List<String> found;

              setUp(() async {
                before = await secondEntries();
                await world.restart(
                  whileDown: () => UnitLand.db.deleteWhere(
                    sessionBuilder.build(),
                    where: (t) => t.id.equals(first.id!),
                  ),
                );
                after = await secondEntries();
                found = await unitsOf(first);
              });

              test('then S80\'s commit is no unit\'s.', () {
                expect(found, isEmpty);
              });

              test(
                'then S81\'s entry is the row its land wrote, never made again.',
                () {
                  expect(after.single, before.single);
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
