import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// The land queue checks with a pool of checkers (S280; SPEC §19,
/// Checkers, a pool): each free checker takes the oldest land it can
/// check, the first whose parts no check under way and not on its branch
/// yet shares, and a land commits once its check passes, one commit at a
/// time, the one whose commits began first. A land whose branch moved
/// during its check, by a commit touching one of its parts, or one they
/// read, checks those parts again before it commits, and its project's
/// own check after any commit; the lands that passed after it and would
/// send it back again wait for it; one that no longer applies goes back.
/// A checker can take only some parts' lands, caps its checks' cores and
/// gives their test jobs; a restart takes every check up; and the projects
/// that list no checkers share one, which checks a land at a time, as
/// before.
void main() {
  withServerpod(
    'The checkers',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt, and S81, writing app/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S81\'s check passes while S80\'s waits, then S80\'s passes,',
            () {
              late String line;
              late List<(String, String)> atOnce;
              late List<String> whileS80Waits;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                line = await pool.land('S81');
                final waiting = await untilGated(pool.scripts, 2);
                atOnce = [
                  for (final check in waiting)
                    (await pool.unitOf(check), check.name),
                ];
                await sayAt(await pool.checkOf('S81', waiting), 'pass');
                await pool.untilLanded('S81');
                whileS80Waits = await pool.landed();
                await sayAt(await pool.checkOf('S80', waiting), 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S81\'s call printed that it lands now, both checks waiting at once, S80\'s of server and S81\'s of app.',
                () {
                  expect(line, 'S81 · landing on main now');
                  expect(
                    atOnce,
                    unorderedEquals([('S80', 'server'), ('S81', 'app')]),
                  );
                },
              );

              test('then S81 landed while S80\'s check still waited.', () {
                expect(whileS80Waits, ['feat: Add S81']);
              });

              test(
                'then S80 landed after it, checked once: S81\'s commit touched none of its parts.',
                () {
                  expect(
                    [landed, checks],
                    [
                      ['feat: Add S81', 'feat: Add S80'],
                      2,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, and S80\'s check passes, then S81\'s, then S81\'s again,',
            () {
              late List<List<Object>> checked;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final again = await untilGated(pool.scripts, 3);
                await sayAt(again.last, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in again)
                    [await pool.unitOf(check), check.files],
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 checked server again on main as S80 left it, s80.txt beside its own: S80\'s check ran once, S81\'s twice.',
                () {
                  expect(
                    checked.take(2),
                    unorderedEquals([
                      [
                        'S80',
                        ['s80.txt'],
                      ],
                      [
                        'S81',
                        ['s81.txt'],
                      ],
                    ]),
                  );
                  expect(checked.last, [
                    'S81',
                    ['s80.txt', 's81.txt'],
                  ]);
                },
              );

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, its own check waiting at a gate of its own, passing once it says pass, and a part server, of server/, with no check of its own, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'server')}'
    parts:
      server: { paths: [server/] }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, and S80\'s check passes, then S81\'s, then S81\'s again,',
            () {
              late List<Object> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final next = (await untilGated(pool.scripts, 3)).last;
                again = [await pool.unitOf(next), next.files];
                await sayAt(next, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81 ran its project\'s check again, on main as S80 left it, s80.txt beside its own: that check reads the whole tree.',
                () {
                  expect(again, [
                    'S81',
                    ['s80.txt', 's81.txt'],
                  ]);
                },
              );

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, in that order, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt, and S81, writing server/s81.txt and app/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n', 'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, S81\'s server check passes, S80\'s check passes, then S81\'s app check, '
            'and each check after passes,',
            () {
              late List<List<Object>> checked;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                final s81App = (await untilGated(pool.scripts, 3)).last;
                await sayAt(s80, 'pass');
                await pool.untilLanded('S80');
                await sayAt(s81App, 'pass');
                await sayAt((await untilGated(pool.scripts, 4)).last, 'pass');
                await until(
                  () =>
                      pool.hasLanded('S81') ||
                      gatedChecks(pool.scripts).length > 4,
                  what: 'S81 landed, or checking on',
                );
                for (final more in gatedChecks(pool.scripts).skip(4)) {
                  await sayAt(more, 'pass');
                }
                await pool.world.units.lands;
                checked = [
                  for (final check in gatedChecks(pool.scripts).skip(1))
                    [await pool.unitOf(check), check.name, check.files],
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 checked server again alone, on main as S80 left it, its app check not run again: S80\'s commit touched server alone.',
                () {
                  expect(checked, [
                    [
                      'S81',
                      'server',
                      ['s81.txt'],
                    ],
                    [
                      'S81',
                      'app',
                      ['s81.txt'],
                    ],
                    [
                      'S81',
                      'server',
                      ['s80.txt', 's81.txt'],
                    ],
                  ]);
                },
              );

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts client, of client/, and app, of app/, which reads client, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing client/s80.txt, and S81, writing app/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      client: { paths: [client/], check: '${ownGateCheck(scripts, 'client')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}', reads: [client] }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'client/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, and S80\'s check passes, then S81\'s, then S81\'s again,',
            () {
              late List<(String, String)> checked;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final again = await untilGated(pool.scripts, 3);
                await sayAt(again.last, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in again)
                    (await pool.unitOf(check), check.name),
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 checked app again once S80 landed, though S80 touched client alone, which app reads: S81\'s check ran twice.',
                () {
                  expect(
                    checked.take(2),
                    unorderedEquals([
                      ('S80', 'client'),
                      ('S81', 'app'),
                    ]),
                  );
                  expect(checked.last, ('S81', 'app'));
                },
              );

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers server-only, taking server lands alone, with 2 cores and 2 test jobs, and any, with 3 cores and 4 test jobs, in that order, '
        'and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, and S82, writing server/s82.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      server-only: { cores: 2, jobs: 2, parts: [server] }
      any: { cores: 3, jobs: 4 }
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81 and S82, in that order, then S80\'s and S82\'s checks pass, then S81\'s,',
            () {
              late String line;
              late List<(String, String, String)> first;
              late (String, String, String) last;

              setUpAll(() async {
                await pool.land('S80');
                line = await pool.land('S81');
                await pool.land('S82');
                final waiting = await untilGated(pool.scripts, 2);
                first = [
                  for (final check in waiting)
                    (await pool.unitOf(check), check.cores, check.jobs),
                ];
                for (final check in waiting) {
                  await sayAt(check, 'pass');
                }
                final next = (await untilGated(pool.scripts, 3)).last;
                last = (await pool.unitOf(next), next.cores, next.jobs);
                await sayAt(next, 'pass');
                await pool.world.units.lands;
              });

              test(
                'then S80 checked on any, with 3 cores and 4 test jobs, and S82 on server-only, with 2 cores and 2 test jobs, while S81 waited behind S80: server-only takes no app land.',
                () {
                  expect(
                    first,
                    unorderedEquals([
                      ('S80', '3', '4'),
                      ('S82', '2', '2'),
                    ]),
                  );
                  expect(line, 'S81 · queued to land on main, behind S80');
                },
              );

              test(
                'then S81 checked on any once S80 ended, with 3 cores and 4 test jobs.',
                () {
                  expect(last, ('S81', '3', '4'));
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S79, writing app/s79.txt, S80, writing server/s80.txt, S81, writing server/s81.txt, and S82, writing app/s82.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S79': {'app/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'app/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S79, S81 and S82, in that order, S79\'s check passes while S80\'s waits, '
            'then the checks pass in turn,',
            () {
              late String third;
              late List<String> landed;

              setUpAll(() async {
                for (final name in ['S80', 'S79', 'S81', 'S82']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S79', first), 'pass');
                final next = (await untilGated(pool.scripts, 3)).last;
                third = await pool.unitOf(next);
                await sayAt(next, 'pass');
                await pool.untilLanded('S82');
                final s81 = (await untilGated(pool.scripts, 4)).last;
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(s81, 'pass');
                await sayAt((await untilGated(pool.scripts, 5)).last, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then the checker S79 left took S82, whose part no check under way shares, before S81, called before it but sharing server with S80\'s check.',
                () {
                  expect(third, 'S82');
                },
              );

              test(
                'then main holds S79, S82, S80, then S81, checked again once S80 landed.',
                () {
                  expect(landed, [
                    'feat: Add S79',
                    'feat: Add S82',
                    'feat: Add S80',
                    'feat: Add S81',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt, and S81, writing app/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          test(
            'when you land S80, then S81, the server restarts while both checks wait, and both checks then pass, '
            'then both land, each checked once: the restart took both checks up where they stood.',
            () async {
              await pool.land('S80');
              await pool.land('S81');
              final waiting = await untilGated(pool.scripts, 2);
              await pool.world.restart();
              for (final check in waiting) {
                await sayAt(check, 'pass');
              }
              await pool.untilLanded('S80');
              await pool.untilLanded('S81');
              await pool.world.units.lands;

              expect(
                await pool.landed(),
                unorderedEquals(['feat: Add S80', 'feat: Add S81']),
              );
              expect(gatedChecks(pool.scripts), hasLength(2));
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checker one alone, and parts server, of server/, app, of app/, and web, of web/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, S81 and S82, writing server/s80.txt, app/s81.txt and web/s82.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
      web: { paths: [web/], check: '${ownGateCheck(scripts, 'web')}' }
    checkers:
      one: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'web/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81 and S82, S80\'s check waiting, the team\'s settings then list checkers one, two and three, the server starts again, '
            'and the three checks pass,',
            () {
              late List<String> atOnce;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                await pool.land('S82');
                await untilGated(pool.scripts, 1);
                await pool.relist(
                  (scripts) =>
                      '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
      web: { paths: [web/], check: '${ownGateCheck(scripts, 'web')}' }
    checkers:
      one: {}
      two: {}
      three: {}
''',
                );
                await pool.world.restart();
                final waiting = await untilGated(pool.scripts, 3);
                atOnce = [
                  for (final check in waiting) await pool.unitOf(check),
                ];
                for (final check in waiting) {
                  await sayAt(check, 'pass');
                }
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.untilLanded(name);
                }
                await pool.world.units.lands;
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S81\'s and S82\'s checks waited at once beside S80\'s: the two checkers listed since each took a land as the server started.',
                () {
                  expect(atOnce, unorderedEquals(['S80', 'S81', 'S82']));
                },
              );

              test('then main holds the three, each checked once.', () {
                expect(
                  landed,
                  unorderedEquals([
                    'feat: Add S80',
                    'feat: Add S81',
                    'feat: Add S82',
                  ]),
                );
                expect(checks, 3);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, '
        'and the server stopping right after it writes that a land checks again,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await pool.world.restartStoppingWhen(
              () async => (await pool.world.landsOf(pool.coordinator)).any(
                (land) =>
                    land.phase == LandPhase.checking &&
                    (land.rechecks ?? 0) > 0,
              ),
            );
          });

          group(
            'when you land S80, then S81, both checking at once, S80\'s check passes, then S81\'s, sending S81 to check server again, '
            'and the server starts again,',
            () {
              late UnitLand s81;
              late List<String> wake;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                await pool.world.units.lands;
                s81 = await pool.landOf('S81');
                await pool.world.restart();
                await pool.world.units.lands;
                wake = await pool.world.lineIn(
                  pool.coordinator,
                  'unit S81 not landed',
                );
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then you are woken: S81\'s check was lost in the restart, nothing committed, its first check\'s pass never taken for this one.',
                () {
                  expect(wake, [
                    'unit S81 not landed: its check was lost in a restart, so '
                        'nothing was committed · its log '
                        '${pool.repository}/.ruddr/land-${s81.key}.log · its '
                        'worktree ${pool.repository}/.ruddr/land-${s81.key} · '
                        'ruddr unit findings S81 gives it back',
                  ]);
                },
              );

              test(
                'then main holds S80 alone, S81\'s check of server again never run.',
                () {
                  expect(
                    [landed, checks],
                    [
                      ['feat: Add S80'],
                      2,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with no checkers listed, and a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, and S80\'s check passes, then S81\'s,',
            () {
              late String line;
              late List<List<String>> checked;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                line = await pool.land('S81');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in gatedChecks(pool.scripts)) check.files,
                ];
                landed = await pool.landed();
              });

              test(
                'then S81\'s call printed that it lands behind S80: one checker, one land at a time.',
                () {
                  expect(line, 'S81 · queued to land on main, behind S80');
                },
              );

              test(
                'then S81 checked once, on main as S80 left it, s80.txt beside its own.',
                () {
                  expect(checked, [
                    ['s80.txt'],
                    ['s80.txt', 's81.txt'],
                  ]);
                },
              );

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given two teams, one whose project app lands on main, the other whose project web does, neither project listing checkers, each with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and app\'s S80, writing server/s80.txt, and web\'s S81, writing server/s81.txt, passed,',
        () {
          late _Pool pool;
          late Teammate web;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
  web:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            web = await pool.team(await gitRepository(name: 'web'), {
              'S81': {'server/s81.txt': 'S81\n'},
            });
          });

          group(
            'when you land S80, then web\'s coordinator lands S81, and the checks pass in turn,',
            () {
              late String line;
              late UnitLand s80;
              late UnitLand s81;

              setUpAll(() async {
                await pool.land('S80');
                line = await pool.world.units.land(web.token, [
                  'S81',
                ], message: 'feat: Add S81');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.world.units.lands;
                s80 = await pool.landOf('S80');
                s81 = (await pool.world.landsOf(web)).single;
              });

              test(
                'then S81\'s check started once S80\'s land ended: the projects that list no checkers share the one here, one land at a time, as before.',
                () {
                  expect(
                    [
                      s80.phase,
                      s81.phase,
                      s81.checkingAt!.isAfter(s80.endedAt!),
                    ],
                    [LandPhase.landed, LandPhase.landed, isTrue],
                  );
                },
              );

              test(
                'then S81\'s call printed that it waits behind the lands before it, as S80\'s held the checker.',
                () {
                  expect(
                    line,
                    'S81 · queued to land on main, behind the lands before it',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, '
        'and another team, its coordinator started in app\'s folder subfolder/, with S82, writing server/s82.txt, passed,',
        () {
          late _Pool pool;
          late Teammate nested;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            final subfolder = await Directory(
              '${pool.repository}/subfolder',
            ).create();
            nested = await pool.team(subfolder.path, {
              'S82': {'server/s82.txt': 'S82\n'},
            });
          });

          group(
            'when you land S80, then S81, both checking at once, S80\'s check passes, then S81\'s, which checks again, the other coordinator lands S82, whose check passes, '
            'and the checks after pass,',
            () {
              late bool waited;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final again = (await untilGated(pool.scripts, 3)).last;
                await pool.world.units.land(nested.token, [
                  'S82',
                ], message: 'feat: Add S82');
                await sayAt((await untilGated(pool.scripts, 4)).last, 'pass');
                await until(
                  () =>
                      pool.hasLanded('S82', of: nested) ||
                      pool.world.logLines.any(
                        (line) =>
                            line.startsWith('the land of S82 waits to commit'),
                      ),
                  what: 'S82 held back, or landed',
                );
                waited = !pool.hasLanded('S82', of: nested);
                await sayAt(again, 'pass');
                await sayAt((await untilGated(pool.scripts, 5)).last, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S82 waited to commit for S81\'s check again: they land on one branch of one project, wherever their coordinators started.',
                () {
                  expect(waited, isTrue);
                },
              );

              test('then main holds S80, S81, then S82.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S81',
                  'feat: Add S82',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checker one, taking part server, its only part, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: { parts: [server] }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, which waits, the team\'s settings then rename part server to api, checker one taking api, '
            'and the checks pass in turn,',
            () {
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await pool.relist(
                  (scripts) =>
                      '''
projects:
  app:
    branch: main
    parts:
      api: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: { parts: [api] }
''',
                );
                await sayAt(s80, 'pass');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then main holds S80, then S81: checker one, taking all parts now, took S81, queued under the name server.',
                () {
                  expect(landed, ['feat: Add S80', 'feat: Add S81']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and the project\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80 and S81, each adding shared.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'project')}'
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'shared.txt': 'S80\n'},
                'S81': {'shared.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, and S80\'s check passes, then S81\'s,',
            () {
              late String landedAs;
              late TeamUnit s81;
              late List<String> findings;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final waiting = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', waiting), 'pass');
                await pool.untilLanded('S80');
                landedAs = await pool.world.git(pool.repository, [
                  'rev-parse',
                  '--short=7',
                  'main',
                ]);
                await sayAt(await pool.checkOf('S81', waiting), 'pass');
                await pool.world.units.lands;
                s81 = await pool.world.unitOf(pool.coordinator, 'S81');
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S81 findings',
                );
                landed = await pool.landed();
              });

              test(
                'then S81 went back to server-implementer with a blocker: its patch doesn\'t apply on main as S80 left it.',
                () {
                  expect(
                    [s81.status, findings[1]],
                    [
                      UnitStatus.fixing,
                      startsWith(
                        'blocker: its patch doesn\'t apply on main at $landedAs',
                      ),
                    ],
                  );
                },
              );

              test('then main holds S80 alone.', () {
                expect(landed, ['feat: Add S80']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and the project\'s check waiting at a gate of its own, passing once it says pass, '
        'and S81 and S82, writing notes/s81.txt and notes/s82.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'notes')}'
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S81': {'notes/s81.txt': 'S81\n'},
                'S82': {'notes/s82.txt': 'S82\n'},
              },
            );
          });

          test(
            'when you land S81 and S82 together, their check fails, S81\'s half passes, then S82\'s, '
            'then S82\'s half checked once S81\'s landed, on main with s81.txt: the halves check in turn, though a checker was free.',
            () async {
              await pool.world.units.land(
                pool.coordinator.token,
                ['S81', 'S82'],
                message: 'feat: Add S81\nfeat: Add S82',
              );
              await sayAt((await untilGated(pool.scripts, 1)).single, 'fail');
              await sayAt(
                await pool.checkOf('S81', await untilGated(pool.scripts, 2)),
                'pass',
              );
              await pool.untilLanded('S81');
              final second = await pool.checkOf(
                'S82',
                await untilGated(pool.scripts, 3),
              );
              await sayAt(second, 'pass');
              await pool.world.units.lands;

              expect(second.files, ['s81.txt', 's82.txt']);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, S80\'s check passes, S81\'s passes and it checks again, you land S82, '
            'and S82\'s check passes before S81\'s again, then S81\'s again passes, then S82\'s again,',
            () {
              late List<(String, List<String>)> checked;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final s81Again = (await untilGated(pool.scripts, 3)).last;
                await pool.land('S82');
                final s82 = (await untilGated(pool.scripts, 4)).last;
                await sayAt(s82, 'pass');
                await until(
                  () => pool.world.logLines.any(
                    (line) =>
                        line.startsWith('the land of S82 waits to commit'),
                  ),
                  what: 'S82 held back',
                );
                await sayAt(s81Again, 'pass');
                await sayAt((await untilGated(pool.scripts, 5)).last, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in gatedChecks(pool.scripts))
                    (await pool.unitOf(check), check.files),
                ];
                landed = await pool.landed();
              });

              test(
                'then main holds S80, S81, then S82: S82, whose check passed first, waited to commit for S81\'s check again.',
                () {
                  expect(landed, [
                    'feat: Add S80',
                    'feat: Add S81',
                    'feat: Add S82',
                  ]);
                },
              );

              test(
                'then S81 checked twice and S82 twice, S82 again on main as S81 left it.',
                () {
                  expect(
                    [for (final (unit, _) in checked.skip(2)) unit],
                    ['S81', 'S82', 'S82'],
                  );
                  expect(checked.last.$2, ['s80.txt', 's81.txt', 's82.txt']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, and S83, writing app/s83.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
                'S83': {'app/s83.txt': 'S83\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, both checking at once, S80\'s check passes, you land S82, then S83, which waits, S81\'s check passes and it checks again, '
            'then the checks pass in turn,',
            () {
              late List<Object> fourth;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await pool.land('S82');
                final s82 = (await untilGated(pool.scripts, 3)).last;
                await pool.land('S83');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final next = (await untilGated(pool.scripts, 4)).last;
                fourth = [await pool.unitOf(next), next.files];
                await sayAt(next, 'pass');
                await pool.untilLanded('S81');
                final s83 = (await untilGated(pool.scripts, 5)).last;
                await sayAt(s82, 'pass');
                final s82Again = (await untilGated(pool.scripts, 6)).last;
                await sayAt(s83, 'pass');
                await pool.untilLanded('S83');
                await sayAt(s82Again, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81 checked server again, on main as S80 left it, before S83 checked app, though S82\'s check of server was under way and S83\'s shares nothing with it: a land that checks again keeps its place.',
                () {
                  expect(fourth, [
                    'S81',
                    ['s80.txt', 's81.txt'],
                  ]);
                },
              );

              test('then main holds S80, S81, S83, then S82.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S81',
                  'feat: Add S83',
                  'feat: Add S82',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, an after-land script waiting at a gate of its own for S80, '
        'and S80, writing server/s80.txt, S81, writing app/s81.txt, S82, writing server/s82.txt, and S83, writing app/s83.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    after: bash $scripts/after.sh
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
                'S83': {'app/s83.txt': 'S83\n'},
              },
            );
            await pool.afterWaitsFor('S80');
          });

          group(
            'when you land S80, then S81, both checking at once, then S82 and S83, which wait, S80\'s check passes, S81\'s fails while S80\'s after-land script waits, '
            'and the checks after pass, the script too,',
            () {
              late String third;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                await pool.land('S82');
                await pool.land('S83');
                await sayAt(s80, 'pass');
                final after = (await untilGated(pool.afters, 1)).single;
                await sayAt(s81, 'fail');
                final next = (await untilGated(pool.scripts, 3)).last;
                third = await pool.unitOf(next);
                await sayAt(next, 'pass');
                await sayAt(after, 'pass');
                await sayAt((await untilGated(pool.scripts, 4)).last, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then the checker S81 left took S82, older than S83, though S82 touches server as S80 does: S80 was on main already, in its after-land script.',
                () {
                  expect(third, 'S82');
                },
              );

              test('then main holds S80, S82, then S83.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S82',
                  'feat: Add S83',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, an after-land script waiting at a gate of its own for S82, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, and S82, writing app/s82.txt, passed,',
        () {
          late _Pool pool;

          setUpAll(() async {
            pool = await _Pool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    after: bash $scripts/after.sh
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'app/s82.txt': 'S82\n'},
              },
            );
            await pool.afterWaitsFor('S82');
          });

          group(
            'when you land S80, then S81, both checking at once, S80\'s check passes, then S81\'s, which checks again, you land S82, whose check passes, '
            'and S81\'s again passes while S82\'s after-land script waits, the server restarts, then the script ends,',
            () {
              late bool landedMeanwhile;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final again = (await untilGated(pool.scripts, 3)).last;
                await pool.land('S82');
                await sayAt((await untilGated(pool.scripts, 4)).last, 'pass');
                final after = (await untilGated(pool.afters, 1)).single;
                await sayAt(again, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await pool.world.restart();
                try {
                  await until(
                    () => pool.hasLanded('S81'),
                    within: absentFor,
                    what: 'S81 landed while S82\'s after-land script waits',
                  );
                  landedMeanwhile = true;
                } on TimeoutException {
                  landedMeanwhile = false;
                }
                await sayAt(after, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81 didn\'t land while S82\'s after-land script waited: the commits S82 began end first, across the restart.',
                () {
                  expect(landedMeanwhile, isFalse);
                },
              );

              test('then main holds S80, S82, then S81.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S82',
                  'feat: Add S81',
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

/// A team whose project app lands on main (mechanics only): its settings
/// the lanes of [quietTeam] and the `projects:` that [projects] gives once
/// the gates' folder, its argument, is made; its implementer
/// server-implementer and its reviewer server-reviewer; and each of
/// [passed], by its name, passed, writing the files it names.
final class _Pool {
  _Pool._(
    this.world,
    this.coordinator,
    this.implementer,
    this.scripts,
    this.repository,
    this.before,
  );

  final UnitWorld world;
  final Teammate coordinator;
  final Teammate implementer;

  /// The folder its checks' gates are made in ([ownGateCheck]).
  final String scripts;
  final String repository;

  /// main's commit before any land.
  final String before;

  static Future<_Pool> start(
    TestSessionBuilder sessionBuilder, {
    required String Function(String scripts) projects,
    required Map<String, Map<String, String>> passed,
  }) async {
    final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
    final coordinator = await world.coordinator();
    final scripts = await scratchFolder('gates');
    await File(
      world.teamYaml,
    ).writeAsString('$quietTeam\n${projects(scripts)}');
    final repository = world.repositoryOf(coordinator);
    final before = await world.git(repository, ['rev-parse', 'main']);
    final implementer = await _passed(world, coordinator, passed);
    return _Pool._(
      world,
      coordinator,
      implementer,
      scripts,
      repository,
      before,
    );
  }

  /// [coordinator]'s implementer server-implementer and its reviewer
  /// server-reviewer, and each of [passed], by its name, passed, writing
  /// the files it names, its patch written in [writer]'s repository, its
  /// own unless given; returns the implementer (mechanics only).
  static Future<Teammate> _passed(
    UnitWorld world,
    Teammate coordinator,
    Map<String, Map<String, String>> passed, {
    Teammate? writer,
  }) async {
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
    for (final MapEntry(key: name, value: files) in passed.entries) {
      await world.passedWith(
        coordinator,
        implementer,
        reviewer,
        name,
        await world.patchWriting(writer ?? coordinator, files),
      );
    }
    return implementer;
  }

  /// Another coordinator's team, its chat started in folder [cwd], with
  /// each of [passed] passed as [start]'s, its patch written as this
  /// one's; returns its coordinator (mechanics only).
  Future<Teammate> team(
    String cwd,
    Map<String, Map<String, String>> passed,
  ) async {
    final other = await coordinatorIn(world.chats, cwd: cwd);
    await _passed(world, other, passed, writer: coordinator);
    return other;
  }

  /// The folder the after-land script's gate is made in ([afterWaitsFor]).
  String get afters => '$scripts/after';

  /// Makes `after.sh`, in the gates' folder, the script a project's
  /// `after:` runs: for unit [name]'s land, it waits at a gate of its own
  /// in [afters] ([ownGateCheck]); for any other's, it ends at once
  /// (mechanics only).
  Future<void> afterWaitsFor(String name) async {
    await Directory(afters).create();
    await File('$scripts/after.sh').writeAsString(
      'if [ "\$2" = $name ]; then ${ownGateCheck(afters, 'after')}; fi\n',
    );
  }

  /// Writes the team's settings again, the lanes of [quietTeam] and the
  /// `projects:` that [projects] gives for the gates' folder, as the
  /// owner's edit of them does (mechanics only).
  Future<void> relist(String Function(String scripts) projects) =>
      File(world.teamYaml).writeAsString('$quietTeam\n${projects(scripts)}');

  /// Lands unit [name] alone, as `feat: Add <name>`; returns its call's
  /// line.
  Future<String> land(String name) => world.units.land(coordinator.token, [
    name,
  ], message: 'feat: Add $name');

  /// The subjects of main's commits since [before], the first first.
  Future<List<String>> landed() async {
    final log = await world.git(repository, [
      'log',
      '--reverse',
      '--format=%s',
      '$before..main',
    ]);
    return log.isEmpty ? const [] : log.split('\n');
  }

  /// Whether unit [name], of [of]'s team, this one's unless given, landed.
  bool hasLanded(String name, {Teammate? of}) => world.units
      .unitsOf((of ?? coordinator).chatId)
      .any((unit) => unit.name == name && unit.status == UnitStatus.landed);

  /// Waits for unit [name], of [of]'s team, this one's unless given, to
  /// land.
  Future<void> untilLanded(String name, {Teammate? of}) =>
      until(() => hasLanded(name, of: of), what: '$name landed');

  /// Waits for unit [name]'s land to be [phase], as its row says.
  Future<void> untilPhase(String name, LandPhase phase) => untilDone(() async {
    while ((await landOf(name)).phase != phase) {}
  }(), '$name\'s land $phase');

  /// The unit whose land [check] checks, by its worktree's name.
  Future<String> unitOf(GatedCheck check) async {
    final names = {
      for (final unit in world.units.unitsOf(coordinator.chatId))
        unit.id: unit.name,
    };
    final tree = check.worktree.split('/').last;
    final land = (await world.landsOf(coordinator)).singleWhere(
      (land) => land.worktree?.split('/').last == tree,
    );
    return [for (final id in land.units) names[id]].join(' ');
  }

  /// The land of unit [name], as its row is now: the last called.
  Future<UnitLand> landOf(String name) async {
    final id = world.units
        .unitsOf(coordinator.chatId)
        .singleWhere((unit) => unit.name == name)
        .id;
    return (await world.landsOf(
      coordinator,
    )).lastWhere((land) => land.units.contains(id));
  }

  /// The last of [checks] that checks unit [name]'s land.
  Future<GatedCheck> checkOf(String name, List<GatedCheck> checks) async {
    for (final check in checks.reversed) {
      if (await unitOf(check) == name) return check;
    }
    throw StateError('no check of $name');
  }
}
