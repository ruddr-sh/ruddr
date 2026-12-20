import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';

/// A land under way as S538 renamed lands' worktrees, from `land-<key>` to
/// `land_<key>`, goes on in the worktree its row names, as it made it: a
/// server that comes back on it then checks and commits it there, rebased
/// on its branch's tip, as on one made after (S538;
/// ReviewWorktrees.prepareLand).
void main() {
  withServerpod(
    'A land under way as its worktree\'s name changed',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checker one, a project\'s check that notes each tree it checks, part server, of server/, whose check waits at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    after: bash $scripts/after.sh
    check: '${notingCheck(scripts)}'
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await pool.afterWaitsFor('S79');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, you land S80, you commit a docs.md of your own through the queue, S80\'s check passes, '
            'and the server stops, S80\'s worktree and its check\'s files are named as a land made them before S538, land-<key>, its row naming that worktree, and the server starts again, '
            'and S79\'s script ends,',
            () {
              late List<NotedCheck> s80;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                await pool.land('S80');
                final checks = await untilGated(pool.scripts, 2);
                await File(
                  '${pool.repository}/docs.md',
                ).writeAsString('The queue\n');
                await pool.world.git(pool.repository, ['add', 'docs.md']);
                await pool.world.units.commit(
                  pool.coordinator.token,
                  message: 'docs: Note the queue',
                );
                await sayAt(await pool.checkOf('S80', checks), 'pass');
                await pool.untilPhase('S80', LandPhase.committing);
                await pool.world.restart(
                  whileDown: () async => _namedAsBeforeS538(
                    await pool.landOf('S80'),
                    pool,
                    sessionBuilder,
                  ),
                );
                await sayAt(script, 'pass');
                await pool.untilLanded('S80');
                s80 = [
                  for (final noted in notedChecks(pool.scripts))
                    if (noted.staged.contains('server/s80.txt')) noted,
                ];
                landed = await pool.landed();
              });

              test(
                'then its project\'s check ran twice: on its checker, on main after S79, then in its commit, on main with your commit.',
                () {
                  expect(s80, [
                    (head: 'feat: Add S79', staged: 'server/s80.txt'),
                    (head: 'docs: Note the queue', staged: 'server/s80.txt'),
                  ]);
                },
              );

              test('then main holds S79, your commit, then S80.', () {
                expect(landed, [
                  'feat: Add S79',
                  'docs: Note the queue',
                  'feat: Add S80',
                ]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Names [land]'s worktree, and its check's files beside it, as a land
/// made them before S538, `land-<key>` and `land-<key>.log`, and its row
/// that worktree, as a land under way then has them (mechanics only).
Future<void> _namedAsBeforeS538(
  UnitLand land,
  LandPool pool,
  TestSessionBuilder sessionBuilder,
) async {
  final now = land.worktree!;
  final folder = now.substring(0, now.lastIndexOf('/'));
  final name = now.substring(folder.length + 1);
  final before = name.replaceFirst('land_', 'land-');
  await pool.world.git(pool.repository, [
    'worktree',
    'move',
    now,
    '$folder/$before',
  ]);
  for (final file in Directory(folder).listSync().whereType<File>()) {
    final named = file.path.substring(folder.length + 1);
    if (named.startsWith('$name.')) {
      file.renameSync('$folder/$before${named.substring(name.length)}');
    }
  }
  await UnitLand.db.updateRow(
    sessionBuilder.build(),
    land.copyWith(worktree: '$folder/$before'),
  );
}
