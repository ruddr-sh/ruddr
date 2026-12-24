import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/land_pulls.dart';

/// A land that waits and stops applying goes back at once (S443; SPEC §19,
/// The land queue): after each land commits, every land still waiting on
/// its branch tries its patches on the new tip, three-way as its own check
/// will apply them, and one that conflicts goes back to its member,
/// naming the files it conflicts in and the landed commits that changed
/// them since its base, and leaves the queue; one that applies stays, and
/// a land under way isn't tried. A unit back from the queue keeps its
/// place, its patch no longer applying or its check failed: its next land
/// goes after the land that was before it, or the nearest one still
/// waiting, or next if none is. lines.txt is twelve numbered lines, `1` to
/// `12`, one a line.
void main() {
  withServerpod(
    'A waiting land that stops applying',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its check waiting at a gate of its own each time, passing once it says pass, main holding lines.txt, '
        'and S80, changing line 6 of lines.txt to six, landing, its check waiting at its gate, '
        'and S84, writing s84.txt, S81 and S86, writing s81.txt and s86.txt, S82, changing line 6 of lines.txt to SIX, and S83, changing line 9 to nine, which merges with S80 three-way alone, queued behind it in that order, '
        'and all of them passed before main moved on to a commit of yours writing yours.txt,',
        () {
          late LandPool pool;
          late GatedCheck s80;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'app')}'
''',
              committed: {'lines.txt': _lines},
              passed: {
                'S80': {'lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n')},
                'S84': {'s84.txt': 'S84\n'},
                'S81': {'s81.txt': 'S81\n'},
                'S86': {'s86.txt': 'S86\n'},
                'S82': {'lines.txt': _lines.replaceFirst('\n6\n', '\nSIX\n')},
                'S83': {'lines.txt': _lines.replaceFirst('\n9\n', '\nnine\n')},
              },
            );
            await File('${pool.repository}/yours.txt').writeAsString('Yours\n');
            await pool.world.git(pool.repository, ['add', 'yours.txt']);
            await pool.world.git(pool.repository, [
              'commit',
              '-q',
              '-m',
              'Yours',
            ]);
            await pool.land('S80');
            s80 = (await untilGated(pool.scripts, 1)).single;
            for (final name in ['S84', 'S81', 'S86', 'S82', 'S83']) {
              await pool.land(name);
            }
          });

          group('when S80\'s check passes,', () {
            late String landed;
            late TeamUnit back;
            late List<String> findings;
            late List<(String, bool)> queue;

            setUpAll(() async {
              await sayAt(s80, 'pass');
              // S84's check takes the checker S80's pass freed (S456), as
              // S80 commits, and S82 is tried on its tip.
              await untilGated(pool.scripts, 2);
              await pool.untilBack('S82');
              await pool.untilPhase('S80', LandPhase.landed);
              landed = await pool.world.git(pool.repository, [
                'rev-parse',
                'main',
              ]);
              back = await pool.world.unitOf(pool.coordinator, 'S82');
              findings = await pool.world.lineIn(
                pool.implementer,
                'unit S82 findings',
              );
              queue = pool.queue();
            });

            test(
              'then S82 went back to server-implementer before its turn, its findings naming the file it conflicts in, lines.txt, and S80\'s commit, which changed it since S82\'s base.',
              () {
                expect(
                  [back.status, findings.skip(1).toList()],
                  [
                    UnitStatus.fixing,
                    [
                      'blocker: its patch doesn\'t apply on main at '
                          '${landed.substring(0, 7)}',
                      'a conflict in lines.txt',
                      'lines.txt changed since its base '
                          '${pool.before.substring(0, 7)} in '
                          '${landed.substring(0, 7)} (feat: Add S80)',
                    ],
                  ],
                );
              },
            );

            test(
              'then S82\'s land left the queue, and the others stayed in their order: S84 checking, then S81, S86, then S83, which applies three-way.',
              () {
                expect(queue, [
                  ('S84', true),
                  ('S81', false),
                  ('S86', false),
                  ('S83', false),
                ]);
              },
            );

            group(
              'and S82 passes its round 2, writing s82.txt, and you land it,',
              () {
                late String line;
                late List<(String, bool)> again;

                setUpAll(() async {
                  // Its reviewer rests from S80's ask to remove its trees.
                  await pool.world.watchWith(pool.reviewer, 'S80 landed as');
                  await pool.world.endTurn(pool.reviewer);
                  await pool.passedAgain('S82', {'s82.txt': 'S82\n'});
                  line = await pool.land('S82');
                  again = pool.queue();
                });

                test(
                  'then its land goes where its last one was: after S86, the nearest land before it still waiting, ahead of S83.',
                  () {
                    expect(
                      [line, again],
                      [
                        'S82 · queued to land on main, behind S84, S81 and S86',
                        [
                          ('S84', true),
                          ('S81', false),
                          ('S86', false),
                          ('S82', false),
                          ('S83', false),
                        ],
                      ],
                    );
                  },
                );
              },
            );
          });
        },
      );
      group(
        'Given a team whose project app lands on main, its check waiting at a gate of its own each time, passing once it says pass, main holding lines.txt, '
        'and S80, changing line 6 of lines.txt to six, landing, then S81, writing s81.txt, S82, changing line 6 of lines.txt to SIX, and S83, writing s83.txt, queued behind it in that order, '
        'and S82 back from the third place once S80 landed, then S85, writing s85.txt, queued behind S83, and S81, the land that was before S82, landed too, S83 checking,',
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
    check: '${ownGateCheck(scripts, 'app')}'
''',
              committed: {'lines.txt': _lines},
              passed: {
                'S80': {'lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n')},
                'S81': {'s81.txt': 'S81\n'},
                'S82': {'lines.txt': _lines.replaceFirst('\n6\n', '\nSIX\n')},
                'S83': {'s83.txt': 'S83\n'},
                'S85': {'s85.txt': 'S85\n'},
              },
            );
            await pool.land('S80');
            final s80 = (await untilGated(pool.scripts, 1)).single;
            for (final name in ['S81', 'S82', 'S83']) {
              await pool.land(name);
            }
            await sayAt(s80, 'pass');
            final s81 = (await untilGated(pool.scripts, 2)).last;
            // Its reviewer rests from each land's ask to remove its trees.
            await pool.world.watchWith(pool.reviewer, 'S80 landed as');
            await pool.world.endTurn(pool.reviewer);
            await pool.land('S85');
            await sayAt(s81, 'pass');
            await untilGated(pool.scripts, 3);
            await pool.world.watchWith(pool.reviewer, 'S81 landed as');
            await pool.world.endTurn(pool.reviewer);
            await pool.world.watchWith(pool.implementer, 'unit S82 findings');
          });

          group(
            'when S82 passes its round 2, writing s82.txt, and you land it,',
            () {
              late String line;
              late List<(String, bool)> queue;

              setUpAll(() async {
                await pool.passedAgain('S82', {'s82.txt': 'S82\n'});
                line = await pool.land('S82');
                queue = pool.queue();
              });

              test(
                'then its land goes next, none of the lands before it still waiting: after S83\'s check, ahead of S85.',
                () {
                  expect(
                    [line, queue],
                    [
                      'S82 · queued to land on main, behind S83',
                      [('S83', true), ('S82', false), ('S85', false)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check waiting at a gate of its own each time, passing once it says pass, '
        'and S80, writing s80.txt, landing, then S81 and S82, writing s81.txt and s82.txt, queued behind it in that order, '
        'and S80 back with its findings, its check failed, S81 checking,',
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
    check: '${ownGateCheck(scripts, 'app')}'
''',
              passed: {
                'S80': {'s80.txt': 'S80\n'},
                'S81': {'s81.txt': 'S81\n'},
                'S82': {'s82.txt': 'S82\n'},
              },
            );
            await pool.land('S80');
            final s80 = (await untilGated(pool.scripts, 1)).single;
            for (final name in ['S81', 'S82']) {
              await pool.land(name);
            }
            await sayAt(s80, 'fail');
            await untilGated(pool.scripts, 2);
            await pool.world.watchWith(pool.implementer, 'unit S80 findings');
          });

          group(
            'when S80 passes its round 2, writing s80.txt again, and you land it,',
            () {
              late String line;
              late List<(String, bool)> queue;

              setUpAll(() async {
                await pool.passedAgain('S80', {'s80.txt': 'S80\n'});
                line = await pool.land('S80');
                queue = pool.queue();
              });

              test(
                'then its land goes next, where its last one was: after S81\'s check, ahead of S82.',
                () {
                  expect(
                    [line, queue],
                    [
                      'S80 · queued to land on main, behind S81',
                      [('S81', true), ('S80', false), ('S82', false)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with checkers one and two, parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, an after-land script waiting at a gate of its own for S80, main holding lines.txt, '
        'and S80, writing server/s80.txt and changing line 6 of lines.txt to six, and S81, writing app/s81.txt and changing line 6 of lines.txt to SIX, both checking at once,',
        () {
          late LandPool pool;
          late GatedCheck s80;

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
''',
              committed: {'lines.txt': _lines},
              passed: {
                'S80': {
                  'server/s80.txt': 'S80\n',
                  'lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n'),
                },
                'S81': {
                  'app/s81.txt': 'S81\n',
                  'lines.txt': _lines.replaceFirst('\n6\n', '\nSIX\n'),
                },
              },
            );
            await pool.afterWaitsFor('S80');
            await pool.land('S80');
            s80 = (await untilGated(pool.scripts, 1)).single;
            await pool.land('S81');
            await untilGated(pool.scripts, 2);
          });

          group(
            'when S80\'s check passes, and its commit is on main, its after-land script waiting,',
            () {
              late UnitLand land;
              late TeamUnit unit;
              late List<(String, bool)> queue;

              setUpAll(() async {
                await sayAt(s80, 'pass');
                await untilGated(pool.afters, 1);
                land = await pool.landOf('S81');
                unit = await pool.world.unitOf(pool.coordinator, 'S81');
                queue = pool.queue();
              });

              test(
                'then S81\'s land, under way, was neither tried nor moved: still checking, after S80\'s, S81 still passed.',
                () {
                  expect(
                    [land.phase, unit.status, queue],
                    [
                      LandPhase.checking,
                      UnitStatus.passed,
                      [('S80', true), ('S81', true)],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check waiting at a gate of its own each time, passing once it says pass, main holding lines.txt, '
        'and S80, deleting lines.txt, landing, its check waiting at its gate, '
        'and S81, changing line 6 of lines.txt to six, passed and queued behind it,',
        () {
          late LandPool pool;
          late GatedCheck s80;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'app')}'
''',
              committed: {'lines.txt': _lines},
              passed: {
                'S81': {'lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n')},
              },
            );
            await pool.passedDeleting('S80', 'lines.txt');
            await pool.land('S80');
            s80 = (await untilGated(pool.scripts, 1)).single;
            await pool.land('S81');
          });

          group('when S80\'s check passes,', () {
            late String landed;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await sayAt(s80, 'pass');
              await pool.world.units.lands;
              landed = await pool.world.git(pool.repository, [
                'rev-parse',
                'main',
              ]);
              back = await pool.world.unitOf(pool.coordinator, 'S81');
              findings = await pool.world.lineIn(
                pool.implementer,
                'unit S81 findings',
              );
            });

            test(
              'then S81 went back to server-implementer, its findings naming lines.txt, which git no longer finds, and S80\'s commit, which deleted it since S81\'s base.',
              () {
                expect(
                  [back.status, findings.skip(1).toList()],
                  [
                    UnitStatus.fixing,
                    [
                      'blocker: its patch doesn\'t apply on main at '
                          '${landed.substring(0, 7)}',
                      'error: lines.txt: does not exist in index',
                      'lines.txt changed since its base '
                          '${pool.before.substring(0, 7)} in '
                          '${landed.substring(0, 7)} (feat: Add S80)',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its check waiting at a gate of its own each time, passing once it says pass, main holding lines.txt, '
        'and S80, deleting lines.txt, landing, its check waiting at its gate, '
        'and S81, renaming lines.txt to moved.txt, passed and queued behind it,',
        () {
          late LandPool pool;
          late GatedCheck s80;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'app')}'
''',
              committed: {'lines.txt': _lines},
              passed: const {},
            );
            await pool.passedDeleting('S80', 'lines.txt');
            await pool.passedRenaming('S81', 'lines.txt', 'moved.txt');
            await pool.land('S80');
            s80 = (await untilGated(pool.scripts, 1)).single;
            await pool.land('S81');
          });

          group('when S80\'s check passes,', () {
            late String landed;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await sayAt(s80, 'pass');
              await pool.world.units.lands;
              landed = await pool.world.git(pool.repository, [
                'rev-parse',
                'main',
              ]);
              back = await pool.world.unitOf(pool.coordinator, 'S81');
              findings = await pool.world.lineIn(
                pool.implementer,
                'unit S81 findings',
              );
            });

            test(
              'then S81 went back to server-implementer, its findings naming lines.txt, which git no longer finds, and S80\'s commit, which deleted the file S81 renames since S81\'s base.',
              () {
                expect(
                  [back.status, findings.skip(1).toList()],
                  [
                    UnitStatus.fixing,
                    [
                      'blocker: its patch doesn\'t apply on main at '
                          '${landed.substring(0, 7)}',
                      'error: lines.txt: does not exist in index',
                      'lines.txt changed since its base '
                          '${pool.before.substring(0, 7)} in '
                          '${landed.substring(0, 7)} (feat: Add S80)',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main from the repository\'s top, its check waiting at a gate of its own each time, passing once it says pass, main holding lines.txt, '
        'and S80, changing line 6 of lines.txt to six, landing, its check waiting at its gate, '
        'and a second team, its coordinator in the folder sub, with S81, changing line 6 of lines.txt to SIX, passed and queued behind it,',
        () {
          late LandPool pool;
          late Teammate sub;
          late GatedCheck s80;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'app')}'
''',
              committed: {'lines.txt': _lines},
              passed: {
                'S80': {'lines.txt': _lines.replaceFirst('\n6\n', '\nsix\n')},
              },
            );
            final folder = await Directory(
              '${pool.repository}/sub',
            ).create();
            sub = await pool.team(folder.path, {
              'S81': {'lines.txt': _lines.replaceFirst('\n6\n', '\nSIX\n')},
            });
            await pool.land('S80');
            s80 = (await untilGated(pool.scripts, 1)).single;
            await pool.world.units.land(sub.token, [
              'S81',
            ], message: 'feat: Add S81');
          });

          group('when S80\'s check passes,', () {
            late String landed;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await sayAt(s80, 'pass');
              await pool.world.units.lands;
              landed = await pool.world.git(pool.repository, [
                'rev-parse',
                'main',
              ]);
              back = await pool.world.unitOf(sub, 'S81');
              findings = (await pool.world.units.findingsOf(
                back,
              )).last.text!.split('\n');
            });

            test(
              'then S81 went back from the second team\'s queue, its findings naming lines.txt, outside its folder, and S80\'s commit, which changed it since S81\'s base.',
              () {
                expect(
                  [back.status, findings],
                  [
                    UnitStatus.fixing,
                    [
                      'blocker: its patch doesn\'t apply on main at '
                          '${landed.substring(0, 7)}',
                      'a conflict in lines.txt',
                      'lines.txt changed since its base '
                          '${pool.before.substring(0, 7)} in '
                          '${landed.substring(0, 7)} (feat: Add S80)',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main by pull request, with parts server, of server/, and app, of app/, its after-land script waiting at a gate for S80\'s land, '
        'and S80, writing server/s80.txt, and S81, writing app/s81.txt, each writing shared.txt, a file of no part, of its own, landed by their pull requests in that order, CI passing on both, '
        'and GitHub holding its answer to the next read of S81\'s checks,',
        () {
          late PullLands lands;
          late String held;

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
    parts:
      server: { paths: [server/], check: 'true' }
      app: { paths: [app/], check: 'true' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n', 'shared.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n', 'shared.txt': 'S81\n'},
              },
            );
            await lands.pool.afterWaitsFor('S80');
            await lands.land('S80');
            await lands.land('S81');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            await lands.gh.checksOn(await lands.headOf('unit/S81'), {
              'project': 'pass',
            });
            held = (await Directory(
              '${lands.pool.scripts}/checks',
            ).create()).path;
            await lands.gh.checksWaitFor(2, ownGateCheck(held, 'checks'));
          });

          group(
            'when a minute passes, S80 merging and its after-land script starting while S81\'s checks are read, and GitHub then answers,',
            () {
              late UnitStatus whileRead;
              late String merged;
              late UnitLand land;
              late TeamUnit back;
              late List<String> findings;

              setUpAll(() async {
                lands.aMinuteTicks();
                final checks = (await untilGated(held, 1)).single;
                final after = (await untilGated(lands.pool.afters, 1)).single;
                whileRead = (await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S81',
                )).status;
                await sayAt(checks, 'pass');
                await sayAt(after, 'pass');
                await lands.pool.world.units.lands;
                merged = await lands.pool.world.git(lands.pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                land = await lands.pool.landOf('S81');
                back = await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S81',
                );
                findings = await lands.pool.world.lineIn(
                  lands.pool.implementer,
                  'unit S81 findings',
                );
              });

              test(
                'then S81 was passed still while its checks were read, after S80 merged.',
                () {
                  expect(whileRead, UnitStatus.passed);
                },
              );

              test(
                'then S81 went back to server-implementer once they were read, its findings naming its pull request\'s worktree, shared.txt, and S80\'s merge, which wrote it since S81\'s base.',
                () {
                  expect(
                    [back.status, findings.skip(1).toList()],
                    [
                      UnitStatus.fixing,
                      [
                        'blocker: its patch doesn\'t apply on main at '
                            '${merged.substring(0, 7)} · its worktree '
                            '${land.worktree}',
                        'a conflict in shared.txt',
                        'shared.txt changed since its base '
                            '${lands.pool.before.substring(0, 7)} in '
                            '${merged.substring(0, 7)} (feat: Add S80)',
                      ],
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

/// lines.txt: twelve numbered lines, one a line.
const _lines = '1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n';
