import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/stand_in_hosts.dart';

/// A land's check that's stopped, as a land it was checked over left, ends
/// whole before the land is put together again (S510; SPEC §19, Checkers, a
/// pool): its script and the tests it runs, whatever the guard over them
/// does, so nothing of it writes in the worktree its next check runs in.
/// And a land is checked over the lands open when its check begins: one
/// that fails while the land is put together, while it waits for a checker
/// or while its guard waits for room leaves no patch under it.
void main() {
  withServerpod(
    'A land\'s check stopped whole',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part app, of app/, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and a guard that gives its run a session of its own, and that a TERM ends without it, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) {
                writeExecutable(
                  '$scripts/guard',
                  '#!/bin/bash\n'
                      'setsid "\${@:2}" > "\$1" 2>&1 < /dev/null &\n'
                      'wait \$!\n',
                );
                return '''
projects:
  app:
    branch: main
    guard: $scripts/guard
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''';
              },
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check fails while S81\'s waits, then S81\'s next check passes,',
            () {
              late bool firstRuns;
              late List<Object> next;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                final s81 = await pool.checkOf('S81', first);
                await sayAt(await pool.checkOf('S80', first), 'fail');
                final again = (await untilGated(pool.scripts, 3)).last;
                firstRuns = await checkRuns(s81);
                next = [await pool.unitOf(again), again.files];
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then nothing of S81\'s first check ran once its next waited at its gate.',
                () {
                  expect(firstRuns, isFalse);
                },
              );

              test(
                'then S81\'s next check ran with its own s81.txt alone.',
                () {
                  expect(next, [
                    'S81',
                    ['s81.txt'],
                  ]);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part app, of app/, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and its worktrees made by a git that holds the second land\'s, as it makes it, till it\'s told to go, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, passed,',
        () {
          late String hold;
          late LandPool pool;

          setUpAll(() async {
            hold = await gatedFolder();
            final git = writeExecutable(
              '$hold/git',
              '#!/bin/sh\n'
                  'case " \$* " in\n'
                  '  *" worktree add "*)\n'
                  '    if [ -e $hold/armed ] && [ ! -e $hold/held ]; then\n'
                  '      touch $hold/held; read go < $hold/gate\n'
                  '    fi;;\n'
                  'esac\n'
                  'exec git "\$@"\n',
            );
            pool = await LandPool.start(
              sessionBuilder,
              reviewGit: git.path,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check fails while S81\'s tree is put together over it, then S81\'s check passes,',
            () {
              late List<Object> ran;
              late List<String> staged;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await File('$hold/armed').create();
                await pool.land('S81');
                await until(
                  () => File('$hold/held').existsSync(),
                  what: 'S81\'s worktree held as it\'s made',
                );
                await sayAt(s80, 'fail');
                await pool.untilBack('S80');
                await say(hold, 'go');
                final own = await untilAlone(pool, 's81.txt');
                staged = (await worktreeOf(own)).staged;
                await sayAt(own, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
                ran = [
                  for (final check in gatedChecks(pool.scripts))
                    [await pool.unitOf(check), check.files],
                ];
              });

              test(
                'then the checks that ran are S80\'s, then S81\'s one, with its own s81.txt alone, staged against main\'s tip.',
                () {
                  expect(
                    [ran, staged],
                    [
                      [
                        [
                          'S80',
                          ['s80.txt'],
                        ],
                        [
                          'S81',
                          ['s81.txt'],
                        ],
                      ],
                      ['app/s81.txt'],
                    ],
                  );
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with its one checker, and a part app, of app/, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, passed,',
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
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check fails while S81 waits for the checker, then S81\'s check fails too,',
            () {
              late List<Object> second;
              late TeamUnit back;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await sayAt(s80, 'fail');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                second = [await pool.unitOf(s81), s81.files];
                await sayAt(s81, 'fail');
                await pool.untilBack('S81');
                await pool.world.units.lands;
                back = await pool.world.unitOf(pool.coordinator, 'S81');
                checks = gatedChecks(pool.scripts).length;
              });

              test('then S81\'s check ran with its own s81.txt alone.', () {
                expect(second, [
                  'S81',
                  ['s81.txt'],
                ]);
              });

              test(
                'then S81 went back for its one check: its failure is its own.',
                () {
                  expect([back.status, checks], [UnitStatus.fixing, 2]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part app, of app/, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and a guard whose second run waits for room till it\'s told there is some, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, passed,',
        () {
          late String room;
          late LandPool pool;

          setUpAll(() async {
            room = await gatedFolder();
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) {
                writeExecutable(
                  '$room/guard',
                  '#!/bin/bash\n'
                      'echo run >> $room/runs\n'
                      'if [ "\$(grep -c run $room/runs)" = 2 ]; then\n'
                      '  touch $room/waits; read room < $room/gate\n'
                      'fi\n'
                      '"\${@:2}" > "\$1" 2>&1\n',
                );
                return '''
projects:
  app:
    branch: main
    guard: $room/guard
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''';
              },
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check fails while S81\'s guard waits for room, then S81\'s next check passes,',
            () {
              late List<Object> second;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => File('$room/waits').existsSync(),
                  what: 'S81\'s guard waiting for room',
                );
                await sayAt(s80, 'fail');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                second = [await pool.unitOf(s81), s81.files];
                await sayAt(s81, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then the one check of S81 that got room ran with its own s81.txt alone.',
                () {
                  expect(second, [
                    'S81',
                    ['s81.txt'],
                  ]);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );
      group(
        'Given a team whose project app lands on main, with its checker one here and its checker mac on the host mac-host, under a guard there that gives its run a session of its own, '
        'and its part server, of server/, checked on one, and its part app, of app/, which reads server and is checked on mac, each check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80 and S81, writing server/s80.txt and app/s81.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) {
                writeExecutable(
                  '$scripts/guard',
                  '#!/bin/bash\n'
                      'setsid "\${@:2}" > "\$1" 2>&1 < /dev/null &\n'
                      'wait \$!\n',
                );
                return '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], reads: [server], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: { parts: [server] }
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard' }
''';
              },
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check fails while S81\'s waits on mac, then S81\'s next check passes,',
            () {
              late bool firstRuns;
              late List<Object> next;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final first = (await untilGated(pool.scripts, 2)).last;
                await sayAt(s80, 'fail');
                final again = (await untilGated(pool.scripts, 3)).last;
                firstRuns = await checkRuns(first);
                next = [
                  again.name,
                  again.worktree,
                  File('${again.worktree}/server/s80.txt').existsSync(),
                ];
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then nothing of S81\'s first check ran on mac once its next waited at its gate.',
                () {
                  expect(firstRuns, isFalse);
                },
              );

              test(
                'then S81\'s next check ran in mac\'s folder, with no s80.txt there.',
                () {
                  expect(next, ['app', '$home/checker', false]);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with its checker one here, which takes any part, and its checker mac on the host mac-host, under a guard there that gives its run a session of its own, '
        'and its part server, of server/, and its part app, of app/, which reads server, each check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80 and S81, writing server/s80.txt and app/s81.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) {
                writeExecutable(
                  '$scripts/guard',
                  '#!/bin/bash\n'
                      'setsid "\${@:2}" > "\$1" 2>&1 < /dev/null &\n'
                      'wait \$!\n',
                );
                return '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], reads: [server], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard' }
''';
              },
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check fails here while S81\'s waits on mac, then S81\'s next check, here, passes,',
            () {
              late bool firstRuns;
              late List<Object> next;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final first = (await untilGated(pool.scripts, 2)).last;
                await sayAt(s80, 'fail');
                final again = (await untilGated(pool.scripts, 3)).last;
                firstRuns = await checkRuns(first);
                next = [
                  first.worktree,
                  again.name,
                  again.worktree.startsWith(home),
                  File('${again.worktree}/server/s80.txt').existsSync(),
                ];
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then nothing of S81\'s first check ran on mac once its next waited at its gate here.',
                () {
                  expect(firstRuns, isFalse);
                },
              );

              test(
                'then S81\'s first check ran in mac\'s folder, and its next here, with no s80.txt.',
                () {
                  expect(next, ['$home/checker', 'app', false, false]);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part app, of app/, whose check waits at a gate of its own, then fails with exit 3 when its folder holds both s80.txt and s81.txt, else passes once it says pass, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, passed,',
        () {
          late String hold;
          late LandPool pool;

          setUpAll(() async {
            hold = await gatedFolder();
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) {
                writeExecutable(
                  '$scripts/guard',
                  '#!/bin/bash\n'
                      '"\${@:2}" > "\$1" 2>&1\n',
                );
                return '''
projects:
  app:
    branch: main
    guard: $scripts/guard
    parts:
      app:
        paths: [app/]
        check: |
          ${ownGateCheck(scripts, 'app')}
          if [ -e app/s80.txt ] && [ -e app/s81.txt ]; then exit 3; fi
    checkers:
      one: {}
      two: {}
''';
              },
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S81\'s check over S80 fails, S80\'s failing as the server reads S81\'s log, then S81\'s next check passes,',
            () {
              late List<Object> next;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                // Its log a pipe, which gives the server's first read, its
                // tail as its check ends, nothing, and its read of the log
                // whole what the check wrote once the hold says go; a file
                // again for the reads after it (S537: its output is its log).
                final log = File('${s81.worktree}.log');
                final kept = await log.rename('${log.path}.kept');
                final piped = await Process.run('mkfifo', [log.path]);
                if (piped.exitCode != 0) throw StateError('${piped.stderr}');
                final giver = await Process.start('/bin/bash', [
                  '-c',
                  r'exec 3> "$1"; exec 3>&-; '
                      r'exec 3> "$1"; touch "$2/reading"; read go < "$2/gate"; '
                      r'cat "$1.kept" >&3',
                  'giver',
                  log.path,
                  hold,
                ]);
                addTearDown(giver.kill);
                await sayAt(s81, 'pass');
                await until(
                  () => File('$hold/reading').existsSync(),
                  what: 'the server reading S81\'s log',
                );
                await sayAt(s80, 'fail');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S81 starts its check again',
                    ),
                  ),
                  what: 'S81\'s check to start again',
                );
                await log.delete();
                await kept.copy(log.path);
                await say(hold, 'go');
                await untilDone(giver.exitCode, 'the log given whole');
                final again = (await untilGated(pool.scripts, 3)).last;
                next = [await pool.unitOf(again), again.files];
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81\'s next check ran with its own s81.txt alone.',
                () {
                  expect(next, [
                    'S81',
                    ['s81.txt'],
                  ]);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  group(
    'Given a land\'s check whose tests stop at their first failure, waiting at a gate of their own and deaf to a TERM,',
    () {
      late String folder;
      late Landing landing;
      late LandFiles files;

      setUp(() async {
        folder = await scratchFolder('stop');
        landing = Landing(stopWait: const Duration(seconds: 1));
        files = _filesIn(folder);
        await _checkIn(folder, landing, files, [
          (
            part: 'app',
            tests: true,
            command: 'trap "" TERM; ${ownGateCheck(folder, 'app')}',
            rerun: 'exit 1',
            files: 'echo app_test.dart',
            changed: const [],
            guard: null,
          ),
        ]);
      });

      test(
        'when its check is stopped once they wait there, '
        'then nothing of them runs on.',
        () async {
          final tests = (await untilGated(folder, 1)).single;

          await untilDone(landing.stop(files), 'the check\'s stop');

          expect(await checkRuns(tests), isFalse);
        },
      );
    },
  );

  group(
    'Given a land\'s check whose guard waits for room in a session of its own,',
    () {
      late String folder;
      late Landing landing;
      late LandFiles files;
      late int waiting;

      setUp(() async {
        folder = await gatedFolder();
        landing = Landing();
        files = _filesIn(folder);
        waiting = await _checkWaitingForRoom(
          folder,
          landing,
          files,
          command: 'touch $folder/checked',
        );
      });

      test(
        'when its check is stopped, '
        'then what waits there ends with it, none of its steps run.',
        () async {
          await untilDone(landing.stop(files), 'the check\'s stop');

          expect(
            [_running(waiting), File('$folder/checked').existsSync()],
            [false, false],
          );
        },
      );
    },
  );

  group(
    'Given a land\'s check whose guard was killed, and left its run waiting for room in a session of its own,',
    () {
      late String folder;
      late Landing landing;
      late LandFiles files;

      setUp(() async {
        folder = await gatedFolder();
        landing = Landing();
        files = _filesIn(folder);
        await _checkWaitingForRoom(
          folder,
          landing,
          files,
          command: 'touch $folder/checked',
        );
        final guard = int.parse(
          File('$folder/guarding').readAsStringSync().trim(),
        );
        Process.killPid(guard, ProcessSignal.sigkill);
        await until(() => !_running(guard), what: 'the guard\'s end');
      });

      test(
        'when its check is stopped before there is room, '
        'then its run ends as it starts, none of its steps run.',
        () async {
          await untilDone(landing.stop(files), 'the check\'s stop');
          await say(folder, 'room');
          await until(
            () => noted('$folder/ended'),
            what: 'the run\'s end once there is room',
          );

          expect(
            [
              File('$folder/ended').readAsStringSync(),
              File('$folder/checked').existsSync(),
            ],
            ['143\n', false],
          );
        },
      );
    },
  );

  group(
    'Given a land\'s check whose tests stop at their first failure, waiting at a gate of their own, under a guard that gives its run a session of its own, '
    'and its tests\' output\'s reader waiting at the gate of the check\'s folder before it reads,',
    () {
      late String folder;
      late Landing landing;
      late LandFiles files;
      late int reader;

      setUp(() async {
        folder = await gatedFolder();
        landing = Landing(stopWait: const Duration(seconds: 1));
        files = _filesIn(folder);
        writeExecutable(
          '$folder/bin/tee',
          '#!/bin/bash\n'
              'echo \$\$ > $folder/reader\n'
              'read go < $folder/gate\n'
              'exec /usr/bin/tee "\$@"\n',
        );
        final guard = writeExecutable(
          '$folder/guard',
          '#!/bin/bash\n'
              'setsid "\${@:2}" > "\$1" 2>&1 < /dev/null &\n'
              'wait \$!\n',
        );
        await _checkIn(
          folder,
          landing,
          files,
          [
            (
              part: 'app',
              tests: true,
              command: ownGateCheck(folder, 'app'),
              rerun: 'exit 1',
              files: 'echo app_test.dart',
              changed: const [],
              guard: null,
            ),
          ],
          guard: guard.path,
          tools: '$folder/bin',
        );
        await untilGated(folder, 1);
        await until(
          () => noted('$folder/reader'),
          what: 'the reader waiting at the gate',
        );
        reader = int.parse(File('$folder/reader').readAsStringSync().trim());
      });

      test(
        'when its check is stopped, '
        'then its tests\' output\'s reader runs no more.',
        () async {
          await untilDone(landing.stop(files), 'the check\'s stop');

          expect(_running(reader), isFalse);
        },
      );
    },
  );
  group(
    'Given a land\'s check whose tests stop at their first failure, waiting at a gate of their own, under a guard that gives its run a session of its own, '
    'and its tests\' output\'s reader waiting at the gate of the check\'s folder before it reads, '
    'and the check\'s look for the group of that reader held till it\'s told to go,',
    () {
      late String folder;
      late Landing landing;
      late LandFiles files;
      late int reader;

      setUp(() async {
        folder = await gatedFolder();
        landing = Landing(stopWait: const Duration(seconds: 1));
        files = _filesIn(folder);
        final held = await Process.run('mkfifo', ['$folder/held']);
        if (held.exitCode != 0) throw StateError('${held.stderr}');
        writeExecutable(
          '$folder/bin/ps',
          '#!/bin/bash\n'
              'if [ "\$1 \$2 \$3" = "-o pgid= -p" ]; then\n'
              '  own=\$(/usr/bin/ps -o pgid= -p \$\$ | tr -d " ")\n'
              '  of=\$(/usr/bin/ps -o pgid= -p "\$4" | tr -d " ")\n'
              '  if [ -n "\$of" ] && [ "\$own" != "\$of" ]; then\n'
              '    echo "\$of" > $folder/looking\n'
              '    read go < $folder/held\n'
              '  fi\n'
              'fi\n'
              'exec /usr/bin/ps "\$@"\n',
        );
        writeExecutable(
          '$folder/bin/tee',
          '#!/bin/bash\n'
              'echo \$\$ > $folder/reader\n'
              'read go < $folder/gate\n'
              'exec /usr/bin/tee "\$@"\n',
        );
        final guard = writeExecutable(
          '$folder/guard',
          '#!/bin/bash\n'
              'setsid "\${@:2}" > "\$1" 2>&1 < /dev/null &\n'
              'wait \$!\n',
        );
        await _checkIn(
          folder,
          landing,
          files,
          [
            (
              part: 'app',
              tests: true,
              command: ownGateCheck(folder, 'app'),
              rerun: 'exit 1',
              files: 'echo app_test.dart',
              changed: const [],
              guard: null,
            ),
          ],
          guard: guard.path,
          tools: '$folder/bin',
        );
        await untilGated(folder, 1);
        await until(
          () => noted('$folder/reader') && noted('$folder/looking'),
          what: 'the reader at the gate, and the look for its group held',
        );
        reader = int.parse(File('$folder/reader').readAsStringSync().trim());
        addTearDown(() {
          if (_running(reader)) Process.killPid(reader, ProcessSignal.sigkill);
        });
      });

      test(
        'when its check is stopped, '
        'then its tests\' output\'s reader runs no more once the stop returns.',
        () async {
          await untilDone(landing.stop(files), 'the check\'s stop');

          expect(_running(reader), isFalse);
        },
      );
    },
  );
}

/// The first check at its gate in [pool] whose part's folder holds [file]
/// alone, each before it left to its stop (mechanics only).
Future<GatedCheck> untilAlone(LandPool pool, String file) async {
  bool alone(GatedCheck check) =>
      check.files.length == 1 && check.files.single == file;
  await until(
    () => gatedChecks(pool.scripts).any(alone),
    what: 'a check whose app folder holds $file alone',
  );
  final checks = await untilGated(
    pool.scripts,
    gatedChecks(pool.scripts).length,
  );
  return checks.firstWhere(alone);
}

/// Starts in [folder] a check with [files], of one step, [command], under a
/// guard, its pid in `guarding` there, whose run waits at the folder's gate for
/// room, in a session of its own, and notes in `ended` how it ended. Returns the
/// pid of what waits, once it does; it's killed after the test if it still does
/// (mechanics only).
Future<int> _checkWaitingForRoom(
  String folder,
  Landing landing,
  LandFiles files, {
  required String command,
}) async {
  final guard = writeExecutable(
    '$folder/guard',
    '#!/bin/bash\n'
        'echo \$\$ > $folder/guarding\n'
        'setsid /bin/bash -c '
        '\'echo \$\$ > $folder/waits; read room < $folder/gate; '
        '"\$@"; echo \$? > $folder/ended\' '
        'guard "\${@:2}" > "\$1" 2>&1 < /dev/null &\n'
        'wait \$!\n',
  );
  await _checkIn(folder, landing, files, [
    (
      part: 'app',
      tests: false,
      command: command,
      rerun: null,
      files: null,
      changed: const [],
      guard: null,
    ),
  ], guard: guard.path);
  await until(
    () => noted('$folder/waits'),
    what: 'the guard\'s run waiting for room',
  );
  final waiting = int.parse(File('$folder/waits').readAsStringSync().trim());
  addTearDown(() {
    if (_running(waiting)) Process.killPid(waiting, ProcessSignal.sigkill);
  });
  return waiting;
}

/// Where a check in [folder] keeps what outlives the server.
LandFiles _filesIn(String folder) => (
  lock: '$folder/land.lock',
  status: '$folder/land.exit',
  output: '$folder/land.out',
);

/// Starts in [folder], a git repository made there, a check of [steps]
/// with [files], as a land's on this machine starts, each step under
/// [guard] when given (S537), the tools in [tools] first on its path when
/// given (mechanics only).
Future<void> _checkIn(
  String folder,
  Landing landing,
  LandFiles files,
  List<LandStep> steps, {
  String? guard,
  String? tools,
}) async {
  final tree = '$folder/tree';
  final made = await Process.run('git', ['init', '-q', tree]);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
  final command = landStepsScript('qa', [
    for (final step in steps)
      (
        part: step.part,
        tests: step.tests,
        command: step.command,
        rerun: step.rerun,
        files: step.files,
        changed: step.changed,
        guard: guard,
      ),
  ]);
  await landing.start(
    tree,
    command,
    const [],
    files,
    environment: {
      if (tools != null) 'PATH': '$tools:${Platform.environment['PATH']}',
    },
    stops: true,
  );
}

/// Whether process [pid] runs, neither gone nor ended and waiting to be
/// reaped.
bool _running(int pid) {
  try {
    final stat = File('/proc/$pid/stat').readAsStringSync();
    return !stat.substring(stat.lastIndexOf(')') + 2).startsWith('Z');
  } on FileSystemException {
    return false;
  }
}
