import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_pool.dart';
import 'support/stand_in_hosts.dart';

/// A check its guard stops for this machine's room (L483): its memory, the
/// disk or the drive, as the guard says why in `GUARD_ROOM`. A checker's
/// check here goes back to the queue's front and checks again, as a check
/// a Mac's guard stops does (S438), and a commit's check runs again in its
/// commit; neither splits its land nor sends its units' members findings.
/// A check whose test fails still fails, and splits. The guard here is a
/// stand-in that stops its first runs as the guard would, saying why, then
/// runs the rest (mechanics only).
void main() {
  withServerpod(
    'A check stopped for this machine\'s room',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main under a guard that stops its first run for this machine\'s memory, saying MemAvailable 5237 MB < 6144 MB, with its checker here and a part server, of server/, whose check notes the GUARD_ROOM it sees, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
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
    guard: $scripts/guard.sh
    parts:
      server: { paths: [server/], check: 'echo "\${GUARD_ROOM:-none}" >> $scripts/seen' }
    checkers:
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeRoomStoppingGuard(pool.scripts, [
              'MemAvailable 5237 MB < 6144 MB',
            ]);
          });

          group('when you land S80 and S81 together,', () {
            late List<String> back;
            late List<List<Object>> lands;
            late List<String> landed;
            late List<String> findings;
            late List<String> seen;

            setUpAll(() async {
              await pool.world.units.land(pool.coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await pool.untilLanded('S81');
              await pool.world.units.lands;
              back = _wentBack(pool);
              lands = await _landsOf(pool);
              landed = await pool.landed();
              findings = _findingsOf(pool);
              seen = await File('${pool.scripts}/seen').readAsLines();
            });

            test(
              'then the log said once that their land went back to the queue\'s front, its guard on here having stopped its check for this machine\'s room.',
              () {
                expect(back, [
                  'the land of S80 S81 goes back to the queue\'s front: its '
                      'guard on here stopped its check for this machine\'s '
                      'room: MemAvailable 5237 MB < 6144 MB',
                ]);
              },
            );

            test(
              'then their land checked again and landed whole, never split.',
              () {
                expect(lands, [
                  [
                    ['S80', 'S81'],
                    LandPhase.landed,
                  ],
                ]);
              },
            );

            test('then main holds S80, then S81.', () {
              expect(landed, ['feat: Add S80', 'feat: Add S81']);
            });

            test('then server-implementer got no findings.', () {
              expect(findings, isEmpty);
            });

            test(
              'then the part\'s check, as it ran on its next check, saw no GUARD_ROOM, which its guard alone is given.',
              () {
                expect(seen, ['none']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main under a guard that stops its first run for the disk, saying disk room 900 MB < 10240 MB, with its checker here and a part server, of server/, checked by `true`, '
        'and S80, writing server/s80.txt, passed,',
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
    guard: $scripts/guard.sh
    parts:
      server: { paths: [server/], check: 'true' }
    checkers:
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeRoomStoppingGuard(pool.scripts, [
              'disk room 900 MB < 10240 MB',
            ]);
          });

          group('when you land S80,', () {
            late List<String> back;
            late List<String> landed;
            late List<String> findings;

            setUpAll(() async {
              await pool.land('S80');
              await pool.untilLanded('S80');
              await pool.world.units.lands;
              back = _wentBack(pool);
              landed = await pool.landed();
              findings = _findingsOf(pool);
            });

            test(
              'then the log said once that its land went back to the queue\'s front, its guard on here having stopped its check for this machine\'s room.',
              () {
                expect(back, [
                  'the land of S80 goes back to the queue\'s front: its '
                      'guard on here stopped its check for this machine\'s '
                      'room: disk room 900 MB < 10240 MB',
                ]);
              },
            );

            test('then main holds S80, landed on its next check.', () {
              expect(landed, ['feat: Add S80']);
            });

            test('then server-implementer got no findings.', () {
              expect(findings, isEmpty);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main under a guard that stops its first run for the drive, saying the drive of /mnt/c has 1000 bytes free, under its 2000 floor, with its checker here and a part server, of server/, checked by `true`, '
        'and S80, writing server/s80.txt, passed,',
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
    guard: $scripts/guard.sh
    parts:
      server: { paths: [server/], check: 'true' }
    checkers:
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeRoomStoppingGuard(pool.scripts, [
              'the drive of /mnt/c has 1000 bytes free, under its 2000 floor',
            ]);
          });

          group('when you land S80,', () {
            late List<String> back;
            late List<String> landed;
            late List<String> findings;

            setUpAll(() async {
              await pool.land('S80');
              await pool.untilLanded('S80');
              await pool.world.units.lands;
              back = _wentBack(pool);
              landed = await pool.landed();
              findings = _findingsOf(pool);
            });

            test(
              'then the log said once that its land went back to the queue\'s front, its guard on here having stopped its check for this machine\'s room.',
              () {
                expect(back, [
                  'the land of S80 goes back to the queue\'s front: its '
                      'guard on here stopped its check for this machine\'s '
                      'room: the drive of /mnt/c has 1000 bytes free, under '
                      'its 2000 floor',
                ]);
              },
            );

            test('then main holds S80, landed on its next check.', () {
              expect(landed, ['feat: Add S80']);
            });

            test('then server-implementer got no findings.', () {
              expect(findings, isEmpty);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main under a guard that stops none of its runs, with its checker here and a part server, of server/, whose check fails with exit 3 once server/s81.txt is there, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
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
    guard: $scripts/guard.sh
    parts:
      server: { paths: [server/], check: 'test ! -e server/s81.txt || { echo "s81.txt is wrong"; exit 3; }' }
    checkers:
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group('when you land S80 and S81 together,', () {
            late List<String> back;
            late List<List<Object>> lands;
            late List<String> findings;

            setUpAll(() async {
              await pool.world.units.land(pool.coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await pool.untilBack('S81');
              await pool.world.units.lands;
              back = _wentBack(pool);
              lands = await _landsOf(pool);
              findings = _findingsOf(pool);
            });

            test(
              'then their check failed and split till it found S81: the two split, S80 landed, S81 failed.',
              () {
                expect(lands, [
                  [
                    ['S80', 'S81'],
                    LandPhase.split,
                  ],
                  [
                    ['S80'],
                    LandPhase.landed,
                  ],
                  [
                    ['S81'],
                    LandPhase.failed,
                  ],
                ]);
              },
            );

            test('then server-implementer got S81\'s findings alone.', () {
              expect(findings, [startsWith('unit S81 findings, round 1')]);
            });

            test('then no land went back to the queue\'s front.', () {
              expect(back, isEmpty);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main under a guard that stops its first run for this machine\'s memory, saying MemAvailable 5237 MB < 6144 MB, its own check noting the GUARD_ROOM it sees, with checker one and a part server, of server/, checked by `true`, '
        'and S83, writing docs/s83.md alone, passed,',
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
    guard: $scripts/guard.sh
    check: 'echo "\${GUARD_ROOM:-none}" >> $scripts/seen'
    parts:
      server: { paths: [server/], check: 'true' }
    checkers:
      one: {}
''',
              passed: {
                'S83': {'docs/s83.md': 'S83\n'},
              },
            );
            await writeRoomStoppingGuard(pool.scripts, [
              'MemAvailable 5237 MB < 6144 MB',
            ]);
          });

          group('when you land S83,', () {
            late List<String> again;
            late List<String> back;
            late List<String> landed;
            late List<String> findings;
            late List<String> seen;

            setUpAll(() async {
              await pool.land('S83');
              await pool.untilLanded('S83');
              await pool.world.units.lands;
              again = [
                for (final line in pool.world.logLines)
                  if (line.contains('again in its commit')) line,
              ];
              back = _wentBack(pool);
              landed = await pool.landed();
              findings = _findingsOf(pool);
              seen = await File('${pool.scripts}/seen').readAsLines();
            });

            test(
              'then the log said once that its project\'s check, run in its commit off the checkers, ran again there, its guard having stopped it for this machine\'s room.',
              () {
                expect(again, [
                  'the land of S83 checks its project\'s check again in its '
                      'commit: its guard stopped it for this machine\'s '
                      'room: MemAvailable 5237 MB < 6144 MB',
                ]);
              },
            );

            test('then its land never went back to the queue.', () {
              expect(back, isEmpty);
            });

            test('then main holds S83.', () {
              expect(landed, ['feat: Add S83']);
            });

            test('then server-implementer got no findings.', () {
              expect(findings, isEmpty);
            });

            test(
              'then the project\'s check, as it ran again, saw no GUARD_ROOM, which its guard alone is given.',
              () {
                expect(seen, ['none']);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The lines of [pool]'s log that say a land went back to the queue's
/// front (mechanics only).
List<String> _wentBack(LandPool pool) => [
  for (final line in pool.world.logLines)
    if (line.startsWith('the land of ') &&
        line.contains(' goes back to the queue\'s front'))
      line,
];

/// [pool]'s lands, as their rows are now, each its units' names and its
/// phase, the first called first (mechanics only).
Future<List<List<Object>>> _landsOf(LandPool pool) async {
  final names = {
    for (final unit in pool.world.units.unitsOf(pool.coordinator.chatId))
      unit.id: unit.name,
  };
  return [
    for (final land in await pool.world.landsOf(pool.coordinator))
      [
        [for (final id in land.units) names[id]!],
        land.phase,
      ],
  ];
}

/// The lines of the watches typed into [pool]'s implementer that hand it
/// a unit's findings (mechanics only).
List<String> _findingsOf(LandPool pool) => [
  for (final watch in pool.world.watchesOf(pool.implementer))
    for (final line in watch)
      if (line.contains(' findings')) line,
];
