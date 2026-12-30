import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_pool.dart';

/// A land brings its files to the folder that has its branch, in every
/// project, an after-land script or none (S883): each as the branch has it,
/// but what was changed there by hand, which stays and is told. And your own
/// commit never takes back what landed, from a folder that never got it.
void main() {
  withServerpod(
    'The files a land brings',
    (sessionBuilder, _) {
      /// A team whose project app lands on main, with no after-land script,
      /// main holding [committed], and S80 passed, writing [writes] (mechanics
      /// only).
      Future<LandPool> teamOf({
        required Map<String, String> committed,
        required Map<String, String> writes,
        Future<void> Function()? landLook,
      }) => LandPool.start(
        sessionBuilder,
        projects: (_) => 'projects:\n  app:\n    branch: main\n',
        committed: committed,
        passed: {'S80': writes},
        landLook: landLook,
      );

      group(
        'Given a team whose project app lands on main with no after-land script, main holding notes.txt and old.txt,',
        () {
          late LandPool pool;

          setUp(() async {
            pool = await teamOf(
              committed: {'notes.txt': 'first\n', 'old.txt': 'old\n'},
              writes: {'notes.txt': 'first\nS80\n', 'changes/s80.md': 'S80\n'},
            );
          });

          test(
            'when S80 lands, changing notes.txt and adding changes/s80.md, '
            'then your folder holds both as main does, with nothing changed there.',
            () async {
              await pool.land('S80');
              await pool.world.units.lands;

              expect(
                [
                  await _text(pool, 'notes.txt'),
                  await _text(pool, 'changes/s80.md'),
                  await _status(pool),
                ],
                ['first\nS80\n', 'S80\n', ''],
              );
            },
          );

          test(
            'when S81 lands, taking old.txt away, '
            'then old.txt is gone from your folder, with nothing changed there.',
            () async {
              await pool.passedDeleting('S81', 'old.txt');
              await pool.land('S81');
              await pool.world.units.lands;

              expect(
                [
                  File('${pool.repository}/old.txt').existsSync(),
                  await _status(pool),
                ],
                [false, ''],
              );
            },
          );

          test(
            'when you changed old.txt without staging it, and S81 lands, taking it away, '
            'then old.txt stays as you have it, and you are told so.',
            () async {
              await pool.passedDeleting('S81', 'old.txt');
              await File('${pool.repository}/old.txt').writeAsString('mine\n');
              await pool.land('S81');
              await pool.world.units.lands;
              final line = await pool.world.lineIn(
                pool.coordinator,
                'unit S81 landed',
              );

              expect(
                [await _text(pool, 'old.txt'), line.single],
                [
                  'mine\n',
                  endsWith(
                    ' · your changes to old.txt in ${pool.repository} stay, '
                    'without what landed there',
                  ),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80, changing notes.txt and adding changes/s80.md, whose land is about to take your index\'s lock,',
        () {
          late _Looks looks;
          late LandPool pool;
          late HeldLand s80;

          setUp(() async {
            looks = _Looks();
            pool = await teamOf(
              committed: {'notes.txt': 'first\n'},
              writes: {'notes.txt': 'first\nS80\n', 'changes/s80.md': 'S80\n'},
              landLook: looks.look,
            );
            s80 = await pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await pool.land('S80');
            await s80.reached();
          });

          test(
            'when another git holds that lock as the land looks for it, and then lets it go, '
            'then your folder holds S80\'s files as main does.',
            () async {
              final lock = File('${pool.repository}/.git/index.lock');
              await lock.create();
              s80.goOn();
              await looks.foundHeld();
              await lock.delete();
              looks.goOn();
              await pool.world.units.lands;

              expect(
                [
                  await _text(pool, 'notes.txt'),
                  await _text(pool, 'changes/s80.md'),
                  await _status(pool),
                ],
                ['first\nS80\n', 'S80\n', ''],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80, changing notes.txt and adding changes/s80.md, whose land holds your index\'s lock, its files not brought yet,',
        () {
          late LandPool pool;
          late HeldLand s80;

          setUp(() async {
            pool = await teamOf(
              committed: {'notes.txt': 'first\n'},
              writes: {'notes.txt': 'first\nS80\n', 'changes/s80.md': 'S80\n'},
            );
            s80 = await pool.holdLand('S80', (land) => land.syncLock != null);
            await pool.land('S80');
            await s80.reached();
          });

          test(
            'when `git status` runs in your folder, and the land then goes on, '
            'then your folder holds S80\'s files as main does.',
            () async {
              await _status(pool);
              s80.goOn();
              await pool.world.units.lands;

              expect(
                [
                  await _text(pool, 'notes.txt'),
                  await _text(pool, 'changes/s80.md'),
                  await _status(pool),
                ],
                ['first\nS80\n', 'S80\n', ''],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, notes.txt changed in your folder without being staged, and S80, changing notes.txt too and adding changes/s80.md, whose land is about to take your index\'s lock, which another git holds,',
        () {
          late LandPool pool;
          late HeldLand s80;
          late File lock;

          setUpAll(() async {
            pool = await teamOf(
              committed: {'notes.txt': 'first\n'},
              writes: {'notes.txt': 'first\nS80\n', 'changes/s80.md': 'S80\n'},
            );
            await File(
              '${pool.repository}/notes.txt',
            ).writeAsString('first\nmine\n');
            s80 = await pool.holdLand(
              'S80',
              (land) => land.syncStartedAt != null,
            );
            await pool.land('S80');
            await s80.reached();
            lock = File('${pool.repository}/.git/index.lock');
            await lock.create();
          });

          group(
            'when the land goes on, that git ends once it did, and you commit with nothing staged,',
            () {
              late String short;
              late List<String> line;
              late String refused;
              late String notes;

              setUpAll(() async {
                s80.goOn();
                await pool.world.units.lands;
                await lock.delete();
                final land = (await pool.world.landsOf(
                  pool.coordinator,
                )).single;
                short = land.commit!.substring(0, 7);
                line = await pool.world.lineIn(
                  pool.coordinator,
                  'unit S80 landed',
                );
                refused = await _commits(pool);
                notes = await _text(pool, 'notes.txt');
              });

              test(
                'then you are told to bring changes/s80.md by git, and notes.txt, which you changed, by hand.',
                () {
                  expect(line, [
                    'unit S80 landed as $short, but ${pool.repository}\'s '
                        'index didn\'t take its files: bring each there, git '
                        'restore -SW --source $short -- <file>, then put what '
                        'landed in notes.txt, changed there, into yours by '
                        'hand, git show $short -- <file>',
                    'Unable to create \'${pool.repository}/.git/index.lock\': '
                        'File exists.',
                    'changes/s80.md',
                  ]);
                },
              );

              test('then your commit is refused, telling the two apart too.', () {
                expect(
                  refused,
                  'nothing is staged in ${pool.repository} but files as they '
                  'were before S80\'s land, $short, which failed as it brought '
                  'them there: bring each, git restore -SW --source $short -- '
                  '<file>, put what landed in notes.txt, changed there, into '
                  'yours by hand, git show $short -- <file>, or take it back '
                  'by a unit:\n'
                  'changes/s80.md',
                );
              });

              test('then notes.txt is as you have it.', () {
                expect(notes, 'first\nmine\n');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main with no after-land script, main holding notes.txt, which you changed in your folder without staging it,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await teamOf(
              committed: {'notes.txt': 'first\n'},
              writes: {'notes.txt': 'first\nS80\n', 'changes/s80.md': 'S80\n'},
            );
            await File(
              '${pool.repository}/notes.txt',
            ).writeAsString('first\nmine\n');
          });

          group('when S80 lands, changing notes.txt too,', () {
            late String notes;
            late String added;
            late String staged;
            late UnitLand land;
            late List<String> line;
            late String short;

            setUpAll(() async {
              await pool.land('S80');
              await pool.world.units.lands;
              notes = await _text(pool, 'notes.txt');
              added = await _text(pool, 'changes/s80.md');
              staged = await pool.world.git(pool.repository, [
                'diff',
                '--cached',
                '--name-only',
              ]);
              land = (await pool.world.landsOf(pool.coordinator)).single;
              line = await pool.world.lineIn(
                pool.coordinator,
                'unit S80 landed',
              );
              short = land.commit!.substring(0, 7);
            });

            test('then notes.txt stays as you have it, nothing staged.', () {
              expect([notes, staged], ['first\nmine\n', '']);
            });

            test('then the land\'s other file is in your folder.', () {
              expect(added, 'S80\n');
            });

            test('then S80\'s land ends landed, and its record names it.', () {
              expect(
                (land.phase, land.words),
                (
                  LandPhase.landed,
                  'your changes to notes.txt in ${pool.repository} stay, '
                      'without what landed there',
                ),
              );
            });

            test('then you are told, once, which file stayed yours.', () {
              expect(line, [
                'unit S80 landed as $short · your changes to notes.txt in '
                    '${pool.repository} stay, without what landed there',
              ]);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, whose last commit there changed notes.txt and added changes/s80.md, neither of which your folder ever got,',
        () {
          late LandPool pool;
          late String short;

          setUp(() async {
            pool = await teamOf(
              committed: {'notes.txt': 'first\n'},
              writes: const {'other.txt': 'S80\n'},
            );
            // After all the folder holds, as a land comes to one.
            short = await _movedOn(pool, {
              'notes.txt': 'first\nlanded\n',
              'changes/s80.md': 'landed\n',
            }, at: DateTime.now().add(const Duration(hours: 1)));
          });

          test(
            'when you stage all that reads as changed there with a file of yours, and commit it, '
            'then it\'s refused, naming both files and the commit they lack, and how to bring them.',
            () async {
              await File('${pool.repository}/mine.txt').writeAsString('mine\n');
              await pool.world.git(pool.repository, ['add', '-A']);

              final answer = await _commits(pool);

              expect(
                answer,
                'your commit would take back what landed: these files stand in '
                '${pool.repository} as before the commit beside each, which '
                'never came there. Bring each, git restore -SW --source $short '
                '-- <file>, then unit commit again, or take it back by a '
                'unit:\nchanges/s80.md · $short\nnotes.txt · $short',
              );
            },
          );

          test(
            'when you bring both as it says, stage a file of yours and commit it, '
            'then your commit lands with your file alone.',
            () async {
              await pool.world.git(pool.repository, [
                'restore',
                '-SW',
                '--source',
                short,
                '--',
                'notes.txt',
                'changes/s80.md',
              ]);
              await File('${pool.repository}/mine.txt').writeAsString('mine\n');
              await pool.world.git(pool.repository, ['add', '-A']);
              await _commits(pool);
              await pool.world.units.lands;

              expect(
                await pool.world.git(pool.repository, [
                  'show',
                  '--name-status',
                  '--format=',
                  'main',
                ]),
                'A\tmine.txt',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, whose last commit there, a land\'s from before lands brought their files, added changes/landed.md, which your folder never got,',
        () {
          late LandPool pool;
          late String short;

          setUp(() async {
            pool = await teamOf(
              committed: {'changes/old.md': 'old\n'},
              writes: const {'other.txt': 'S80\n'},
            );
            // Before what you add to its folder since, whose time is newer.
            short = await _movedOn(pool, {
              'changes/landed.md': 'landed\n',
            }, at: DateTime.now().subtract(const Duration(hours: 1)));
          });

          test(
            'when you add changes/mine.md, stage all that reads as changed there, and commit it, '
            'then it\'s refused, naming changes/landed.md, the commit it lacks, and how to bring it.',
            () async {
              await File(
                '${pool.repository}/changes/mine.md',
              ).writeAsString('mine\n');
              await pool.world.git(pool.repository, ['add', '-A']);

              final answer = await _commits(pool);

              expect(
                answer,
                'your commit would take back what landed: this file stands in '
                '${pool.repository} as before the commit beside it, which never '
                'came there. Bring it, git restore -SW --source $short -- '
                '<file>, then unit commit again, or take it back by a unit:\n'
                'changes/landed.md · $short',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80, adding changes/s80.md alone, landed there,',
        () {
          late LandPool pool;

          setUp(() async {
            pool = await teamOf(
              committed: {'changes/old.md': 'old\n'},
              writes: {'changes/s80.md': 'S80\n'},
            );
            await pool.land('S80');
            await pool.world.units.lands;
          });

          test(
            'when you delete changes/s80.md, add changes/mine.md, stage both and commit them, '
            'then your commit lands both.',
            () async {
              await File('${pool.repository}/changes/s80.md').delete();
              await File(
                '${pool.repository}/changes/mine.md',
              ).writeAsString('mine\n');
              await pool.world.git(pool.repository, ['add', '-A']);
              await _commits(pool);
              await pool.world.units.lands;

              expect(
                await pool.world.git(pool.repository, [
                  'show',
                  '--name-status',
                  '--no-renames',
                  '--format=',
                  'main',
                ]),
                'A\tchanges/mine.md\nD\tchanges/s80.md',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The looks a land takes for an index's lock that another holds, each held
/// till the test lets them go on (mechanics only).
final class _Looks {
  final _first = Completer<void>();
  final _goesOn = Completer<void>();

  /// Waits between two of them.
  Future<void> look() {
    if (!_first.isCompleted) _first.complete();
    return _goesOn.future;
  }

  /// Done once the land found the lock held.
  Future<void> foundHeld() =>
      untilDone(_first.future, 'the land to find the lock held');

  void goOn() => _goesOn.complete();
}

/// What `ruddr unit commit` answers, or refuses with (mechanics only).
Future<String> _commits(LandPool pool) => pool.world.units
    .commit(pool.coordinator.token, message: 'docs: Mine')
    .onError<AgentException>((error, _) => error.message);

Future<String> _text(LandPool pool, String path) =>
    File('${pool.repository}/$path').readAsString();

/// What git says is changed in the coordinator's folder, a line each.
Future<String> _status(LandPool pool) =>
    pool.world.git(pool.repository, ['status', '--porcelain']);

/// Moves main on by a commit that writes [files], made [at] that time, as a
/// land from before S883 moved it: the coordinator's folder and its index left
/// as they were. Returns its first seven digits (mechanics only).
Future<String> _movedOn(
  LandPool pool,
  Map<String, String> files, {
  required DateTime at,
}) async {
  final other = '${pool.scripts}/moves-on';
  await pool.world.git(pool.repository, [
    'worktree',
    'add',
    '-q',
    '--detach',
    other,
    'main',
  ]);
  for (final MapEntry(key: path, value: text) in files.entries) {
    await File('$other/$path').create(recursive: true);
    await File('$other/$path').writeAsString(text);
  }
  await pool.world.git(other, ['add', '-A']);
  final made = await Process.run(
    'git',
    ['-C', other, 'commit', '-q', '-m', 'feat: Another land'],
    environment: {
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
      'GIT_COMMITTER_DATE': '${at.millisecondsSinceEpoch ~/ 1000} +0000',
    },
  );
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  final commit = await pool.world.git(other, ['rev-parse', 'HEAD']);
  await pool.world.git(pool.repository, [
    'update-ref',
    '-m',
    'ruddr: land',
    'refs/heads/main',
    commit,
  ]);
  return commit.substring(0, 7);
}
