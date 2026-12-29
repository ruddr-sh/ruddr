import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import 'support/harbor.dart';
import 'support/laid_units.dart';

/// A line's commit whose migration was made again (S806; S496): the units
/// under it add their own first, so its unit's takes another name and lists
/// their tables. It's as its unit passed only when it is what the project's
/// own generator makes there, and holds each statement its unit passed with:
/// anything else in it lands only as somebody read it.
void main() {
  group(
    'Given harbor, a Serverpod project whose tables dock and buoy each have a name, at its first migration, '
    'and S81 passed, adding dock\'s berth with its migration, '
    'and a line on main where S80 adds buoy\'s depth with its own first,',
    () {
      late Harbor harbor;
      late MigrationRemakes remakes;
      late Map<String, String> passed;
      late Map<String, String> s80;
      late Map<String, String> again;
      late LaidUnits laid;

      setUpAll(() async {
        harbor = await Harbor.make({
          'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
          'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
        });
        remakes = await harbor.remakes();
        passed = await harbor.changing('dock', _withBerth);
        s80 = await harbor.changing(
          'buoy',
          'class: Buoy\ntable: buoy\nfields:\n'
              '  name: String\n  depth: int?\n',
        );
        again = await harbor.changing('dock', _withBerth, over: s80);
      });

      setUp(() async {
        laid = await LaidUnits.start(harbor.committed, remakes);
        await laid.pass('S81', passed);
        await laid.commit('S80: Adds buoy\'s depth', s80);
      });

      test(
        'when it\'s read, S81\'s made again there by the generator, '
        'then S81 stands as it passed.',
        () async {
          await laid.commit('S81: Adds dock\'s berth', again);

          final line = await laid.read();

          expect(line.commits.last.lacks, isEmpty);
          expect(line.commits.last.reader, isNull);
        },
      );

      test(
        'when it\'s read, S81\'s made again there with a statement of somebody\'s before its COMMIT, '
        'then S81 isn\'t as it passed, as the generator makes none such.',
        () async {
          await laid.commit(
            'S81: Adds dock\'s berth',
            _with(again, 'migration.sql', 'UPDATE "dock" SET "name" = \'\';'),
          );

          final line = await laid.read();

          expect(line.commits.last.lacks, [_notTheGenerators(again)]);
        },
      );

      test(
        'when it\'s read, S81\'s made again there with a statement of somebody\'s in its whole definition, which a new database runs, '
        'then S81 isn\'t as it passed, as the generator makes none such.',
        () async {
          await laid.commit(
            'S81: Adds dock\'s berth',
            _with(
              again,
              'definition.sql',
              'CREATE TABLE "theirs" ("id" text);',
            ),
          );

          final line = await laid.read();

          expect(line.commits.last.lacks, [_notTheGenerators(again)]);
        },
      );

      group(
        'and S80\'s migration made again since S81\'s was, in a commit that adds the registry of atlas, another server package,',
        () {
          const atlas = 'atlas_server/migrations/migration_registry.txt';
          late String since;
          late Map<String, String> kept;

          setUp(() async {
            final later = await harbor.changing(
              'buoy',
              'class: Buoy\ntable: buoy\nfields:\n'
                  '  name: String\n  depth: int?\n',
            );
            final before = migrationsIn(s80).single;
            since = migrationsIn(later).single;
            kept = {
              for (final MapEntry(key: path, value: text) in again.entries)
                path: text.replaceAll(before, since),
            };
            await laid.backTo('main');
            await laid.commit('S80: Adds buoy\'s depth', {
              ...later,
              atlas: '# The migrations of atlas.\n',
            });
          });

          test(
            'when it\'s read, S81\'s kept as it was after it, '
            'then S81 is out of order, as Serverpod reads its migration before S80\'s (S769).',
            () async {
              await laid.commit('S81: Adds dock\'s berth', kept);

              final line = await laid.read();

              expect(
                line.commits.last.lacks,
                contains(_outOfOrder(again, since)),
              );
            },
          );

          test(
            'when it\'s read, S81\'s kept as it was in a commit that changes a comment in atlas\'s registry too, '
            'then S81 is out of order all the same.',
            () async {
              await laid.commit('S81: Adds dock\'s berth', {
                ...kept,
                atlas: '# The migrations of atlas, in their order.\n',
              });

              final line = await laid.read();

              expect(
                line.commits.last.lacks,
                contains(_outOfOrder(again, since)),
              );
            },
          );
        },
      );

      test(
        'when it\'s read, S81 passed with a statement of its own before its COMMIT, and that made again there without it, '
        'then S81 isn\'t as it passed.',
        () async {
          await laid.pass(
            'S81',
            _with(passed, 'migration.sql', 'UPDATE "dock" SET "berth" = \'\';'),
          );
          await laid.commit('S81: Adds dock\'s berth', again);

          final line = await laid.read();

          expect(line.commits.last.lacks, [
            'isn\'t as it passed, and nobody read it so: its patch in the '
                'line is ${line.commits.last.id}',
          ]);
        },
      );

      test(
        'when it\'s read, S81 joined by hand, and read again as the line is laid once more, its migration made under a third name, '
        'then its patch has the same id, so who read it once has read it still.',
        () async {
          final third = await harbor.changing('dock', _withBerth, over: s80);
          final before = await laid.at();
          Future<String?> idWith(Map<String, String> migration) async {
            await laid.backTo(before);
            await laid.commit('S81: Adds dock\'s berth', {
              ...migration,
              'README.md': 'Joined by hand\n',
            });
            return (await laid.read()).commits.last.id;
          }

          final ids = [await idWith(again), await idWith(third)];

          expect(migrationsIn(third), isNot(migrationsIn(again)));
          expect(ids.first, isNotNull);
          expect(ids.last, ids.first);
        },
      );
    },
  );
}

const _withBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';

/// [files], a unit's of harbor, with [statement] in its migration's [name],
/// as a person writes one there.
Map<String, String> _with(
  Map<String, String> files,
  String name,
  String statement,
) => {
  for (final MapEntry(key: path, value: text) in files.entries)
    path: path.endsWith('/$name')
        ? text.replaceFirst(RegExp(r'COMMIT;\s*$'), '$statement\n\nCOMMIT;\n')
        : text,
};

/// What a line lacks whose commit adds [files], its migration older by its
/// name than [last], the one last there.
String _outOfOrder(Map<String, String> files, String last) =>
    'is out of order: its migration ${migrationsIn(files).single} '
    'comes before $last, the last there';

/// What a line lacks whose commit adds [files], its migration not what the
/// generator makes there.
Matcher _notTheGenerators(Map<String, String> files) => allOf(
  startsWith('isn\'t as it passed, and nobody read it so: '),
  endsWith(
    '; its migration ${migrationsIn(files).single} isn\'t what the project\'s '
    'generator makes there',
  ),
);
