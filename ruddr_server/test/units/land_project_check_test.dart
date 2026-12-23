import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/units.dart' show Units;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/land_pulls.dart';
import 'support/stand_in_hosts.dart';
import 'support/team_places.dart';

/// A land whose check holds no part's, in a project that lists its
/// checkers and whose parts check, takes no checker (S489; L420's map):
/// its project's check runs in its commit, on its branch's tip then, in
/// the worktree it commits in, as a land of docs alone does from its first
/// check, and one sent back with that check alone, a commit of no part
/// landed under it, or a land it was checked over gone. One that checks a
/// part again waits for a checker, as does any land of a project with no
/// parts, whose project's check is its whole check; one whose check fails
/// in its commit goes back to its member. A project whose parts check
/// none keeps its checkers (land_pool_test), and one that lists no
/// checkers its queue's order (S311; land_alone_test), as the
/// coordinator's answer to S489's second question has it. A team that
/// names a check of its own has its whole check there, so a checker takes
/// each of its lands' checks, its first, and its check again once its
/// branch moved under it or a land it was checked over left, whatever its
/// patches touch; a team with no check of its own checks in its commit as
/// the project's lands do (S582). The check in a commit's turn starts at
/// once under its guard, `GUARD_WAIT` 0, where a checker's waits for room
/// (S582, the coordinator's second rule).
void main() {
  withServerpod(
    'A land checked in its commit',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that notes each tree it checks, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, and S81 and S82, writing app/s81.txt and app/s82.txt, passed,',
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
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'app/s82.txt': 'S82\n'},
              },
            );
            await pool.afterWaitsFor('S79');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, you land S80 and S81, both checking at once, you commit a docs.md of your own through the queue, you land S82, which waits, S80\'s check passes, freeing its checker to S82, '
            'and S79\'s script ends,',
            () {
              late List<(String, bool)> checking;
              late List<NotedCheck> s80;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 3);
                await File(
                  '${pool.repository}/docs.md',
                ).writeAsString('The queue\n');
                await pool.world.git(pool.repository, ['add', 'docs.md']);
                await pool.world.units.commit(
                  pool.coordinator.token,
                  message: 'docs: Note the queue',
                );
                await pool.land('S82');
                await sayAt(await pool.checkOf('S80', first), 'pass');
                final checks = await untilGated(pool.scripts, 4);
                await pool.untilPhase('S80', LandPhase.committing);
                await sayAt(script, 'pass');
                await pool.untilLanded('S80');
                checking = await _checksOf({'S81', 'S82'}, pool, checks);
                s80 = [
                  for (final noted in notedChecks(pool.scripts))
                    if (noted.staged.contains('server/s80.txt')) noted,
                ];
                landed = await pool.landed();
              });

              test(
                'then S80 landed while S81\'s and S82\'s checks still waited at their gates, holding both checkers.',
                () {
                  expect(checking, [('S81', true), ('S82', true)]);
                },
              );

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

      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that notes each tree it checks, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt, and S81 and S82, writing app/s81.txt and app/s82.txt, passed,',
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
    check: '${notingCheck(scripts)}'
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
                'S82': {'app/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80 and S81, both checking at once, you commit a server/yours.txt of your own on main, in S80\'s part, you land S82, which waits, '
            'and S80\'s check passes, freeing its checker to S82,',
            () {
              late List<Object?> s80;
              late List<(String, bool)> checking;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await pool.commitOwn('server/yours.txt', 'Yours');
                await pool.land('S82');
                await sayAt(await pool.checkOf('S80', first), 'pass');
                final checks = await untilGated(pool.scripts, 3);
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S80 checks its project\'s check and server '
                      'again',
                    ),
                  ),
                  what: 'S80 sent back to check server again',
                );
                s80 = [
                  (await pool.landOf('S80')).phase,
                  pool.hasLanded('S80'),
                ];
                checking = await _checksOf({'S81', 'S82'}, pool, checks);
              });

              test(
                'then S80 waits in the queue for a checker, unlanded, to check its project\'s check and server again, while S81\'s and S82\'s checks hold both checkers.',
                () {
                  expect(
                    [s80, checking],
                    [
                      [LandPhase.queued, false],
                      [('S81', true), ('S82', true)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that fails once its tree holds docs/broken.md, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt, and S81, writing app/s81.txt, passed,',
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
    check: '[ ! -e docs/broken.md ]'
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
            'when you land S80 and S81, both checking at once, you commit a docs/broken.md of your own on main, '
            'and S80\'s check passes,',
            () {
              late List<String> findings;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await pool.commitOwn('docs/broken.md', 'Broken');
                await sayAt(await pool.checkOf('S80', first), 'pass');
                await pool.untilBack('S80');
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S80 findings',
                );
                landed = await pool.landed();
              });

              test(
                'then S80 went back to its member with a blocker: its project\'s check failed, on main.',
                () {
                  expect(
                    findings[1],
                    startsWith(
                      'blocker: the project\'s check failed with exit 1 on main at ',
                    ),
                  );
                },
              );

              test('then main holds your commit alone.', () {
                expect(landed, ['Broken']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that notes each tree it checks, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, writing server/s80.txt, S81, writing app/s81.txt, and S83, writing docs/s83.md, of no part, passed,',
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
    check: '${notingCheck(scripts)}'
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
                'S83': {'docs/s83.md': 'S83\n'},
              },
            );
          });

          group('when you land S80 and S81, both checking at once, then S83,', () {
            late String before;
            late List<(String, bool)> checking;
            late List<NotedCheck> s83;
            late List<String> landed;

            setUpAll(() async {
              before = await pool.world.git(pool.repository, [
                'log',
                '-1',
                '--format=%s',
                'main',
              ]);
              await pool.land('S80');
              await pool.land('S81');
              final checks = await untilGated(pool.scripts, 2);
              await pool.land('S83');
              await pool.untilLanded('S83');
              checking = await _checksOf({'S80', 'S81'}, pool, checks);
              s83 = [
                for (final noted in notedChecks(pool.scripts))
                  if (noted.staged.contains('docs/s83.md')) noted,
              ];
              landed = await pool.landed();
            });

            test(
              'then S83 landed while S80\'s and S81\'s checks still waited at their gates, holding both checkers.',
              () {
                expect(checking, [('S80', true), ('S81', true)]);
              },
            );

            test(
              'then its project\'s check ran once, in its commit, on main as it was.',
              () {
                expect(s83, [
                  (head: before, staged: 'docs/s83.md'),
                ]);
              },
            );

            test('then main holds S83 alone.', () {
              expect(landed, ['feat: Add S83']);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two and no parts, its project\'s check waiting at a gate of its own, passing once it says pass, '
        'and S80, S81 and S82, writing notes/s80.txt, notes/s81.txt and notes/s82.txt, passed,',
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
    check: '${ownGateCheck(scripts, 'notes')}'
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'notes/s80.txt': 'S80\n'},
                'S81': {'notes/s81.txt': 'S81\n'},
                'S82': {'notes/s82.txt': 'S82\n'},
              },
            );
          });

          group(
            'when you land S80 and S81, both checking at once, you commit a notes/yours.txt of your own on main, you land S82, which waits, '
            'and S80\'s check passes, freeing its checker to S82,',
            () {
              late List<Object?> s80;
              late List<(String, bool)> checking;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final first = await untilGated(pool.scripts, 2);
                await pool.commitOwn('notes/yours.txt', 'Yours');
                await pool.land('S82');
                await sayAt(await pool.checkOf('S80', first), 'pass');
                final checks = await untilGated(pool.scripts, 3);
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S80 checks its project\'s check again',
                    ),
                  ),
                  what: 'S80 sent back to check its project\'s check again',
                );
                s80 = [
                  (await pool.landOf('S80')).phase,
                  pool.hasLanded('S80'),
                ];
                checking = await _checksOf({'S81', 'S82'}, pool, checks);
              });

              test(
                'then S80 waits in the queue for a checker, unlanded, to check its project\'s check again, while S81\'s and S82\'s checks hold both checkers.',
                () {
                  expect(
                    [s80, checking],
                    [
                      [LandPhase.queued, false],
                      [('S81', true), ('S82', true)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that notes each tree it checks, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and S79, writing server/s79.txt, S80, writing docs/s80.md, of no part, and S81, writing app/s81.txt, passed,',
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
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'docs/s80.md': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await pool.afterWaitsFor('S79');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, you land S80, waiting to commit, then S81, whose check passes over it, '
            'and you drop S80, and S79\'s script ends,',
            () {
              late List<String> over;
              late int gated;
              late List<NotedCheck> s81;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                await pool.land('S80');
                await pool.untilPhase('S80', LandPhase.committing);
                await pool.land('S81');
                final check = (await untilGated(pool.scripts, 2)).last;
                over = (await worktreeOf(check)).committed;
                await sayAt(check, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await pool.world.units.drop(pool.coordinator.token, 'S80');
                await sayAt(script, 'pass');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S81 checks what changed under it in its '
                      'commit',
                    ),
                  ),
                  what: 'S81 kept to commit without S80',
                );
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                gated = gatedChecks(pool.scripts).length;
                s81 = [
                  for (final noted in notedChecks(pool.scripts))
                    if (noted.staged.contains('app/s81.txt')) noted,
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 was checked over S80, its docs/s80.md committed under S81\'s own.',
                () {
                  expect(over, ['docs/s80.md']);
                },
              );

              test(
                'then S81 checked no part again: no check came to a gate after its own.',
                () {
                  expect(gated, 2);
                },
              );

              test(
                'then its project\'s check ran again in its commit, on main after S79, without S80\'s docs/s80.md.',
                () {
                  expect(
                    [s81.length, s81.last],
                    [
                      2,
                      (head: 'feat: Add S79', staged: 'app/s81.txt'),
                    ],
                  );
                },
              );

              test('then main holds S79, then S81.', () {
                expect(landed, ['feat: Add S79', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a part app, of app/, whose check passes, and a project\'s check that fails once its tree holds both docs/s80.md and app/s81.txt, else, once it holds docs/s80.md, waiting at a gate of its own, passing once it says pass, '
        'and S80, writing docs/s80.md, of no part, and S81, writing app/s81.txt, passed,',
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
    check: 'if [ -e docs/s80.md ]; then if [ -e app/s81.txt ]; then exit 5; fi; ${ownGateCheck(scripts, 'docs')}; fi'
    parts:
      app: { paths: [app/], check: 'test -e app/s81.txt' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S80': {'docs/s80.md': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
          });

          group(
            'when you land S80, its check waiting at its gate in its commit, then S81, whose check fails over S80, '
            'and S80\'s check then fails,',
            () {
              late List<String> waited;
              late bool s80Back;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final docs = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith('the check of S81 failed over'),
                  ),
                  what: 'S81\'s check failed over S80',
                );
                await sayAt(docs, 'fail');
                await pool.untilBack('S80');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                waited = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('the check of S81 failed over')) line,
                ];
                s80Back = pool.wentBack('S80');
                landed = await pool.landed();
              });

              test(
                'then S81\'s failure waited for S80, whose check hadn\'t passed yet.',
                () {
                  expect(waited, [
                    'the check of S81 failed over S80, whose checks haven\'t '
                        'passed yet: its failure waits for them',
                  ]);
                },
              );

              test('then S80 went back to its member.', () {
                expect(s80Back, isTrue);
              });

              test('then main holds S81 alone, checked again without S80.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushing it, with checkers one and two, a project\'s check that passes, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, app\'s failing at once when its tree holds app/changed.txt, and an after-land script waiting at a gate of its own for S79, '
        'and S79, writing server/s79.txt, S80, writing docs/s80.md, of no part, S81, writing app/s81.txt, and S82, writing app/changed.txt, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    push: [main]
    after: bash $scripts/after.sh
    check: 'echo project'
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: 'if [ -e app/changed.txt ]; then exit 9; fi; ${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'docs/s80.md': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'app/changed.txt': 'S82\n'},
              },
            );
            await lands.pool.afterWaitsFor('S79');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, you land S80, waiting to commit, then S81, its check over S80, you land S82 by pull request, whose CI passes, S81\'s check passes, '
            'and you drop S80, and S79\'s script ends,',
            () {
              late List<String> findings;
              late List<String> landed;

              setUpAll(() async {
                final pool = lands.pool;
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                await pool.land('S80');
                await pool.untilPhase('S80', LandPhase.committing);
                await pool.land('S81');
                final app = (await untilGated(pool.scripts, 2)).last;
                await pool.world.units.land(
                  pool.coordinator.token,
                  ['S82'],
                  message: 'feat: Add S82',
                  pr: true,
                );
                await until(
                  () => lands.timers.running.contains(Units.pullReadEvery),
                  what: 'S82\'s pull request read in a minute',
                );
                await lands.gh.checksOn(await lands.headOf('unit/S82'), {
                  'project': 'pass',
                  'app': 'pass',
                  'checks': 'pass',
                });
                lands.aMinuteTicks();
                await pool.untilPhase('S82', LandPhase.committing);
                await sayAt(app, 'pass');
                await pool.untilPhase('S81', LandPhase.committing);
                await pool.world.units.drop(pool.coordinator.token, 'S80');
                await sayAt(script, 'pass');
                await pool.untilLanded('S82');
                await pool.untilBack('S81');
                await pool.world.units.lands;
                findings = await pool.world.lineIn(
                  pool.implementer,
                  'unit S81 findings',
                );
                landed = await pool.landed();
              });

              test(
                'then S81 went back to its member: its app check, run again over S82\'s app/changed.txt, failed.',
                () {
                  expect(
                    findings[1],
                    startsWith(
                      'blocker: the app part\'s check failed with exit 9',
                    ),
                  );
                },
              );

              test('then main holds S79, then S82.', () {
                expect(landed, ['feat: Add S79', 'feat: Add S82']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that notes each tree it checks, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and another coordinator, Cloud, named in app\'s teams, landing on cloud in the worktree app-cloud, with a check of its own waiting at a gate of its own, passing once it says pass, '
        'and Cloud\'s C80, writing docs/c80.md, of no part, and S81, writing app/s81.txt, passed,',
        () {
          late LandPool pool;
          late Teammate cloud;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${notingCheck(scripts)}'
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
    teams:
      Cloud: { branch: cloud, worktree: app-cloud, check: '${ownGateCheck(scripts, 'docs')}' }
''',
              passed: {
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await worktreeWith(
              pool.world,
              pool.repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            cloud = await pool.team(pool.repository, {
              'C80': {'docs/c80.md': 'C80\n'},
            }, named: 'Cloud');
          });

          group(
            'when Cloud lands C80, its check waiting at its gate, you land S81, its check waiting at its gate, you commit a docs.md of your own through the queue, '
            'and S81\'s check passes,',
            () {
              late String before;
              late List<Object?> c80;
              late List<bool> held;
              late List<NotedCheck> docs;
              late List<String> landed;

              setUpAll(() async {
                before = await pool.world.git(pool.repository, [
                  'log',
                  '-1',
                  '--format=%s',
                  'main',
                ]);
                await pool.world.units.land(cloud.token, [
                  'C80',
                ], message: 'feat: Add C80');
                final c80Check = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final s81Check = (await untilGated(pool.scripts, 2)).last;
                await File(
                  '${pool.repository}/docs.md',
                ).writeAsString('The queue\n');
                await pool.world.git(pool.repository, ['add', 'docs.md']);
                await pool.world.units.commit(
                  pool.coordinator.token,
                  message: 'docs: Note the queue',
                );
                await until(
                  () async => (await pool.landed()).isNotEmpty,
                  what: 'your commit landed',
                );
                held = [await checkRuns(c80Check), await checkRuns(s81Check)];
                await sayAt(s81Check, 'pass');
                await pool.untilLanded('S81');
                final land = await pool.landOf('C80', of: cloud);
                c80 = [land.phase, land.checker, await checkRuns(c80Check)];
                docs = [
                  for (final noted in notedChecks(pool.scripts))
                    if (noted.staged == 'docs.md') noted,
                ];
                landed = await pool.landed();
              });

              test(
                'then C80\'s check runs on checker one, still at its gate once S81 landed (S582).',
                () {
                  expect(c80, [LandPhase.checking, 'one', isTrue]);
                },
              );

              test(
                'then your commit landed while C80\'s and S81\'s checks held both checkers, its project\'s check run once, in its commit, on main as it was.',
                () {
                  expect(
                    [held, docs],
                    [
                      [true, true],
                      [(head: before, staged: 'docs.md')],
                    ],
                  );
                },
              );

              test('then main holds your commit, then S81.', () {
                expect(landed, ['docs: Note the queue', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and another coordinator, Cloud, named in app\'s teams, landing on cloud in the worktree app-cloud, with a check of its own waiting at a gate of its own, passing once it says pass, '
        'and S79, writing server/s79.txt, and Cloud\'s C80, writing docs/c80.md, of no part, passed,',
        () {
          late LandPool pool;
          late Teammate cloud;
          late String tree;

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
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
    teams:
      Cloud: { branch: cloud, worktree: app-cloud, check: '${ownGateCheck(scripts, 'docs')}' }
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
              },
            );
            await pool.afterWaitsFor('S79');
            tree = await worktreeWith(
              pool.world,
              pool.repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            cloud = await pool.team(pool.repository, {
              'C80': {'docs/c80.md': 'C80\n'},
            }, named: 'Cloud');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, Cloud lands C80, whose check passes, waiting to commit, you commit a yours.txt of your own on cloud in app-cloud, S79\'s script ends, '
            'and C80\'s check, run again, passes,',
            () {
              late List<Object?> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                await pool.world.units.land(cloud.token, [
                  'C80',
                ], message: 'feat: Add C80');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.untilPhase('C80', LandPhase.committing, of: cloud);
                await File('$tree/yours.txt').writeAsString('Yours\n');
                await pool.world.git(tree, ['add', 'yours.txt']);
                await pool.world.git(tree, ['commit', '-q', '-m', 'Yours']);
                await sayAt(script, 'pass');
                final check = (await untilGated(pool.scripts, 3)).last;
                final land = await pool.landOf('C80', of: cloud);
                again = [check.name, land.phase, land.checker];
                await sayAt(check, 'pass');
                await pool.untilLanded('C80', of: cloud);
                landed = await pool.landed(branch: 'cloud');
              });

              test(
                'then C80\'s check ran again on checker one, its land checking there, never in its commit (S582).',
                () {
                  expect(again, ['docs', LandPhase.checking, 'one']);
                },
              );

              test('then cloud holds its start, your commit, then C80.', () {
                expect(landed, [
                  'feat: Start the cloud',
                  'Yours',
                  'feat: Add C80',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and another coordinator, Cloud, named in app\'s teams, landing on cloud in the worktree app-cloud, with a check of its own waiting at a gate of its own, passing once it says pass, '
        'and S79, writing server/s79.txt, and Cloud\'s C80 and C81, writing docs/c80.md and docs/c81.md, of no part, passed,',
        () {
          late LandPool pool;
          late Teammate cloud;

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
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
    teams:
      Cloud: { branch: cloud, worktree: app-cloud, check: '${ownGateCheck(scripts, 'docs')}' }
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
              },
            );
            await pool.afterWaitsFor('S79');
            await worktreeWith(
              pool.world,
              pool.repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            cloud = await pool.team(pool.repository, {
              'C80': {'docs/c80.md': 'C80\n'},
              'C81': {'docs/c81.md': 'C81\n'},
            }, named: 'Cloud');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, Cloud lands C80, whose check passes, waiting to commit, then C81, whose check passes over it, waiting to commit, Cloud drops C80, S79\'s script ends, '
            'and C81\'s check, run again, passes,',
            () {
              late List<String> over;
              late List<Object?> again;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final script = (await untilGated(pool.afters, 1)).single;
                await pool.world.units.land(cloud.token, [
                  'C80',
                ], message: 'feat: Add C80');
                await sayAt((await untilGated(pool.scripts, 2)).last, 'pass');
                await pool.untilPhase('C80', LandPhase.committing, of: cloud);
                await pool.world.units.land(cloud.token, [
                  'C81',
                ], message: 'feat: Add C81');
                final first = (await untilGated(pool.scripts, 3)).last;
                over = first.files;
                await sayAt(first, 'pass');
                await pool.untilPhase('C81', LandPhase.committing, of: cloud);
                await pool.world.units.drop(cloud.token, 'C80');
                await sayAt(script, 'pass');
                final check = (await untilGated(pool.scripts, 4)).last;
                final land = await pool.landOf('C81', of: cloud);
                again = [check.files, land.phase, land.checker];
                await sayAt(check, 'pass');
                await pool.untilLanded('C81', of: cloud);
                landed = await pool.landed(branch: 'cloud');
              });

              test(
                'then C81 was first checked over C80, C80\'s docs/c80.md beside its own.',
                () {
                  expect(over, ['c80.md', 'c81.md']);
                },
              );

              test(
                'then C81\'s check ran again on a checker, without C80\'s docs/c80.md, never in its commit (S582).',
                () {
                  expect(again, [
                    ['c81.md'],
                    LandPhase.checking,
                    isNotNull,
                  ]);
                },
              );

              test('then cloud holds its start, then C81.', () {
                expect(landed, ['feat: Start the cloud', 'feat: Add C81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, a project\'s check that notes each tree it checks, and parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and another coordinator, Cloud, named in app\'s teams, landing on cloud in the worktree app-cloud, with no check of its own, '
        'and S80, writing server/s80.txt, S81, writing app/s81.txt, and Cloud\'s C82, writing docs/c82.md, of no part, passed,',
        () {
          late LandPool pool;
          late Teammate cloud;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${notingCheck(scripts)}'
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      two: {}
    teams:
      Cloud: { branch: cloud, worktree: app-cloud }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await worktreeWith(
              pool.world,
              pool.repository,
              name: 'app-cloud',
              branch: 'cloud',
              message: 'feat: Start the cloud',
              notes: 'first\ncloud\n',
            );
            cloud = await pool.team(pool.repository, {
              'C82': {'docs/c82.md': 'C82\n'},
            }, named: 'Cloud');
          });

          group(
            'when you land S80 and S81, both checking at once, then Cloud lands C82,',
            () {
              late List<bool> checking;
              late List<NotedCheck> c82;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await pool.land('S81');
                final checks = await untilGated(pool.scripts, 2);
                await pool.world.units.land(cloud.token, [
                  'C82',
                ], message: 'feat: Add C82');
                await pool.untilLanded('C82', of: cloud);
                checking = [for (final check in checks) await checkRuns(check)];
                c82 = [
                  for (final noted in notedChecks(pool.scripts))
                    if (noted.staged == 'docs/c82.md') noted,
                ];
                landed = await pool.landed(branch: 'cloud');
              });

              test(
                'then C82 landed while S80\'s and S81\'s checks still waited at their gates, holding both checkers.',
                () {
                  expect(checking, [true, true]);
                },
              );

              test(
                'then the project\'s check ran once, in its commit, on cloud as it was.',
                () {
                  expect(c82, [
                    (head: 'feat: Start the cloud', staged: 'docs/c82.md'),
                  ]);
                },
              );

              test('then cloud holds its start, then C82.', () {
                expect(landed, ['feat: Start the cloud', 'feat: Add C82']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main under a guard with no room for any run, which starts a run given GUARD_WAIT 0 at once, with checker one, a project\'s check that notes each tree it checks, and a part server, of server/, checked by `true`, '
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
    check: '${notingCheck(scripts)}'
    parts:
      server: { paths: [server/], check: 'true' }
    checkers:
      one: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeRoomlessGuard(pool.scripts);
          });

          group(
            'when you land S80, its check waiting for room on checker one, and you commit a docs.md of your own through the queue,',
            () {
              late String before;
              late List<Object?> s80;
              late List<NotedCheck> docs;
              late List<String> landed;

              setUpAll(() async {
                before = await pool.world.git(pool.repository, [
                  'log',
                  '-1',
                  '--format=%s',
                  'main',
                ]);
                await pool.land('S80');
                final room = (await untilGated(pool.scripts, 1)).single;
                await File(
                  '${pool.repository}/docs.md',
                ).writeAsString('The queue\n');
                await pool.world.git(pool.repository, ['add', 'docs.md']);
                await pool.world.units.commit(
                  pool.coordinator.token,
                  message: 'docs: Note the queue',
                );
                await until(
                  () async => (await pool.landed()).isNotEmpty,
                  what: 'your commit landed',
                );
                final land = await pool.landOf('S80');
                s80 = [
                  await pool.unitOf(room),
                  room.name,
                  land.phase,
                  land.checker,
                  await checkRuns(room),
                ];
                docs = [
                  for (final noted in notedChecks(pool.scripts))
                    if (noted.staged == 'docs.md') noted,
                ];
                landed = await pool.landed();
              });

              test(
                'then your commit\'s check started at once, in its commit, on main as it was (S582).',
                () {
                  expect(docs, [(head: before, staged: 'docs.md')]);
                },
              );

              test('then main holds your commit.', () {
                expect(landed, ['docs: Note the queue']);
              });

              test(
                'then S80\'s check still waits for room on checker one.',
                () {
                  expect(s80, [
                    'S80',
                    'room',
                    LandPhase.checking,
                    'one',
                    isTrue,
                  ]);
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

/// Each of [checks] of the units [names], by its unit, and whether it
/// still runs at its gate, in its units' order (mechanics only).
Future<List<(String, bool)>> _checksOf(
  Set<String> names,
  LandPool pool,
  List<GatedCheck> checks,
) async {
  final named = <(String, bool)>[];
  for (final check in checks) {
    final unit = await pool.unitOf(check);
    if (names.contains(unit)) named.add((unit, await checkRuns(check)));
  }
  return named..sort((a, b) => a.$1.compareTo(b.$1));
}
