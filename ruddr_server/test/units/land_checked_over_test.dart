import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/land_gates.dart';
import 'support/land_pool.dart';

/// A land checks over the lands under way that share its parts (S456;
/// SPEC §19, Checkers, a pool): on its branch's tip, their patches applied
/// in their order, then its own, so none checks twice. It commits right
/// after them, with no second check, and a checker is free once its
/// land's check passes. One that loses a land it was checked over, which
/// fails, goes back or is dropped, starts again at the queue's front
/// without it while it checks, or checks again what they share once it
/// passed. A failure over a land that hasn't passed waits for it, and a
/// patch that applies on the tip but not over the lands ahead waits in the
/// queue for them, unchecked (the coordinator's answers to S456's
/// questions).
void main() {
  withServerpod(
    'A land checked over the lands ahead',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checkers one, of 1 core, and two, of 2 cores, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, and S82, writing server/s82.txt, passed,',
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
      one: { cores: 1 }
      two: { cores: 2 }
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81, then S82, S81\'s check passes while S80\'s waits, then S82\'s, then S80\'s,',
            () {
              late GatedCheck s80;
              late GatedCheck s81;
              late GatedCheck s82;
              late String tip;
              late ({
                String head,
                String parent,
                List<String> committed,
                List<String> staged,
              })
              s81Tree;
              late List<String> whileS80Checks;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                s80 = await pool.checkOf('S80', first);
                s81 = await pool.checkOf('S81', first);
                tip = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                s81Tree = await worktreeOf(s81);
                await sayAt(s81, 'pass');
                s82 = (await untilGated(pool.scripts, 3)).last;
                whileS80Checks = await pool.landed();
                await sayAt(s82, 'pass');
                await pool.untilLanded('S82');
                await sayAt(s80, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S81\'s check ran on main with S80\'s s80.txt beside its own, and S80\'s with its own alone.',
                () {
                  expect(
                    [s80.files, s81.files],
                    [
                      ['s80.txt'],
                      ['s80.txt', 's81.txt'],
                    ],
                  );
                },
              );

              test(
                'then S81\'s worktree had S80\'s patch committed over main\'s tip as its HEAD, and its own s81.txt alone staged against it.',
                () {
                  expect(
                    [s81Tree.parent, s81Tree.committed, s81Tree.staged],
                    [
                      tip,
                      ['app/s80.txt'],
                      ['app/s81.txt'],
                    ],
                  );
                },
              );

              test(
                'then S82 checked on two, the checker S81\'s pass freed, while S81 waited to commit.',
                () {
                  expect(
                    [s81.cores, s82.cores, whileS80Checks],
                    ['2', '2', <String>[]],
                  );
                },
              );

              test(
                'then main holds S82, S80, then S81, each checked once: S82, which shares no part, landed as it passed, and S81 right after S80, the land it was checked over.',
                () {
                  expect(
                    [landed, checks],
                    [
                      ['feat: Add S82', 'feat: Add S80', 'feat: Add S81'],
                      3,
                    ],
                  );
                },
              );
            },
          );
        },
      );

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
        'and S80, writing app/s80.txt and notes.txt, and S81, writing app/s81.txt, passed,',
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
                'S80': {'app/s80.txt': 'S80\n', 'notes.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, you commit a notes.txt of your own on main while both check, S80\'s check passes, its patch no longer applying, '
            'then S81\'s next check passes,',
            () {
              late TeamUnit back;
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
                await File('${pool.repository}/notes.txt').writeAsString(
                  'Yours\n',
                );
                await pool.world.git(pool.repository, ['add', 'notes.txt']);
                await pool.world.git(pool.repository, [
                  'commit',
                  '-q',
                  '-m',
                  'Yours',
                ]);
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
                back = await pool.world.unitOf(pool.coordinator, 'S80');
                landed = await pool.landed();
              });

              test(
                'then S80 went back to server-implementer, its patch not applying on main as your commit left it.',
                () {
                  expect(
                    [back.status, back.landFailed?.split(' · ').first],
                    [
                      UnitStatus.fixing,
                      'not landed: its patch doesn\'t apply, so nothing was '
                          'committed',
                    ],
                  );
                },
              );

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

              test('then main holds your commit, then S81.', () {
                expect(landed, ['Yours', 'feat: Add S81']);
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
        'Given a team whose project app lands on main, with checkers one and two, and parts client, of client/, and app, of app/, which reads client, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing client/s80.txt, and S81, writing app/s81.txt, passed,',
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
                'S80': {'client/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, S81\'s check passes while S80\'s waits, then S80\'s,',
            () {
              late List<String> clientOfS81;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                final s81 = await pool.checkOf('S81', first);
                clientOfS81 = filesIn(s81, 'client');
                await sayAt(s81, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S81\'s app check ran with S80\'s client/s80.txt in its tree: app reads client.',
                () {
                  expect(clientOfS81, ['s80.txt']);
                },
              );

              test('then main holds S80, then S81, each checked once.', () {
                expect(
                  [landed, checks],
                  [
                    ['feat: Add S80', 'feat: Add S81'],
                    2,
                  ],
                );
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

      group(
        'Given a team whose project app lands on main, with checkers one and two, its own check, project, and a part app, of app/, each check waiting at a gate of its own, passing once it says pass, '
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
    check: '${ownGateCheck(scripts, 'project')}'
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
            'when you land S80, then S81, you commit an app/yours.txt of your own on main while both check, '
            'and each check passes in turn,',
            () {
              late List<List<Object>> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final projects = await untilGated(pool.scripts, 2);
                await File('${pool.repository}/app/yours.txt').create(
                  recursive: true,
                );
                await File(
                  '${pool.repository}/app/yours.txt',
                ).writeAsString('Yours\n');
                await pool.world.git(pool.repository, ['add', 'app/yours.txt']);
                await pool.world.git(pool.repository, [
                  'commit',
                  '-q',
                  '-m',
                  'Yours',
                ]);
                for (final check in projects) {
                  await sayAt(check, 'pass');
                }
                final apps = await untilGated(pool.scripts, 4);
                for (final check in apps.skip(2)) {
                  await sayAt(check, 'pass');
                }
                await pool.passUntilLanded(['S80', 'S81'], said: 4);
                await pool.world.units.lands;
                again = [
                  for (final check in gatedChecks(pool.scripts).skip(4))
                    [await pool.unitOf(check), check.name, check.files],
                ];
                landed = await pool.landed();
              });

              test(
                'then S80, then S81, each ran its project\'s check and its app check again, on main with your yours.txt: neither was checked over your commit.',
                () {
                  expect(again, [
                    ['S80', 'project', <String>[]],
                    [
                      'S80',
                      'app',
                      ['s80.txt', 'yours.txt'],
                    ],
                    ['S81', 'project', <String>[]],
                    [
                      'S81',
                      'app',
                      ['s80.txt', 's81.txt', 'yours.txt'],
                    ],
                  ]);
                },
              );

              test('then main holds your commit, S80, then S81.', () {
                expect(landed, ['Yours', 'feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with its one checker, its own check, project, and parts server, of server/, and app, of app/, in that order, each check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt and app/s80.txt, passed,',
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
    check: '${ownGateCheck(scripts, 'project')}'
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n', 'app/s80.txt': 'S80\n'},
              },
            );
          });

          group(
            'when you land S80, you commit an app/yours.txt of your own on main while its project\'s check waits, '
            'and each check passes in turn,',
            () {
              late List<List<Object>> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final project = (await untilGated(pool.scripts, 1)).single;
                await File('${pool.repository}/app/yours.txt').create(
                  recursive: true,
                );
                await File(
                  '${pool.repository}/app/yours.txt',
                ).writeAsString('Yours\n');
                await pool.world.git(pool.repository, ['add', 'app/yours.txt']);
                await pool.world.git(pool.repository, [
                  'commit',
                  '-q',
                  '-m',
                  'Yours',
                ]);
                await sayAt(project, 'pass');
                await pool.passUntilLanded(['S80'], said: 1);
                await pool.world.units.lands;
                again = [
                  for (final check in gatedChecks(pool.scripts).skip(3))
                    [check.name, check.files],
                ];
                landed = await pool.landed();
              });

              test(
                'then S80 ran its project\'s check and its app check again, on main with your yours.txt, its server check not again: your commit touched app alone (S469; S456).',
                () {
                  expect(again, [
                    ['project', <String>[]],
                    [
                      'app',
                      ['s80.txt', 'yours.txt'],
                    ],
                  ]);
                },
              );

              test('then main holds your commit, then S80.', () {
                expect(landed, ['Yours', 'feat: Add S80']);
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

          test(
            'when you land S80, then S81, S81\'s check passes while S80\'s waits, the server restarts, then S80\'s check passes, '
            'then main holds S80, then S81, each checked once: the restart took the chain up in its order.',
            () async {
              await pool.land('S80');
              await pool.land('S81');
              final first = await untilGated(pool.scripts, 2);
              await sayAt(await pool.checkOf('S81', first), 'pass');
              await pool.untilPhase('S81', LandPhase.committing);
              await pool.world.restart();
              await sayAt(await pool.checkOf('S80', first), 'pass');
              await pool.untilLanded('S81');
              await pool.world.units.lands;

              expect(
                [await pool.landed(), gatedChecks(pool.scripts).length],
                [
                  ['feat: Add S80', 'feat: Add S81'],
                  2,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one, of 1 core, and two, of 2 cores, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, and S82, writing server/s82.txt, passed,',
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
      one: { cores: 1 }
      two: { cores: 2 }
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81, then S82, S81\'s check fails while S80\'s waits, then S80\'s fails, '
            'and each check after passes in turn,',
            () {
              late (String, String) third;
              late UnitStatus whileS80Checks;
              late List<Object> next;
              late TeamUnit back;
              late List<String> landed;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S81', first), 'fail');
                final s82 = (await untilGated(pool.scripts, 3)).last;
                third = (await pool.unitOf(s82), s82.cores);
                whileS80Checks = (await pool.world.unitOf(
                  pool.coordinator,
                  'S81',
                )).status;
                await sayAt(await pool.checkOf('S80', first), 'fail');
                final again = (await untilGated(pool.scripts, 4)).last;
                next = [await pool.unitOf(again), again.files];
                await sayAt(s82, 'pass');
                await pool.untilLanded('S82');
                await sayAt(again, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                back = await pool.world.unitOf(pool.coordinator, 'S80');
                landed = await pool.landed();
              });

              test(
                'then S82 checked on two, the checker S81\'s failure freed, while S81 stayed passed, its failure waiting for S80\'s check.',
                () {
                  expect(
                    [third, whileS80Checks],
                    [('S82', '2'), UnitStatus.passed],
                  );
                },
              );

              test(
                'then S81\'s check ran again once S80\'s failed, on main with its own s81.txt alone.',
                () {
                  expect(next, [
                    'S81',
                    ['s81.txt'],
                  ]);
                },
              );

              test(
                'then S80 went back to server-implementer, and main holds S82, then S81.',
                () {
                  expect(
                    [back.status, landed],
                    [
                      UnitStatus.fixing,
                      ['feat: Add S82', 'feat: Add S81'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and S80 and S81, writing app/s80.txt and app/s81.txt, and S82, writing server/s82.txt, passed,',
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
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81, then S82, S81\'s check fails while S80\'s waits, then S80\'s passes, then S82\'s,',
            () {
              late TeamUnit back;
              late List<String> landed;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S81', first), 'fail');
                final s82 = (await untilGated(pool.scripts, 3)).last;
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilLanded('S80');
                await sayAt(s82, 'pass');
                await pool.world.units.lands;
                back = await pool.world.unitOf(pool.coordinator, 'S81');
                landed = await pool.landed();
              });

              test(
                'then S81 went back to server-implementer with its own failure, its app part\'s check\'s exit 3, once S80\'s check passed (S469; lands-speed/p3 A).',
                () {
                  expect(
                    [back.status, back.landFailed?.split(' · ').first],
                    [
                      UnitStatus.fixing,
                      'not landed: the app part\'s check failed with exit 3, '
                          'so nothing was committed',
                    ],
                  );
                },
              );

              test('then main holds S80, then S82.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S82']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, main holding app/lines.txt, '
        'and S80 and S81, changing line 6 of app/lines.txt to six and to SIX, and S82, writing server/s82.txt, passed,',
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
              committed: {'app/lines.txt': _lines},
              passed: {
                'S80': {
                  'app/lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n'),
                },
                'S81': {
                  'app/lines.txt': _lines.replaceFirst('\n6\n', '\nSIX\n'),
                },
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81, then S82, and S80\'s check passes, then S82\'s,',
            () {
              late String second;
              late List<(String, bool)> whileS80Checks;
              late String landedAt;
              late List<String> findings;
              late List<String> landed;
              late int checks;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                second = await pool.unitOf(first.last);
                whileS80Checks = pool.queue();
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilBack('S81');
                landedAt = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S81 findings',
                );
                await sayAt(first.last, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S82 checked on the checker S81 left, while S81 waited in the queue, unchecked: its patch doesn\'t apply over S80\'s.',
                () {
                  expect(
                    [second, whileS80Checks],
                    [
                      'S82',
                      [('S80', true), ('S82', true), ('S81', false)],
                    ],
                  );
                },
              );

              test(
                'then S81 went back to server-implementer once S80 landed, never checked, its findings naming app/lines.txt and S80\'s commit, which changed it since its base.',
                () {
                  expect(
                    [findings.skip(1).toList(), checks],
                    [
                      [
                        'blocker: its patch doesn\'t apply on main at '
                            '${landedAt.substring(0, 7)}',
                        'a conflict in app/lines.txt',
                        'app/lines.txt changed since its base '
                            '${pool.before.substring(0, 7)} in '
                            '${landedAt.substring(0, 7)} (feat: Add S80)',
                      ],
                      2,
                    ],
                  );
                },
              );

              test('then main holds S80, then S82.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S82']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, main holding app/lines.txt, '
        'and S80 and S81, changing line 6 of app/lines.txt to six and to SIX, and S82, writing server/s82.txt, passed,',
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
              committed: {'app/lines.txt': _lines},
              passed: {
                'S80': {
                  'app/lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n'),
                },
                'S81': {
                  'app/lines.txt': _lines.replaceFirst('\n6\n', '\nSIX\n'),
                },
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80, S81, then S82, S80\'s check fails while S82\'s waits, '
            'then each check after passes in turn,',
            () {
              late (String, String) third;
              late List<String> landed;

              setUpAll(() async {
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.land(name);
                }
                final first = await untilGated(pool.scripts, 2);
                await sayAt(await pool.checkOf('S80', first), 'fail');
                final s81 = (await untilGated(pool.scripts, 3)).last;
                third = (
                  await pool.unitOf(s81),
                  File(
                    '${s81.worktree}/app/lines.txt',
                  ).readAsLinesSync()[5],
                );
                await sayAt(first.last, 'pass');
                await pool.untilLanded('S82');
                await sayAt(s81, 'pass');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81 was checked once S80 went back, on main with its own line 6.',
                () {
                  expect(third, ('S81', 'SIX'));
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
        'Given a team whose project app lands on main, with no checkers listed, a part server, of server/, whose check waits at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and S79, S80, S81 and S82, writing server/s79.txt, server/s80.txt, server/s81.txt and server/s82.txt, passed,',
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
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
            await pool.afterWaitsFor('S79');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, you land S80, S81 and S82, S80\'s and S81\'s checks pass while S82\'s waits, '
            'and you drop S80, S79\'s script ends, and each check after passes,',
            () {
              late List<Object> next;
              late List<Object> after;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                for (final name in ['S80', 'S81', 'S82']) {
                  await pool.land(name);
                }
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await sayAt((await untilGated(pool.scripts, 3)).last, 'pass');
                await untilGated(pool.scripts, 4);
                await pool.world.units.drop(pool.coordinator.token, 'S80');
                await sayAt(script, 'pass');
                final again = (await untilGated(pool.scripts, 5)).last;
                next = [await pool.unitOf(again), again.files];
                await sayAt(again, 'pass');
                final last = (await untilGated(pool.scripts, 6)).last;
                after = [await pool.unitOf(last), last.files];
                await sayAt(last, 'pass');
                await pool.untilLanded('S82');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S81, which passed over S80, checks again first, without it, ahead of S82, which starts again at the queue\'s front.',
                () {
                  expect(next, [
                    'S81',
                    ['s79.txt', 's81.txt'],
                  ]);
                },
              );

              test('then S82 checks after it, over S81.', () {
                expect(after, [
                  'S82',
                  ['s79.txt', 's81.txt', 's82.txt'],
                ]);
              });

              test('then main holds S79, S81, then S82.', () {
                expect(landed, [
                  'feat: Add S79',
                  'feat: Add S81',
                  'feat: Add S82',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with no checkers listed, a part notes, of notes.txt, whose check waits at a gate of its own, passing once it says pass, main holding notes.txt, '
        'and its worktrees made by a git that holds its first look for the project\'s repository, once armed, till it\'s told to go, '
        'and S80 and S81, each replacing the line of notes.txt with its own, passed,',
        () {
          late String hold;
          late LandPool pool;

          setUpAll(() async {
            hold = await gatedFolder();
            final git = writeExecutable(
              '$hold/git',
              '#!/bin/sh\n'
                  'case " \$* " in\n'
                  '  *" rev-parse --path-format=absolute --git-common-dir "*)\n'
                  '    case "\$2" in\n'
                  '      */.ruddr/*) ;;\n'
                  '      *) if [ -e $hold/armed ] && [ ! -e $hold/held ]; then\n'
                  '           touch $hold/held; read go < $hold/gate\n'
                  '         fi;;\n'
                  '    esac;;\n'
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
      notes: { paths: [notes.txt], check: '${ownGateCheck(scripts, 'notes')}' }
''',
              committed: {'notes.txt': 'Main\'s line\n'},
              passed: {
                'S80': {'notes.txt': 'S80\'s line\n'},
                'S81': {'notes.txt': 'S81\'s line\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, S80\'s check passes, and S81\'s land, taken as S80 commits, reads main only once S80 landed,',
            () {
              late String landedAt;
              late List<String> findings;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await File('$hold/armed').create();
                await sayAt(s80, 'pass');
                await until(
                  () => File('$hold/held').existsSync(),
                  what: 'S81\'s land held before it reads main',
                );
                await pool.untilLanded('S80');
                landedAt = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                await say(hold, 'go');
                await pool.untilBack('S81');
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S81 findings',
                );
                await pool.world.units.lands;
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S81 went back as a land waiting on main would, never checked, its findings naming notes.txt and S80\'s commit, which changed it since its base.',
                () {
                  expect(
                    [findings.skip(1).toList(), checks],
                    [
                      [
                        'blocker: its patch doesn\'t apply on main at '
                            '${landedAt.substring(0, 7)}',
                        'a conflict in notes.txt',
                        'notes.txt changed since its base '
                            '${pool.before.substring(0, 7)} in '
                            '${landedAt.substring(0, 7)} (feat: Add S80)',
                      ],
                      1,
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a part notes, of notes.txt, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, main holding notes.txt, '
        'and S80 and S81, each replacing the line of notes.txt with its own, passed,',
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
      notes: { paths: [notes.txt], check: '${ownGateCheck(scripts, 'notes')}' }
    checkers:
      one: {}
      two: {}
''',
              committed: {'notes.txt': 'Main\'s line\n'},
              passed: {
                'S80': {'notes.txt': 'S80\'s line\n'},
                'S81': {'notes.txt': 'S81\'s line\n'},
              },
            );
          });

          group(
            'when you land S80, then S81, which waits for S80, unchecked, its patch not applying over S80\'s, you commit a notes.txt of your own on main, '
            'and S80\'s check fails,',
            () {
              late String yours;
              late List<String> findings;
              late int checks;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S81 waits in the queue, unchecked',
                    ),
                  ),
                  what: 'S81 waiting for S80, unchecked',
                );
                await File('${pool.repository}/notes.txt').writeAsString(
                  'Yours\n',
                );
                await pool.world.git(pool.repository, ['add', 'notes.txt']);
                await pool.world.git(pool.repository, [
                  'commit',
                  '-q',
                  '-m',
                  'Yours',
                ]);
                yours = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                await sayAt(s80, 'fail');
                await pool.untilBack('S81');
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S81 findings',
                );
                await pool.world.units.lands;
                checks = gatedChecks(pool.scripts).length;
              });

              test(
                'then S81 went back as a land waiting on main would, never checked, its findings naming notes.txt and your commit, which changed it since its base: it tried itself on main as it was taken again.',
                () {
                  expect(
                    [findings.skip(1).toList(), checks],
                    [
                      [
                        'blocker: its patch doesn\'t apply on main at '
                            '${yours.substring(0, 7)}',
                        'a conflict in notes.txt',
                        'notes.txt changed since its base '
                            '${pool.before.substring(0, 7)} in '
                            '${yours.substring(0, 7)} (Yours)',
                      ],
                      1,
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

/// Twelve numbered lines, `1` to `12`, one a line.
const _lines = '1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n';
