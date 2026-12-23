import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/projects/folder_work.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/land_gates.dart';

/// A repository's git work for reviews and lands goes one at a time on
/// each of two lines, apart by what it touches (S599): a check in a
/// scratch index never waits for a worktree being made or removed, nor
/// for a worktree's make of a migration, as it makes its own in a folder
/// of its own, and two repositories' work never waits for each other.
void main() {
  group(
    'Given two git repositories, atlas and harbor, each with one commit, '
    'and a git that holds each worktree add in atlas till it\'s told to go on,',
    () {
      late String atlas;
      late String harbor;
      late String scripts;
      late ReviewWorktrees worktrees;

      setUpAll(() async {
        atlas = await _repository('atlas');
        harbor = await _repository('harbor');
        scripts = await gatedFolder();
        final own = '${Process.runSync('sh', ['-c', 'command -v git']).stdout}'
            .trim();
        writeExecutable(
          '$scripts/git',
          '#!/bin/sh\n'
              'if [ "\$1" = -C ] && [ "\$3" = worktree ] && [ "\$4" = add ]; then\n'
              '  case "\$2" in $atlas*) touch $scripts/held; read go < $scripts/gate;; esac\n'
              'fi\n'
              'exec $own "\$@"\n',
        );
        worktrees = ReviewWorktrees(
          git: '$scripts/git',
          environment: scratchGit,
          work: FolderWork(),
        );
      });

      group(
        'when unit S1\'s review worktree in atlas is asked, and held there, '
        'and meanwhile a check of no patches in atlas and unit S2\'s review worktree in harbor are asked, '
        'and atlas\'s git then goes on,',
        () {
          late String? checked;
          late bool harborMade;
          late bool atlasHeld;
          late bool atlasMade;

          setUpAll(() async {
            final first = worktrees.prepare(atlas, 'S1', const []);
            await until(
              () => File('$scripts/held').existsSync(),
              what: 'atlas\'s worktree add held',
            );
            // atlas's git goes on whatever these do, so a wait that comes
            // back ends here, not in the teardown.
            try {
              checked = await worktrees
                  .check(
                    atlas,
                    const [],
                    what: ReviewWorktrees.reviewOf(const ['S1']),
                  )
                  .timeout(hangAfter);
              final second = await worktrees
                  .prepare(harbor, 'S2', const [])
                  .timeout(hangAfter);
              harborMade = await Directory(second.path).exists();
              atlasHeld = !await Directory(
                await worktrees.pathOf(atlas, 'S1'),
              ).exists();
            } finally {
              await say(scripts, 'go');
            }
            atlasMade = await Directory(
              (await first.timeout(hangAfter)).path,
            ).exists();
          });

          test(
            'then the check in atlas says its patches apply while atlas\'s worktree is held (S599).',
            () {
              expect(checked, isNull);
            },
          );

          test(
            'then S2\'s review worktree in harbor is made while S1\'s in atlas is still held (S599).',
            () {
              expect([harborMade, atlasHeld], [true, true]);
            },
          );

          test(
            'then S1\'s review worktree in atlas is made once its git goes on (S599).',
            () {
              expect(atlasMade, isTrue);
            },
          );
        },
      );
    },
  );

  group(
    'Given wharf, a git repository whose server package srv has a migration its second commit added, '
    'and a patch made on its first commit adding a migration of its own, and wharf\'s worktrees making a migration again, held there,',
    () {
      late String wharf;
      late String patch;
      late ReviewWorktrees worktrees;
      late Completer<void> made;

      setUpAll(() async {
        (wharf: wharf, patch: patch) = await _withMigrations('wharf');
        final dart = await scratchFolder('dart');
        // No packages to fetch here: a make ends at its first step.
        writeExecutable(
          '$dart/dart',
          '#!/bin/sh\necho "no packages here" >&2\nexit 1\n',
        );
        final remakes = MigrationRemakes(
          root: await scratchFolder('remakes'),
          dart: '$dart/dart',
        );
        worktrees = ReviewWorktrees(
          environment: scratchGit,
          work: FolderWork(),
          remakes: remakes,
        );
        made = Completer<void>();
        unawaited(remakes.of(wharf).locked(() => made.future));
      });

      group('when a check of the patch on wharf\'s tip is asked,', () {
        late String? checked;

        setUpAll(() async {
          // The worktrees' make ends whatever the check does, so a wait
          // that comes back ends here, not in the teardown.
          try {
            checked = await worktrees
                .check(
                  wharf,
                  [patch],
                  what: ReviewWorktrees.reviewOf(const ['S3']),
                  migrations: MigrationRemake.remake,
                )
                .timeout(hangAfter);
          } finally {
            made.complete();
          }
        });

        test(
          'then it answers while the worktrees\' make is held, its own make ended at fetching its packages (S599).',
          () {
            expect(checked, contains('dart pub get: no packages here'));
          },
        );
      });
    },
  );
}

/// A git repository named [name] with one commit (mechanics only).
Future<String> _repository(String name) async {
  final repository = await scratchFolder(name);
  for (final args in [
    ['init', '-q'],
    ['commit', '-q', '--allow-empty', '-m', 'One'],
  ]) {
    final ran = await Process.run(
      'git',
      ['-C', repository, ...args],
      environment: {
        ...scratchGit,
        'GIT_AUTHOR_NAME': 'Test',
        'GIT_AUTHOR_EMAIL': 'test@example.com',
        'GIT_COMMITTER_NAME': 'Test',
        'GIT_COMMITTER_EMAIL': 'test@example.com',
      },
    );
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
  }
  return repository;
}

/// wharf, a git repository named [name] whose server package `srv`, a
/// Serverpod one by its generator's settings and its pubspec, holds a
/// migration in its first commit and one more its second added, and the
/// patch made on the first that adds a migration of its own, so its
/// registry is its one conflict on the tip (mechanics only).
Future<({String wharf, String patch})> _withMigrations(String name) async {
  final repository = await _repository(name);
  Future<String> git(List<String> args) async {
    final ran = await Process.run(
      'git',
      ['-C', repository, ...args],
      environment: {
        ...scratchGit,
        'GIT_AUTHOR_NAME': 'Test',
        'GIT_AUTHOR_EMAIL': 'test@example.com',
        'GIT_COMMITTER_NAME': 'Test',
        'GIT_COMMITTER_EMAIL': 'test@example.com',
      },
    );
    if (ran.exitCode != 0) throw StateError('${ran.stderr}');
    return '${ran.stdout}';
  }

  Future<void> write(Map<String, String> files) async {
    for (final MapEntry(:key, :value) in files.entries) {
      await File('$repository/$key').create(recursive: true);
      await File('$repository/$key').writeAsString(value);
    }
  }

  const registry = 'srv/migrations/migration_registry.txt';
  await write({
    'srv/pubspec.yaml':
        'name: srv\ndev_dependencies:\n  serverpod_cli: 4.2.0\n',
    'srv/config/generator.yaml': 'type: server\n',
    registry: '20260101000000000\n',
    'srv/migrations/20260101000000000/migration.sql': '-- the first\n',
  });
  await git(['add', '-A']);
  await git(['commit', '-q', '-m', 'The first migration']);
  final first = (await git(['rev-parse', 'HEAD'])).trim();
  await write({
    registry: '20260101000000000\n20260103000000000\n',
    'srv/migrations/20260103000000000/migration.sql': '-- its own\n',
  });
  await git(['add', '-A']);
  final patch = '${await scratchFolder('patch')}/own.patch';
  await File(patch).writeAsString(
    await git(['diff', '--cached', '--binary', first]),
  );
  await git(['reset', '-q', '--hard', first]);
  await git(['clean', '-qfd']);
  await write({
    registry: '20260101000000000\n20260102000000000\n',
    'srv/migrations/20260102000000000/migration.sql': '-- the second\n',
  });
  await git(['add', '-A']);
  await git(['commit', '-q', '-m', 'The second migration']);
  return (wharf: repository, patch: patch);
}
