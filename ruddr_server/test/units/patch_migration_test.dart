import 'dart:io';

import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

/// A patch's own migrations, as git writes the patch (S496): the folders
/// it adds under its Serverpod server package's `migrations/`, each named
/// in the lines it adds to its registry.
void main() {
  group(
    'Given a repository whose Serverpod server package is in tide server, a folder whose name has a space, at its migration 20261201000000000,',
    () {
      late Directory repository;

      setUp(() async {
        repository = await Directory.systemTemp.createTemp('tide.');
        await _git(repository.path, ['init', '-q']);
        await _written(repository.path, {
          'tide server/migrations/migration_registry.txt':
              '### The registry of tide\'s migrations.\n20261201000000000\n',
          'tide server/migrations/20261201000000000/migration.sql':
              'BEGIN;\nCOMMIT;\n',
        });
        await _git(repository.path, ['add', '-A']);
        await _git(repository.path, [
          '-c',
          'user.name=Tide',
          '-c',
          'user.email=tide@example.com',
          'commit',
          '-q',
          '-m',
          'tide',
        ]);
      });

      tearDown(() => repository.delete(recursive: true));

      test(
        'when git\'s patch of a unit adding its migration 20261202000000000 is read, '
        'then its migration is that one, in package tide server, its file there new.',
        () async {
          await _written(repository.path, {
            'tide server/migrations/migration_registry.txt':
                '### The registry of tide\'s migrations.\n'
                '20261201000000000\n20261202000000000\n',
            'tide server/migrations/20261202000000000/migration.sql':
                'BEGIN;\nCOMMIT;\n',
          });
          await _git(repository.path, ['add', '-A']);
          final patch = await _git(repository.path, ['diff', '--cached']);

          final own = PatchMigration.of(
            patch,
            'tide server/migrations/migration_registry.txt',
          );

          expect(
            [own?.package, own?.versions, own?.files],
            [
              'tide server',
              ['20261202000000000'],
              ['tide server/migrations/20261202000000000/migration.sql'],
            ],
          );
        },
      );

      test(
        'when git\'s patch of a unit adding its migration 20261130000000000 after that one is read, '
        'then its lines name none it follows, as the one before it comes after it by its name (S769).',
        () async {
          await _written(repository.path, {
            'tide server/migrations/migration_registry.txt':
                '### The registry of tide\'s migrations.\n'
                '20261201000000000\n20261130000000000\n',
            'tide server/migrations/20261130000000000/migration.sql':
                'BEGIN;\nCOMMIT;\n',
          });
          await _git(repository.path, ['add', '-A']);
          final patch = await _git(repository.path, ['diff', '--cached']);

          final own = PatchMigration.of(
            patch,
            'tide server/migrations/migration_registry.txt',
          );

          expect(
            [own?.versions, own?.predecessors],
            [
              ['20261130000000000'],
              [null],
            ],
          );
        },
      );

      test(
        'when git\'s patch of a unit adding its migrations 20261202000000000 and 20261204000000000, a sibling\'s 20261203000000000 between them there already, is read, '
        'then its lines say its first follows 20261201000000000, and its second the sibling\'s (S769).',
        () async {
          await _written(repository.path, {
            'tide server/migrations/migration_registry.txt':
                '### The registry of tide\'s migrations.\n'
                '20261201000000000\n20261203000000000\n',
            'tide server/migrations/20261203000000000/migration.sql':
                'BEGIN;\nCOMMIT;\n',
          });
          await _git(repository.path, ['add', '-A']);
          await _git(repository.path, [
            '-c',
            'user.name=Tide',
            '-c',
            'user.email=tide@example.com',
            'commit',
            '-q',
            '-m',
            'sibling',
          ]);
          await _written(repository.path, {
            'tide server/migrations/migration_registry.txt':
                '### The registry of tide\'s migrations.\n'
                '20261201000000000\n20261202000000000\n'
                '20261203000000000\n20261204000000000\n',
            'tide server/migrations/20261202000000000/migration.sql':
                'BEGIN;\nCOMMIT;\n',
            'tide server/migrations/20261204000000000/migration.sql':
                'BEGIN;\nCOMMIT;\n',
          });
          await _git(repository.path, ['add', '-A']);
          final patch = await _git(repository.path, ['diff', '--cached']);

          final own = PatchMigration.of(
            patch,
            'tide server/migrations/migration_registry.txt',
          );

          expect(
            [own?.versions, own?.predecessors],
            [
              ['20261202000000000', '20261204000000000'],
              ['20261201000000000', '20261203000000000'],
            ],
          );
        },
      );
    },
  );
}

/// Writes [files] in [folder], by their paths from it (mechanics only).
Future<void> _written(String folder, Map<String, String> files) async {
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('$folder/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }
}

/// What git says to [args] in [folder], its configuration the machine's
/// left out (mechanics only).
Future<String> _git(String folder, List<String> args) async {
  final ran = await Process.run(
    'git',
    args,
    workingDirectory: folder,
    environment: {'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1'},
  );
  if (ran.exitCode != 0) {
    throw StateError('git ${args.join(' ')}: ${ran.stderr}');
  }
  return '${ran.stdout}';
}
