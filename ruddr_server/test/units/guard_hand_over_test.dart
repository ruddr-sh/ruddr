import 'dart:io';

import 'package:test/test.dart';

import '../machine/support/disk_folders.dart' show worktreeAt;
import '../projects/support/folders.dart';
import '../support/executables.dart';
import '../team/support/team_support.dart' show gitRepository;
import 'support/guard_runs.dart';

/// One guard for the machine (L526; guarded-test.sh, `GUARD_OWN_COPY`): a
/// copy started from a worktree hands its run over to the copy at the same
/// path in its repository's main checkout, with its folder, its words, its
/// environment and its exit, before it writes anything; it runs the run
/// itself where that checkout has no copy, where it is that checkout's
/// own, and with GUARD_OWN_COPY=1. A run starts without GIT_DIR,
/// GIT_WORK_TREE and GIT_INDEX_FILE, which another repository's tool set,
/// unset before the hand-over reads git. Each makes a scratch repository, atlas,
/// with a worktree, and puts this checkout's guard and a stand-in that
/// notes how it was run at the guard's path in them.
void main() {
  group(
    'Given a worktree of atlas holding this checkout\'s guard, '
    'and atlas\'s main checkout holding at the same path a guard that notes its folder, ATLAS_MARK and its words, then ends with 3,',
    () {
      late String folder;
      late String tree;
      late String noted;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        final main = await gitRepository(name: 'atlas');
        tree = '${Directory(main).parent.path}/atlas-tree';
        await worktreeAt(main, tree);
        copyExecutable(guardScript, '$tree/$_guardPath');
        noted = '$folder/noted';
        writeExecutable('$main/$_guardPath', _noting(noted, exit: 3));
      });

      group(
        'when a run of echo "two words" is guarded by the worktree\'s copy from the worktree\'s notes folder, with ATLAS_MARK=kept and GUARD_OWN_COPY=0,',
        () {
          late GuardRun run;
          late int exit;

          setUpAll(() async {
            await Directory('$tree/notes').create();
            run = await GuardRun.start(
              folder,
              {'GUARD_OWN_COPY': '0', 'ATLAS_MARK': 'kept'},
              ['echo', 'two words'],
              at: '$tree/notes',
              guard: '$tree/$_guardPath',
            );
            exit = await run.ended;
          });

          test(
            'then the main checkout\'s copy ran it in the worktree\'s notes folder.',
            () {
              expect(File(noted).readAsLinesSync().first, '$tree/notes');
            },
          );

          test(
            'then it ran it with ATLAS_MARK as it was, kept.',
            () {
              expect(File(noted).readAsLinesSync()[1], 'kept');
            },
          );

          test(
            'then it ran it with its words as they were: the log, echo and "two words".',
            () {
              expect(File(noted).readAsLinesSync().sublist(2), [
                run.log,
                'echo',
                'two words',
              ]);
            },
          );

          test('then the run ends with the main checkout\'s exit, 3.', () {
            expect(exit, 3);
          });

          test(
            'then the worktree\'s copy wrote nothing first: no ledger and no log.',
            () {
              expect(
                (
                  Directory('$folder/state').existsSync(),
                  File(run.log).existsSync(),
                ),
                (false, false),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a worktree of atlas holding this checkout\'s guard, '
    'and atlas\'s main checkout holding at the same path a guard that notes it ran, then runs its command into its log, '
    'and another repository, harbor,',
    () {
      late String folder;
      late String tree;
      late String harbor;
      late String noted;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        final main = await gitRepository(name: 'atlas');
        tree = '${Directory(main).parent.path}/atlas-tree';
        await worktreeAt(main, tree);
        copyExecutable(guardScript, '$tree/$_guardPath');
        noted = '$folder/noted';
        writeExecutable(
          '$main/$_guardPath',
          '#!/bin/bash\n'
              'echo ran > $noted\n'
              'log=\$1; shift\n'
              '"\$@" > "\$log"\n',
        );
        harbor = await gitRepository(name: 'harbor');
      });

      group(
        'when a run of a command that prints GIT_DIR, GIT_WORK_TREE and GIT_INDEX_FILE is guarded by the worktree\'s copy with the three set to harbor\'s, as another repository\'s tool sets them,',
        () {
          late GuardRun run;

          setUpAll(() async {
            run = await GuardRun.start(
              folder,
              {
                'GUARD_OWN_COPY': '0',
                'GIT_DIR': '$harbor/.git',
                'GIT_WORK_TREE': harbor,
                'GIT_INDEX_FILE': '$harbor/.git/index',
              },
              [
                'sh',
                '-c',
                'echo "GIT_DIR=\${GIT_DIR-} GIT_WORK_TREE=\${GIT_WORK_TREE-} '
                    'GIT_INDEX_FILE=\${GIT_INDEX_FILE-}"',
              ],
              at: tree,
              guard: '$tree/$_guardPath',
            );
            await run.ended;
          });

          test('then it still goes by the main checkout\'s copy.', () {
            expect(File(noted).readAsStringSync(), 'ran\n');
          });

          test('then its command prints none of the three.', () {
            expect(run.logLines, [
              'GIT_DIR= GIT_WORK_TREE= GIT_INDEX_FILE=',
            ]);
          });

          test(
            'then the guard says on one line that it unset the three.',
            () {
              expect(
                run.lines.where((line) => line.startsWith('GUARD: unset ')),
                [
                  'GUARD: unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE, '
                      'which would point the run\'s git at another repository',
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a worktree of atlas holding this checkout\'s guard, and atlas\'s main checkout no guard,',
    () {
      late String folder;
      late String tree;

      setUp(() async {
        folder = await scratchFolder('guard');
        final main = await gitRepository(name: 'atlas');
        tree = '${Directory(main).parent.path}/atlas-tree';
        await worktreeAt(main, tree);
        copyExecutable(guardScript, '$tree/$_guardPath');
      });

      test(
        'when a run of echo ran is guarded by the worktree\'s copy at once, with GUARD_OWN_COPY=0, '
        'then that copy runs it itself: it ends with 0, its log holding ran and the guard\'s summary.',
        () async {
          final run = await GuardRun.start(
            folder,
            {..._atOnce, 'GUARD_OWN_COPY': '0'},
            ['echo', 'ran'],
            at: tree,
            guard: '$tree/$_guardPath',
          );
          final exit = await run.ended;

          expect(
            (
              exit,
              run.logLines.contains('ran'),
              run.logLines.any((line) => line.startsWith('GUARD SUMMARY: ')),
            ),
            (0, true, true),
          );
        },
      );
    },
  );

  group(
    'Given a worktree of atlas holding this checkout\'s guard, '
    'and atlas\'s main checkout holding at the same path a guard that notes how it was run, then ends with 3,',
    () {
      late String folder;
      late String tree;
      late String noted;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        final main = await gitRepository(name: 'atlas');
        tree = '${Directory(main).parent.path}/atlas-tree';
        await worktreeAt(main, tree);
        copyExecutable(guardScript, '$tree/$_guardPath');
        noted = '$folder/noted';
        writeExecutable('$main/$_guardPath', _noting(noted, exit: 3));
      });

      group(
        'when a run of echo ran is guarded by the worktree\'s copy at once, with GUARD_OWN_COPY=1,',
        () {
          late GuardRun run;
          late int exit;

          setUpAll(() async {
            run = await GuardRun.start(
              folder,
              {..._atOnce, 'GUARD_OWN_COPY': '1'},
              ['echo', 'ran'],
              at: tree,
              guard: '$tree/$_guardPath',
            );
            exit = await run.ended;
          });

          test(
            'then the worktree\'s copy runs it itself: it ends with 0, its log holding ran and the guard\'s summary.',
            () {
              expect(
                (
                  exit,
                  run.logLines.contains('ran'),
                  run.logLines.any(
                    (line) => line.startsWith('GUARD SUMMARY: '),
                  ),
                ),
                (0, true, true),
              );
            },
          );

          test('then the main checkout\'s copy never ran.', () {
            expect(File(noted).existsSync(), isFalse);
          });
        },
      );
    },
  );

  group(
    'Given atlas\'s main checkout holding this checkout\'s guard, '
    'and a worktree of atlas holding at the same path a guard that notes how it was run, then ends with 3,',
    () {
      late String folder;
      late String main;
      late String noted;

      setUpAll(() async {
        folder = await scratchFolder('guard');
        main = await gitRepository(name: 'atlas');
        final tree = '${Directory(main).parent.path}/atlas-tree';
        await worktreeAt(main, tree);
        copyExecutable(guardScript, '$main/$_guardPath');
        noted = '$folder/noted';
        writeExecutable('$tree/$_guardPath', _noting(noted, exit: 3));
      });

      group(
        'when a run of echo ran is guarded by the main checkout\'s copy at once, with GUARD_OWN_COPY=0,',
        () {
          late GuardRun run;
          late int exit;

          setUpAll(() async {
            run = await GuardRun.start(
              folder,
              {..._atOnce, 'GUARD_OWN_COPY': '0'},
              ['echo', 'ran'],
              at: main,
              guard: '$main/$_guardPath',
            );
            exit = await run.ended;
          });

          test(
            'then that copy runs it itself: it ends with 0, its log holding ran and the guard\'s summary.',
            () {
              expect(
                (
                  exit,
                  run.logLines.contains('ran'),
                  run.logLines.any(
                    (line) => line.startsWith('GUARD SUMMARY: '),
                  ),
                ),
                (0, true, true),
              );
            },
          );

          test('then the worktree\'s copy never ran.', () {
            expect(File(noted).existsSync(), isFalse);
          });
        },
      );
    },
  );
}

/// The guard's path from a repository's top.
const _guardPath =
    '.agents/skills/design-qa-coordinator/scripts/guarded-test.sh';

/// The guard's settings of a run that starts at once, small, capped at
/// 256M and one CPU, sampled each second and keeping no floor (mechanics
/// only).
const _atOnce = {
  'GUARD_PROFILE': 'small',
  'MAX_MEMORY': '256M',
  'MAX_CPUS': '1',
  'GUARD_WAIT': '0',
  'GUARD_CPU_WAIT': '0',
  'SAMPLE_SECONDS': '1',
  'MIN_DISK_MB': '0',
  'MIN_AVAILABLE_MB': '0',
};

/// A stand-in guard that writes to [noted], a line each, the folder it
/// runs in, ATLAS_MARK and each of its words, then ends with [exit]
/// (mechanics only).
String _noting(String noted, {required int exit}) =>
    '#!/bin/bash\n'
    '{ pwd -P; echo "\$ATLAS_MARK"; printf \'%s\\n\' "\$@"; } > $noted\n'
    'exit $exit\n';
