import 'dart:io';

import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:ruddr_server/src/machine/data_fill.dart';
import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The data folder filled from the build the Mac app carries (S308;
/// platform.md, *The app sets up its own server at its first start*):
/// config/, migrations/, hooks/ and grok/ replaced whole by the build's,
/// cursor/ taken out since Cursor went (S316),
/// the agents' CLI at ~/.local/bin/ruddr, the roles by roles.shipped's
/// record as install.sh keeps it, and team.yaml only when the data folder
/// has none; once for each build.
void main() {
  /// Fills [root]'s data folder, `data/`, from its build [build], with the
  /// agents' CLI going into `home/.local/bin/ruddr`.
  Future<bool> fill(String root, String build) => DataFill(
    from: '$root/$build',
    to: '$root/data',
    cli: '$root/home/.local/bin/ruddr',
  ).fill();

  group(
    'Given the app\'s build b1, with a config, a migration, a hook, Grok\'s reader, a role, team.yaml and the agents\' CLI, and no data folder,',
    () {
      late String root;

      setUpAll(() async {
        root = await newScratch('data-fill');
        await writeFiles(
          '$root/b1',
          {
            'config/production.yaml': 'production of b1\n',
            'config/changes.json': changesOf('b1'),
            'migrations/m1/migration.sql': '-- m1\n',
            'hooks/on-stop.sh': '#!/bin/sh\nexit 0\n',
            'grok/reader.mjs': '// reads\n',
            'roles/implementer.md': 'Implement, b1.\n',
            'team.yaml': 'team of b1\n',
            'ruddr': '#!/bin/sh\necho b1\n',
          },
          runnable: {'hooks/on-stop.sh', 'ruddr'},
        );
      });

      group('when the server fills its data folder,', () {
        setUpAll(() async {
          await fill(root, 'b1');
        });

        test('then each part holds the build\'s file.', () {
          expect(
            [
              textAt('$root/data/config/production.yaml'),
              textAt('$root/data/migrations/m1/migration.sql'),
              textAt('$root/data/hooks/on-stop.sh'),
              textAt('$root/data/grok/reader.mjs'),
            ],
            [
              'production of b1\n',
              '-- m1\n',
              '#!/bin/sh\nexit 0\n',
              '// reads\n',
            ],
          );
        });

        test('then its hook runs, as the build\'s does.', () {
          expect(runnableAt('$root/data/hooks/on-stop.sh'), isTrue);
        });

        test('then the role is copied in.', () {
          expect(textAt('$root/data/roles/implementer.md'), 'Implement, b1.\n');
        });

        test(
          'then roles.shipped records the role as it was shipped, as install.sh does.',
          () {
            expect(
              textAt('$root/data/roles.shipped'),
              '${hashOf('Implement, b1.\n')}  implementer.md\n',
            );
          },
        );

        test('then team.yaml is copied in.', () {
          expect(textAt('$root/data/team.yaml'), 'team of b1\n');
        });

        test('then the agents\' CLI is in ~/.local/bin, runnable.', () {
          expect(
            [
              textAt('$root/home/.local/bin/ruddr'),
              runnableAt('$root/home/.local/bin/ruddr'),
            ],
            ['#!/bin/sh\necho b1\n', isTrue],
          );
        });
      });
    },
  );

  group(
    'Given a data folder an earlier build filled with Cursor\'s reader, cursor/reader.mjs, and the app\'s build b2, which has none,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/data', {'cursor/reader.mjs': '// reads\n'});
        await writeFiles('$root/b2', {
          'config/changes.json': changesOf('b2'),
          'hooks/on-stop.sh': '#!/bin/sh\nexit 0\n',
        });
      });

      test('when the server starts from b2, '
          'then the data folder holds no cursor/.', () async {
        await fill(root, 'b2');

        expect(Directory('$root/data/cursor').existsSync(), isFalse);
      });
    },
  );

  group(
    'Given a data folder the app\'s build b1 filled with Cursor\'s SDK beside Grok\'s reader, as builds from before S575 held it, and the app\'s build b2, whose lock names the same SDK and which holds none,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/data', {
          'filled': 'b1\n',
          'grok/reader.mjs': '// reads\n',
          'grok/package-lock.json': sdkLock,
          'grok/node_modules/@cursor/sdk/package.json': '{}',
          'grok/node_modules/@cursor/sdk/index.js': '// the SDK\n',
          'grok/node_modules/zod/package.json': '{}',
        });
        await writeFiles('$root/b2', {
          'config/changes.json': changesOf('b2'),
          'grok/reader.mjs': '// reads by --sdk\n',
          'grok/package-lock.json': sdkLock,
        });
      });

      test(
        'when the server starts from b2, '
        'then it finds the SDK its lock names, with nothing to fetch.',
        () async {
          await fill(root, 'b2');

          final sdk = GrokSdk(
            lock: '$root/data/grok/package-lock.json',
            folder: '$root/data/grok-sdk',
          ).ready;
          expect(
            {
              'SDK': textAt('$sdk/node_modules/@cursor/sdk/index.js'),
              'its module': textAt('$sdk/${GrokSdk.entryName}'),
              'reader': textAt('$root/data/grok/reader.mjs'),
              'beside the reader': Directory(
                '$root/data/grok/node_modules',
              ).existsSync(),
            },
            {
              'SDK': '// the SDK\n',
              'its module': 'export * from \'@cursor/sdk\';\n',
              'reader': '// reads by --sdk\n',
              'beside the reader': false,
            },
          );
        },
      );
    },
  );

  group(
    'Given a data folder the app\'s build b1 filled with Cursor\'s SDK beside Grok\'s reader, zod, which it needs, gone from it since, and the app\'s build b2, whose lock names the same SDK,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/data', {
          'filled': 'b1\n',
          'grok/package-lock.json': sdkLock,
          'grok/node_modules/@cursor/sdk/package.json': '{}',
        });
        await writeFiles('$root/b2', {
          'config/changes.json': changesOf('b2'),
          'grok/package-lock.json': sdkLock,
        });
      });

      test(
        'when the server starts from b2, '
        'then its data folder is filled, with none of that SDK in it, which it fetches whole.',
        () async {
          final filled = await fill(root, 'b2');

          expect(
            {
              'filled': filled,
              'SDK': GrokSdk(
                lock: '$root/data/grok/package-lock.json',
                folder: '$root/data/grok-sdk',
              ).ready,
              'beside the reader': Directory(
                '$root/data/grok/node_modules',
              ).existsSync(),
            },
            {'filled': true, 'SDK': null, 'beside the reader': false},
          );
        },
      );
    },
  );

  group(
    'Given a data folder filled from the app\'s build b1, whose hook you edited since,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'hooks/on-stop.sh': '#!/bin/sh\nexit 0\n',
        });
        await fill(root, 'b1');
        await writeFiles('$root/data', {
          'hooks/on-stop.sh': '#!/bin/sh\necho yours\n',
        });
      });

      test('when the server starts again from b1, '
          'then the hook stays as you edited it.', () async {
        await fill(root, 'b1');

        expect(
          textAt('$root/data/hooks/on-stop.sh'),
          '#!/bin/sh\necho yours\n',
        );
      });
    },
  );

  group(
    'Given a data folder filled from the app\'s build b1, and the app\'s build b2, which drops b1\'s hook on-stop.sh, adds on-start.sh, and changes the config and the agents\' CLI,',
    () {
      late String root;

      setUpAll(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/production.yaml': 'production of b1\n',
          'config/changes.json': changesOf('b1'),
          'hooks/on-stop.sh': '#!/bin/sh\nexit 0\n',
          'ruddr': '#!/bin/sh\necho b1\n',
        });
        await fill(root, 'b1');
        await writeFiles('$root/b2', {
          'config/production.yaml': 'production of b2\n',
          'config/changes.json': changesOf('b2'),
          'hooks/on-start.sh': '#!/bin/sh\nexit 0\n',
          'ruddr': '#!/bin/sh\necho b2\n',
        });
      });

      group('when the server starts from b2,', () {
        setUpAll(() async {
          await fill(root, 'b2');
        });

        test('then the hooks are b2\'s alone.', () {
          expect(
            [
              for (final entity in Directory('$root/data/hooks').listSync())
                entity.path.split('/').last,
            ],
            ['on-start.sh'],
          );
        });

        test('then the config is b2\'s.', () {
          expect(
            textAt('$root/data/config/production.yaml'),
            'production of b2\n',
          );
        });

        test('then the agents\' CLI is b2\'s.', () {
          expect(textAt('$root/home/.local/bin/ruddr'), '#!/bin/sh\necho b2\n');
        });
      });
    },
  );

  group(
    'Given a role b1 shipped that you haven\'t edited since, and the app\'s builds b2 and b3, which each change it,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/implementer.md': 'Implement, b1.\n',
        });
        await fill(root, 'b1');
        await writeFiles('$root/b2', {
          'config/changes.json': changesOf('b2'),
          'roles/implementer.md': 'Implement, b2.\n',
        });
        await writeFiles('$root/b3', {
          'config/changes.json': changesOf('b3'),
          'roles/implementer.md': 'Implement, b3.\n',
        });
      });

      test('when the server starts from b2, then from b3, '
          'then the role is b3\'s.', () async {
        await fill(root, 'b2');
        await fill(root, 'b3');

        expect(textAt('$root/data/roles/implementer.md'), 'Implement, b3.\n');
      });
    },
  );

  group(
    'Given a role b1 shipped that you edited since, and the app\'s builds b2 and b3, which each change it,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/implementer.md': 'Implement, b1.\n',
        });
        await fill(root, 'b1');
        await writeFiles('$root/data', {
          'roles/implementer.md': 'Implement, yours.\n',
        });
        await writeFiles('$root/b2', {
          'config/changes.json': changesOf('b2'),
          'roles/implementer.md': 'Implement, b2.\n',
        });
        await writeFiles('$root/b3', {
          'config/changes.json': changesOf('b3'),
          'roles/implementer.md': 'Implement, b3.\n',
        });
      });

      test('when the server starts from b2, then from b3, '
          'then your edit stays.', () async {
        await fill(root, 'b2');
        await fill(root, 'b3');

        expect(
          textAt('$root/data/roles/implementer.md'),
          'Implement, yours.\n',
        );
      });
    },
  );

  group(
    'Given a role of yours from before roles.shipped, and the app\'s build b1, which ships a role of that name,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/data', {
          'roles/implementer.md': 'Implement, yours.\n',
        });
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/implementer.md': 'Implement, b1.\n',
        });
      });

      test('when the server starts from b1, '
          'then yours stays.', () async {
        await fill(root, 'b1');

        expect(
          textAt('$root/data/roles/implementer.md'),
          'Implement, yours.\n',
        );
      });
    },
  );

  group(
    'Given a role that\'s a link of yours to your own file, and the app\'s build b1, which ships a role of that name,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/mine', {
          'implementer.md': 'Implement, mine.\n',
        });
        await Directory('$root/data/roles').create(recursive: true);
        await Link(
          '$root/data/roles/implementer.md',
        ).create('$root/mine/implementer.md');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/implementer.md': 'Implement, b1.\n',
        });
      });

      test('when the server starts from b1, '
          'then the link stays, to your file.', () async {
        await fill(root, 'b1');

        expect(
          [
            Link('$root/data/roles/implementer.md').targetSync(),
            textAt('$root/mine/implementer.md'),
          ],
          ['$root/mine/implementer.md', 'Implement, mine.\n'],
        );
      });
    },
  );

  group(
    'Given your own team.yaml in the data folder, and the app\'s build b1, which ships another,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/data', {'team.yaml': 'team of yours\n'});
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'team.yaml': 'team of b1\n',
        });
      });

      test('when the server starts from b1, '
          'then yours stays.', () async {
        await fill(root, 'b1');

        expect(textAt('$root/data/team.yaml'), 'team of yours\n');
      });
    },
  );

  group(
    'Given the app\'s build b1, with a role, and a data folder whose roles is a file, so its fill fails,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/implementer.md': 'Implement, b1.\n',
        });
        await writeFiles('$root/data', {'roles': 'not a folder\n'});
        await fill(root, 'b1');
      });

      test('when that file goes and the server starts from b1 again, '
          'then the role is copied in.', () async {
        await File('$root/data/roles').delete();

        await fill(root, 'b1');

        expect(textAt('$root/data/roles/implementer.md'), 'Implement, b1.\n');
      });
    },
  );

  group(
    'Given the data folder filled from the app\'s build b1, and a fill from b2, with its own config and a role, that failed at the roles once it had replaced the config,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'config/production.yaml': 'production of b1\n',
        });
        await writeFiles('$root/b2', {
          'config/changes.json': changesOf('b2'),
          'config/production.yaml': 'production of b2\n',
          'roles/implementer.md': 'Implement, b2.\n',
        });
        await fill(root, 'b1');
        await writeFiles('$root/data', {'roles': 'not a folder\n'});
        await fill(root, 'b2');
      });

      test('when the server starts from b1 again, '
          'then the config is b1\'s.', () async {
        await fill(root, 'b1');

        expect(
          textAt('$root/data/config/production.yaml'),
          'production of b1\n',
        );
      });
    },
  );

  /// install.sh's fill of [root]'s data folder, `data/`, from its bundle
  /// [bundle]: the roles and team.yaml alone (S282). What it couldn't copy
  /// whole.
  Future<List<String>> fillForInstall(String root, String bundle) =>
      fillRoles(from: '$root/$bundle', to: '$root/data');

  group(
    'Given the bundle b1, with the reviewer role and team.yaml, and no data folder,',
    () {
      late String root;
      late List<String> failed;

      setUpAll(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/reviewer.md': 'Review, b1.\n',
          'team.yaml': 'team of b1\n',
        });
      });

      group('when install.sh fills the roles and team.yaml from it,', () {
        setUpAll(() async {
          failed = await fillForInstall(root, 'b1');
        });

        test('then it names nothing it couldn\'t copy.', () {
          expect(failed, isEmpty);
        });

        test(
          'then the role and team.yaml are in, and roles.shipped records the role as shipped.',
          () {
            expect(
              [
                textAt('$root/data/roles/reviewer.md'),
                textAt('$root/data/team.yaml'),
                textAt('$root/data/roles.shipped'),
              ],
              [
                'Review, b1.\n',
                'team of b1\n',
                '${hashOf('Review, b1.\n')}  reviewer.md\n',
              ],
            );
          },
        );

        test('then nothing else of the bundle is in the data folder.', () {
          expect(
            [
              for (final entity in Directory(
                '$root/data',
              ).listSync(recursive: true))
                if (entity is File) entity.path.substring(root.length + 6),
            ]..sort(),
            ['roles.shipped', 'roles/reviewer.md', 'team.yaml'],
          );
        });
      });
    },
  );

  group(
    'Given the bundle b1, with the reviewer role, and a data folder where a folder stands at the reviewer\'s copy, roles/.reviewer.md.part,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'config/changes.json': changesOf('b1'),
          'roles/reviewer.md': 'Review, b1.\n',
        });
        await writeFiles('$root/data', {
          'roles/.reviewer.md.part/blocked': 'a folder\n',
        });
      });

      test('when install.sh fills from it, '
          'then it names the roles, the reviewer not in.', () async {
        final failed = await fillForInstall(root, 'b1');

        expect(
          [failed, textAt('$root/data/roles/reviewer.md')],
          [
            ['roles'],
            null,
          ],
        );
      });

      test('when install.sh fills from it twice, '
          'then the reviewer is in, whole.', () async {
        await fillForInstall(root, 'b1');

        final failed = await fillForInstall(root, 'b1');

        expect(
          [failed, textAt('$root/data/roles/reviewer.md')],
          [<String>[], 'Review, b1.\n'],
        );
      });
    },
  );

  group(
    'Given coordinator 1 and reviewer 1 filled from a bundle, then a fill of coordinator 2 and reviewer 2 whose copy of the reviewer failed, a folder standing at its copy, and a bundle of coordinator 3 and reviewer 3,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        for (final (bundle, number) in [('b1', 1), ('b2', 2), ('b3', 3)]) {
          await writeFiles('$root/$bundle', {
            'roles/coordinator.md': 'coordinator $number\n',
            'roles/reviewer.md': 'reviewer $number\n',
          });
        }
        await fillForInstall(root, 'b1');
        await writeFiles('$root/data', {
          'roles/.reviewer.md.part/blocked': 'a folder\n',
        });
        await fillForInstall(root, 'b2');
      });

      test(
        'when install.sh fills from the third bundle, '
        'then both are coordinator 3 and reviewer 3, as you edited neither.',
        () async {
          await fillForInstall(root, 'b3');

          expect(
            [
              textAt('$root/data/roles/coordinator.md'),
              textAt('$root/data/roles/reviewer.md'),
            ],
            ['coordinator 3\n', 'reviewer 3\n'],
          );
        },
      );
    },
  );

  group(
    'Given coordinator 1 filled from a bundle, and a bundle of coordinator 2, with a folder standing where roles.shipped is written, roles.shipped.part,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {
          'roles/coordinator.md': 'coordinator 1\n',
        });
        await writeFiles('$root/b2', {
          'roles/coordinator.md': 'coordinator 2\n',
        });
        await fillForInstall(root, 'b1');
        await writeFiles('$root/data', {
          'roles.shipped.part/blocked': 'a folder\n',
        });
      });

      test(
        'when install.sh fills from coordinator 2, '
        'then it names the roles, and leaves coordinator 1, as its record comes first.',
        () async {
          final failed = await fillForInstall(root, 'b2');

          expect(
            [failed, textAt('$root/data/roles/coordinator.md')],
            [
              ['roles'],
              'coordinator 1\n',
            ],
          );
        },
      );

      test(
        'when install.sh fills from coordinator 2, the folder goes, and it fills from coordinator 3, '
        'then the coordinator is coordinator 3, as you never edited it.',
        () async {
          await fillForInstall(root, 'b2');
          await Directory(
            '$root/data/roles.shipped.part',
          ).delete(recursive: true);
          await writeFiles('$root/b3', {
            'roles/coordinator.md': 'coordinator 3\n',
          });

          await fillForInstall(root, 'b3');

          expect(textAt('$root/data/roles/coordinator.md'), 'coordinator 3\n');
        },
      );
    },
  );

  group(
    'Given coordinator 2 in the data folder, and roles.shipped recording coordinator 1 and coordinator 2 for it, as a fill of coordinator 2 cut short once it moved coordinator 2 in leaves them,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/data', {
          'roles/coordinator.md': 'coordinator 2\n',
          'roles.shipped':
              '${hashOf('coordinator 1\n')}  coordinator.md\n'
              '${hashOf('coordinator 2\n')}  coordinator.md\n',
        });
        await writeFiles('$root/b3', {
          'roles/coordinator.md': 'coordinator 3\n',
        });
      });

      test(
        'when install.sh fills from a bundle of coordinator 3, '
        'then the coordinator is coordinator 3, as you never edited it.',
        () async {
          await fillForInstall(root, 'b3');

          expect(textAt('$root/data/roles/coordinator.md'), 'coordinator 3\n');
        },
      );
    },
  );

  group(
    'Given a bundle with team.yaml, and a data folder where a folder stands at its copy, .team.yaml.part,',
    () {
      late String root;

      setUp(() async {
        root = await newScratch('data-fill');
        await writeFiles('$root/b1', {'team.yaml': 'team of b1\n'});
        await writeFiles('$root/data', {
          '.team.yaml.part/blocked': 'a folder\n',
        });
      });

      test(
        'when install.sh fills from it, '
        'then it names team.yaml, and there\'s none in the data folder.',
        () async {
          final failed = await fillForInstall(root, 'b1');

          expect(
            [failed, textAt('$root/data/team.yaml')],
            [
              ['team.yaml'],
              null,
            ],
          );
        },
      );
    },
  );
}
