import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';

/// A land that loses one it was checked over (S456; SPEC §19, Checkers, a
/// pool; land_checked_over_test.dart), which fails, goes back, is dropped
/// or moves behind it: it starts again at the queue's front without it
/// while it checks, or checks again what they share once it passed.
void main() {
  withServerpod(
    'A land that loses one it was checked over',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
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
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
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
            'when you land S80, then S81, and S80\'s check fails while S81\'s waits, then S81\'s next check passes,',
            () {
              late bool firstRuns;
              late List<Object> next;
              late String tip;
              late ({
                String head,
                String parent,
                List<String> committed,
                List<String> staged,
              })
              nextTree;
              late TeamUnit back;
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
                tip = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                nextTree = await worktreeOf(again);
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                back = await pool.world.unitOf(pool.coordinator, 'S80');
                landed = await pool.landed();
              });

              test(
                'then S81\'s next check built on main\'s tip itself, its own s81.txt alone staged against it.',
                () {
                  expect(
                    [nextTree.head, nextTree.staged],
                    [
                      tip,
                      ['app/s81.txt'],
                    ],
                  );
                },
              );

              test(
                'then S81\'s first check stopped, and its next ran on main with its own s81.txt alone.',
                () {
                  expect(
                    [firstRuns, next],
                    [
                      false,
                      [
                        'S81',
                        ['s81.txt'],
                      ],
                    ],
                  );
                },
              );

              test(
                'then S80 went back to server-implementer, and main holds S81 alone.',
                () {
                  expect(
                    [back.status, landed],
                    [
                      UnitStatus.fixing,
                      ['feat: Add S81'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and a part app, of app/, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and whose tests name test/notes_test.dart\'s "a note" failing and fail with exit 1 while app/s80.txt is there, and whose rerun waits at a gate of its own, '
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
      app:
        paths: [app/]
        check: '${ownGateCheck(scripts, 'app')}'
        tests: 'if [ -e app/s80.txt ]; then echo "00:01 +0 -1: test/notes_test.dart: a note [E]"; exit 1; fi'
        rerun: '${ownGateCheck(scripts, 'rerun')}'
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
            'when you land S80, then S81, S81\'s check passes over S80 and its tests run again, and S80\'s check fails while they do, then S81\'s next check passes,',
            () {
              late List<String> rerunning;
              late bool rerunRuns;
              late List<Object> next;
              late UnitLand land;
              late List<String> flakeWakes;
              late TeamUnit back;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                final s80 = await pool.checkOf('S80', first);
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final rerun = (await untilGated(pool.scripts, 3)).last;
                rerunning = [rerun.name, await pool.unitOf(rerun)];
                await sayAt(s80, 'fail');
                final again = (await untilGated(pool.scripts, 4)).last;
                rerunRuns = await checkRuns(rerun);
                next = [await pool.unitOf(again), again.files];
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                land = await pool.landOf('S81');
                flakeWakes = [
                  for (final wake in await pool.world.wakesOf(pool.coordinator))
                    if (wake.startsWith('flake in the land of')) wake,
                ];
                back = await pool.world.unitOf(pool.coordinator, 'S80');
                landed = await pool.landed();
              });

              test(
                'then S81\'s tests ran again over S80, their rerun waiting at its gate as S80\'s check failed (S469; S456).',
                () {
                  expect(rerunning, ['rerun', 'S81']);
                },
              );

              test(
                'then S81\'s rerun stopped, and its next check ran on main with its own s81.txt alone (S469; S456).',
                () {
                  expect(
                    [rerunRuns, next],
                    [
                      false,
                      [
                        'S81',
                        ['s81.txt'],
                      ],
                    ],
                  );
                },
              );

              test(
                'then S81\'s land records no flake, and you are woken of none, as its stopped rerun changed nothing (S469; S456).',
                () {
                  expect([land.flakes, flakeWakes], [null, <String>[]]);
                },
              );

              test(
                'then S80 went back to server-implementer, and main holds S81 alone.',
                () {
                  expect(
                    [back.status, landed],
                    [
                      UnitStatus.fixing,
                      ['feat: Add S81'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, in that order, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80, writing app/s80.txt, and S81, writing server/s81.txt and app/s81.txt, passed,',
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
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n', 'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, S81\'s checks pass while S80\'s waits, then S80\'s fails, '
            'and each check after passes,',
            () {
              late List<List<Object>> s81Checks;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await sayAt((await untilGated(pool.scripts, 3)).last, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await sayAt(s80, 'fail');
                await pool.passUntilLanded(['S81'], said: 3);
                await pool.world.units.lands;
                s81Checks = [
                  for (final check in gatedChecks(pool.scripts).skip(1))
                    [check.name, check.files],
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 checked app again, on main without S80\'s s80.txt, its server check not run again: S80 touched app alone.',
                () {
                  expect(s81Checks, [
                    [
                      'server',
                      ['s81.txt'],
                    ],
                    [
                      'app',
                      ['s80.txt', 's81.txt'],
                    ],
                    [
                      'app',
                      ['s81.txt'],
                    ],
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
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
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
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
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
            'when you land S80, then S81, drop S80 while both check, S80\'s check passes, then S81\'s next check passes,',
            () {
              late bool firstRuns;
              late List<Object> next;
              late String tip;
              late ({
                String head,
                String parent,
                List<String> committed,
                List<String> staged,
              })
              nextTree;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                final s81 = await pool.checkOf('S81', first);
                await pool.world.units.drop(pool.coordinator.token, 'S80');
                await sayAt(await pool.checkOf('S80', first), 'pass');
                final again = (await untilGated(pool.scripts, 3)).last;
                firstRuns = await checkRuns(s81);
                next = [await pool.unitOf(again), again.files];
                tip = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                nextTree = await worktreeOf(again);
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81\'s next check built on main\'s tip itself, its own s81.txt alone staged against it.',
                () {
                  expect(
                    [nextTree.head, nextTree.staged],
                    [
                      tip,
                      ['app/s81.txt'],
                    ],
                  );
                },
              );

              test(
                'then S81\'s first check stopped, and its next ran on main with its own s81.txt alone.',
                () {
                  expect(
                    [firstRuns, next],
                    [
                      false,
                      [
                        'S81',
                        ['s81.txt'],
                      ],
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
        'Given a team whose project app lands on main, with checkers one and two, and parts client, of client/, and app, of app/, which reads client, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80, writing app/s80.txt, and S81, writing client/s81.txt, passed,',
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
      client: { paths: [client/], check: '${ownGateCheck(scripts, 'client')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}', reads: [client] }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'client/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, S81\'s check passes while S80\'s waits, then S80\'s fails, '
            'and S81\'s next check passes,',
            () {
              late List<String> appOfFirst;
              late List<Object> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final first = (await untilGated(pool.scripts, 2)).last;
                appOfFirst = filesIn(first, 'app');
                await sayAt(first, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await sayAt(s80, 'fail');
                final next = (await untilGated(pool.scripts, 3)).last;
                again = [next.name, filesIn(next, 'app')];
                await sayAt(next, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81\'s client check ran first with S80\'s app/s80.txt in its tree: S80\'s app reads client.',
                () {
                  expect(appOfFirst, ['s80.txt']);
                },
              );

              test(
                'then S81 checked client again, on main without S80\'s app/s80.txt: the part it shared with S80 both ways.',
                () {
                  expect(again, ['client', <String>[]]);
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
        'Given a team whose project app lands on main, with checkers one and two, and parts app, of app/, and server, of server/, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, main holding app/test/notes_test.dart, '
        'and S80, pinning that test to decision notes/p1 A, S81, changing its assertion, and S82, writing server/s82.txt, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            const notesTest = """
import 'package:test/test.dart';

void main() {
  test('when one is read, then one stays unread.', () {
    final first = 1;
    final second = first + 1;
    final third = second + 1;
    final fourth = third + 1;
    final fifth = fourth + 1;
    final sixth = fifth + 1;
    expect(sixth - 5, 1);
  });
}
""";
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
      two: {}
''',
              committed: {'app/test/notes_test.dart': notesTest},
              passed: {
                'S80': {
                  'app/test/notes_test.dart': notesTest.replaceFirst(
                    'then one stays unread.',
                    'then one stays unread (notes/p1 A).',
                  ),
                },
                'S81': {
                  'app/test/notes_test.dart': notesTest.replaceFirst(
                    'expect(sixth - 5, 1);',
                    'expect(sixth - 5, greaterThan(0));',
                  ),
                },
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, then S81 and S82, S82\'s check passes while S80\'s waits, then S80\'s fails, '
            'and S81\'s next check passes,',
            () {
              late String second;
              late List<Object> third;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await pool.land('S82');
                final s82 = (await untilGated(pool.scripts, 2)).last;
                second = await pool.unitOf(s82);
                await sayAt(s82, 'pass');
                await sayAt(s80, 'fail');
                final next = (await untilGated(pool.scripts, 3)).last;
                third = [
                  await pool.unitOf(next),
                  File(
                    '${next.worktree}/app/test/notes_test.dart',
                  ).readAsStringSync().contains('notes/p1 A'),
                ];
                await sayAt(next, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S82 was checked while S81 waited, off the checkers, for S80, whose patch pinned the test S81 changes.',
                () {
                  expect(second, 'S82');
                },
              );

              test(
                'then S81 was checked once S80 failed, on main without its pin.',
                () {
                  expect(third, ['S81', false]);
                },
              );

              test('then main holds S82, then S81.', () {
                expect(landed, ['feat: Add S82', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts app, of app/, and server, of server/, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, main holding app/test/notes_test.dart, '
        'and S80, writing app/s80.txt, S81, pinning that test to decision notes/p1 A, S82, changing its assertion, and S83, writing server/s83.txt, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            const notesTest = """
import 'package:test/test.dart';

void main() {
  test('when one is read, then one stays unread.', () {
    final first = 1;
    final second = first + 1;
    final third = second + 1;
    final fourth = third + 1;
    final fifth = fourth + 1;
    final sixth = fifth + 1;
    expect(sixth - 5, 1);
  });
}
""";
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      one: {}
      two: {}
''',
              committed: {'app/test/notes_test.dart': notesTest},
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {
                  'app/test/notes_test.dart': notesTest.replaceFirst(
                    'then one stays unread.',
                    'then one stays unread (notes/p1 A).',
                  ),
                },
                'S82': {
                  'app/test/notes_test.dart': notesTest.replaceFirst(
                    'expect(sixth - 5, 1);',
                    'expect(sixth - 5, greaterThan(0));',
                  ),
                },
                'S83': {'server/s83.txt': 'S83\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, S81\'s check passes while S80\'s waits, S80\'s fails, you land S82 and S83 while S81 checks again, S83\'s check passes, '
            'then S81\'s check again fails, and S82\'s next check passes,',
            () {
              late String fourth;
              late List<Object> fifth;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await sayAt(s80, 'fail');
                final again = (await untilGated(pool.scripts, 3)).last;
                await pool.land('S82');
                await pool.land('S83');
                final s83 = (await untilGated(pool.scripts, 4)).last;
                fourth = await pool.unitOf(s83);
                await sayAt(s83, 'pass');
                await sayAt(again, 'fail');
                final next = (await untilGated(pool.scripts, 5)).last;
                fifth = [
                  await pool.unitOf(next),
                  File(
                    '${next.worktree}/app/test/notes_test.dart',
                  ).readAsStringSync().contains('notes/p1 A'),
                ];
                await sayAt(next, 'pass');
                await pool.untilLanded('S82');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S83 was checked while S82 waited, off the checkers, for S81\'s check again: S81 had passed, but not yet again.',
                () {
                  expect(fourth, 'S83');
                },
              );

              test(
                'then S82 was checked once S81 failed, on main without S81\'s pin.',
                () {
                  expect(fifth, ['S82', false]);
                },
              );

              test('then main holds S83, then S82.', () {
                expect(landed, ['feat: Add S83', 'feat: Add S82']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts client, of client/, and app, of app/, which reads client, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80, writing app/s80.txt, and S81, writing client/s81.txt, passed,',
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
      client: { paths: [client/], check: '${ownGateCheck(scripts, 'client')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}', reads: [client] }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'client/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, S81\'s check passes while S80\'s waits, S80\'s fails as the server stops once S80\'s land is written failed, '
            'and the server starts again, and S81\'s next check passes,',
            () {
              late List<Object> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await pool.world.restartStoppingWhen(
                  () async =>
                      (await pool.landOf('S80')).phase == LandPhase.failed,
                );
                await sayAt(s80, 'fail');
                await pool.untilPhase('S80', LandPhase.failed);
                await pool.world.restart();
                final next = (await untilGated(pool.scripts, 3)).last;
                again = [next.name, filesIn(next, 'app')];
                await sayAt(next, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81 checked client again, on main without S80\'s app/s80.txt, once the server started: the part it shared with S80 both ways.',
                () {
                  expect(again, ['client', <String>[]]);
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
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, S81, S82 and S83, writing app/s80.txt, app/s81.txt, app/s82.txt and app/s83.txt, passed,',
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
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'app/s82.txt': 'S82\n'},
                'S83': {'app/s83.txt': 'S83\n'},
              },
            );
          });

          group(
            'when you land S80, S81, S82 and S83, in that order, move S83 first, S81\'s check passes while S80\'s waits, '
            'then each check passes in turn,',
            () {
              late List<Object> third;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82', 'S83']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                await pool.world.units.move(
                  pool.coordinator.token,
                  'S83',
                  first: true,
                );
                await sayAt(await pool.checkOf('S81', first), 'pass');
                final s83 = (await untilGated(pool.scripts, 3)).last;
                third = [await pool.unitOf(s83), s83.files];
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.passUntilLanded(
                  ['S80', 'S81', 'S82', 'S83'],
                  said: 2,
                );
                await pool.world.units.lands;
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then the checker S81\'s pass freed took S83, moved first, and checked it over S80 and S81: its app folder held s80.txt, s81.txt and s83.txt.',
                () {
                  expect(third, [
                    'S83',
                    ['s80.txt', 's81.txt', 's83.txt'],
                  ]);
                },
              );

              test(
                'then main holds S80, S81, S83, then S82, each checked once.',
                () {
                  expect(
                    [landed, checks],
                    [
                      [
                        'feat: Add S80',
                        'feat: Add S81',
                        'feat: Add S83',
                        'feat: Add S82',
                      ],
                      4,
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
