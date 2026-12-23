import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/migration_remake.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/land_pulls.dart';
import 'support/stand_in_gh.dart';
import 'support/stand_in_hosts.dart';
import 'support/unit_world.dart' show briefOf;

/// A unit whose migration a sibling's land made stale (S496): its patch's
/// one conflict is its Serverpod server package's migration registry, as
/// each adds its line at the end, so its migration, the generator's output,
/// is made again over the tree it applies to by the project's own
/// `serverpod_cli`. Its hand-in makes it again to know it applies, keeping
/// nothing; its review worktree and its land make it again over theirs;
/// the queue's tries on a new tip only sort it, never running the
/// generator. Its land keeps the patch it made, its migration and the one
/// it follows on its entry, the sha256 its pass named kept, so its check,
/// here or on another machine, and its commit take the same tree. One
/// whose migration holds SQL a person wrote goes back, saying so; one that
/// conflicts anywhere else goes back as before.
void main() {
  withServerpod(
    'A migration made again',
    (sessionBuilder, _) {
      // Where the patches' migrations are made again, shared by the
      // scenarios so the project's packages stay built between them.
      late MigrationRemakes remakes;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('remakes.');
        addTearDown(() => folder.delete(recursive: true));
        remakes = MigrationRemakes(root: folder.path);
      });

      group(
        'Given harbor, a Serverpod project whose tables dock and buoy each have a name, at its first migration,',
        () {
          late Harbor harbor;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
            });
          });

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80, adding dock\'s berth with its migration, landed, and S81\'s patch, adding buoy\'s depth with its migration, made before S80 landed,',
            () {
              late LandPool pool;
              late String patch;
              late String first;
              late String s80;
              late String s81;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                first = _migrationsIn(harbor.committed).single;
                s80 = _migrationsIn(berth).single;
                s81 = _migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S80': berth},
                );
                patch = await pool.world.patchWriting(pool.coordinator, depth);
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                // Each rests from S80's ask to remove its trees.
                for (final member in [pool.implementer, pool.reviewer]) {
                  await pool.world.watchWith(member, 'S80 landed as');
                  await pool.world.endTurn(member);
                }
                await pool.world.units.add(
                  pool.coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S81', 'Reviewed'),
                );
                await pool.world.watchWith(
                  pool.implementer,
                  'unit S81 is yours',
                );
              });

              group(
                'when S81 is handed in with that patch, and its review is handed on,',
                () {
                  late String handed;
                  late List<String> line;
                  late List<String> reviewed;
                  late String made;

                  setUpAll(() async {
                    handed = await pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    );
                    await pool.world.endTurn(pool.implementer);
                    line = await pool.world.lineIn(
                      pool.reviewer,
                      'unit S81 to review, round 1',
                    );
                    final review = await pool.world.units.worktrees.pathOf(
                      pool.repository,
                      'S81',
                    );
                    reviewed = _registryIn(
                      await File(
                        '$review/harbor_server/migrations/'
                        'migration_registry.txt',
                      ).readAsString(),
                    );
                    made = reviewed.last;
                  });

                  test('then its hand-in goes to server-reviewer.', () {
                    expect(
                      handed.split(' · ').take(2).toList(),
                      ['S81', 'to server-reviewer, round 1'],
                    );
                  });

                  test(
                    'then its reviewer is told its migration was made again, after S80\'s.',
                    () {
                      expect(line, [
                        'unit S81 to review, round 1, from server-implementer '
                            '· its migration made again as $made, after $s80 '
                            '· ruddr unit next',
                      ]);
                    },
                  );

                  test(
                    'then its review worktree holds harbor\'s first migration, S80\'s, and the one made again after it, S81\'s own gone.',
                    () {
                      expect(
                        [reviewed, reviewed.contains(s81)],
                        [
                          [first, s80, made],
                          false,
                        ],
                      );
                    },
                  );

                  group('and S81 passes, and you land it,', () {
                    late List<String> landed;
                    late String definition;
                    late Map<String, String> files;
                    late String shown;
                    late LandEntry entry;
                    late TeamUnit unit;

                    setUpAll(() async {
                      await pool.world.units.pass(pool.reviewer.token, 'S81');
                      await pool.world.endTurn(pool.reviewer);
                      await pool.land('S81');
                      await pool.untilLanded('S81');
                      await pool.world.units.lands;
                      files = await _harborOnMain(pool);
                      landed = _registryIn(
                        files['harbor_server/migrations/'
                            'migration_registry.txt']!,
                      );
                      definition =
                          files['harbor_server/migrations/${landed.last}/'
                              'definition.json']!;
                      shown = await pool.world.units.show(
                        pool.coordinator.token,
                        'S81',
                      );
                      entry = (await pool.landOf('S81')).entries!.single;
                      unit = await pool.world.unitOf(pool.coordinator, 'S81');
                    });

                    test(
                      'then main\'s registry lists harbor\'s first migration, S80\'s, and one made again after S80\'s, not S81\'s own.',
                      () {
                        expect(
                          [
                            landed.take(2).toList(),
                            landed.length,
                            landed.contains(s81),
                          ],
                          [
                            [first, s80],
                            3,
                            false,
                          ],
                        );
                      },
                    );

                    test(
                      'then main\'s last migration holds both columns, dock\'s berth and buoy\'s depth.',
                      () {
                        expect(
                          [
                            _columnsOf(definition, 'dock'),
                            _columnsOf(definition, 'buoy'),
                          ],
                          [
                            ['id', 'name', 'berth'],
                            ['id', 'name', 'depth'],
                          ],
                        );
                      },
                    );

                    test(
                      'then S81 shows its migration made again after S80\'s, and the patch its land applied, its pass\'s sha256 kept on its entry.',
                      () {
                        expect(
                          [
                            [
                              for (final line in shown.split('\n'))
                                if (line.startsWith('its migration')) line,
                            ],
                            entry.sha,
                          ],
                          [
                            [
                              'its migration made again as ${landed.last}, '
                                  'after $s80 · its land applies '
                                  '${entry.remade?.patch} · sha256 '
                                  '${entry.remade?.sha}',
                            ],
                            unit.patchSha,
                          ],
                        );
                      },
                    );

                    group('and harbor checks main for another migration,', () {
                      late String? nextMigration;

                      setUpAll(() async {
                        nextMigration = await harbor.madeOver(files);
                      });

                      test('then Serverpod finds no schema changes.', () {
                        expect(nextMigration, isNull);
                      });
                    });
                  });
                },
              );
            },
          );

          group(
            'and a team whose project app lands on main, its one checker mac, on host mac-host, checking in its folder checker there, its check waiting at a gate of its own, main holding harbor, '
            'and S80, adding dock\'s berth, and S81, adding buoy\'s depth, each with its migration over harbor\'s first, passed, '
            'and S80 landing, its check waiting at its gate on mac, and S81 queued behind it,',
            () {
              late LandPool pool;
              late GatedCheck checking;
              late String s80;
              late String s81;

              setUpAll(() async {
                final hosts = await StandInHosts.make();
                final home = await hosts.host(
                  'mac-host',
                  load: '0.40',
                  free: 6000,
                );
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                s80 = _migrationsIn(berth).single;
                s81 = _migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  landSsh: hosts.ssh,
                  projects: (scripts) =>
                      '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'harbor_server/migrations')}'
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
                  committed: harbor.committed,
                  passed: {'S80': berth, 'S81': depth},
                );
                await writeStandInGuard(pool.scripts);
                await pool.land('S80');
                checking = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
              });

              group('when S80\'s check passes,', () {
                late List<(String, bool)> queue;
                late GatedCheck check;
                late String made;
                late String checkedTree;

                setUpAll(() async {
                  await sayAt(checking, 'pass');
                  // S81's check takes the checker S80's pass freed (S456),
                  // as S80 commits, and S80's land leaves the queue once
                  // it ended.
                  check = (await untilGated(pool.scripts, 2)).last;
                  checkedTree = await pool.world.git(check.worktree, [
                    'write-tree',
                  ]);
                  await pool.untilPhase('S80', LandPhase.landed);
                  queue = pool.queue();
                  made = (await pool.landOf(
                    'S81',
                  )).entries!.single.remade!.migration!;
                });

                test(
                  'then S81 stays queued on main\'s new tip, its check under way.',
                  () {
                    expect(queue, [('S81', true)]);
                  },
                );

                test(
                  'then S81\'s check on mac has harbor\'s migrations with its own made again after S80\'s, not as its patch wrote it.',
                  () {
                    expect(
                      [
                        check.worktree.endsWith('/checker'),
                        check.files.length,
                        check.files.contains(s80),
                        check.files.contains(made),
                        check.files.contains(s81),
                      ],
                      [true, 4, true, true, false],
                    );
                  },
                );

                group('and S81\'s check passes,', () {
                  late List<String> landed;
                  late String landedTree;

                  setUpAll(() async {
                    await sayAt(check, 'pass');
                    await pool.untilLanded('S81');
                    await pool.world.units.lands;
                    landedTree = await pool.world.git(pool.repository, [
                      'rev-parse',
                      'main^{tree}',
                    ]);
                    landed = _registryIn(
                      (await _harborOnMain(pool))['harbor_server/migrations/'
                          'migration_registry.txt']!,
                    );
                  });

                  test(
                    'then main holds the migration S81\'s check was on, last, after S80\'s.',
                    () {
                      expect(landed.skip(1).toList(), [s80, made]);
                    },
                  );

                  test('then main has the exact tree that mac checked.', () {
                    expect(landedTree, checkedTree);
                  });
                });
              });
            },
          );

          group(
            'and a team whose project app lands on main, its check waiting at a gate of its own, main holding harbor, '
            'and S80, adding dock\'s berth, and S81, adding buoy\'s depth and setting each buoy\'s depth to 0 in its migration, as a person writes it, each with its migration over harbor\'s first, passed, '
            'and S80 landing, its check waiting at its gate, and S81 queued behind it,',
            () {
              late LandPool pool;
              late GatedCheck checking;
              late String s80;
              late String s81;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                  sql: 'UPDATE "buoy" SET "depth" = 0;',
                );
                s80 = _migrationsIn(berth).single;
                s81 = _migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (scripts) =>
                      '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'harbor_server/migrations')}'
''',
                  committed: harbor.committed,
                  passed: {'S80': berth, 'S81': depth},
                );
                await pool.land('S80');
                checking = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
              });

              group('when S80\'s check passes,', () {
                late TeamUnit back;
                late List<String> findings;

                setUpAll(() async {
                  await sayAt(checking, 'pass');
                  await pool.untilLanded('S80');
                  await pool.untilBack('S81');
                  back = await pool.world.unitOf(pool.coordinator, 'S81');
                  findings = await pool.world.lineIn(
                    pool.implementer,
                    'unit S81 findings',
                  );
                });

                test(
                  'then S81 goes back to server-implementer, its findings saying its migration holds SQL the generator doesn\'t make, so it isn\'t made again over S80\'s.',
                  () {
                    expect(
                      [
                        back.status,
                        findings.any(
                          (line) => line.contains(
                            'its migration $s81 holds SQL the generator '
                            'doesn\'t make, so it isn\'t made again over $s80',
                          ),
                        ),
                      ],
                      [UnitStatus.fixing, true],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, its check waiting at a gate of its own, main holding harbor, '
            'and S80, adding dock\'s berth, and S82, adding dock\'s pier where S80 adds berth, each with its migration over harbor\'s first, passed, '
            'and S80 landing, its check waiting at its gate, and S82 queued behind it,',
            () {
              late LandPool pool;
              late GatedCheck checking;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final pier = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  pier: String?\n',
                );
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (scripts) =>
                      '''
projects:
  app:
    branch: main
    check: '${ownGateCheck(scripts, 'harbor_server/migrations')}'
''',
                  committed: harbor.committed,
                  passed: {'S80': berth, 'S82': pier},
                );
                await pool.land('S80');
                checking = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S82');
              });

              group('when S80\'s check passes,', () {
                late String landed;
                late List<String> findings;

                setUpAll(() async {
                  await sayAt(checking, 'pass');
                  await pool.untilBack('S82');
                  landed = await pool.world.git(pool.repository, [
                    'rev-parse',
                    'main',
                  ]);
                  findings = await pool.world.lineIn(
                    pool.implementer,
                    'unit S82 findings',
                  );
                });

                test(
                  'then S82 goes back to server-implementer before its turn, as a conflict always did, its findings naming both files it conflicts in.',
                  () {
                    expect(findings.skip(1).take(2).toList(), [
                      'blocker: its patch doesn\'t apply on main at '
                          '${landed.substring(0, 7)}',
                      'conflicts in harbor_server/lib/src/dock.spy.yaml and '
                          'harbor_server/migrations/migration_registry.txt',
                    ]);
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 yours, its patch a file holding one newline,',
        () {
          late LandPool pool;
          late String patch;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              remakes: remakes,
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              passed: const {},
            );
            await pool.world.units.add(
              pool.coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S80', 'A changed note'),
            );
            await pool.world.watchWith(pool.implementer, 'unit S80 is yours');
            patch = '${pool.scripts}/s80.patch';
            await File(patch).writeAsString('\n');
          });

          test(
            'when you hand it in, '
            'then it is refused, as a patch git reads no change in, not applied as nothing (S496).',
            () async {
              final refused = await _refusal(
                pool.world.units.done(pool.implementer.token, 'S80', patch, ''),
              );

              expect(refused, startsWith('S80\'s patch doesn\'t apply on '));
            },
          );
        },
      );

      group(
        'Given harbor, a Serverpod project whose tables dock, buoy and ferry each have a name, at its first migration,',
        () {
          late Harbor harbor;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
              'ferry': 'class: Ferry\ntable: ferry\nfields:\n  name: String\n',
            });
          });

          group(
            'and a team whose project app lands on main by pull request, main holding harbor and pushed, '
            'and S80 and S81 passed, each adding dock\'s berth with a migration of its own over harbor\'s first, and S80 landed,',
            () {
              late LandPool pool;
              late String remote;

              setUpAll(() async {
                const berth =
                    'class: Dock\ntable: dock\nfields:\n'
                    '  name: String\n  berth: String?\n';
                final first = await harbor.changing('dock', berth);
                final second = await harbor.changing('dock', berth);
                final gh = await StandInGh.make();
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n',
                  committed: harbor.committed,
                  passed: {'S80': first, 'S81': second},
                  landGh: gh.gh,
                );
                remote = await pool.world.remoteOf(pool.coordinator);
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
              });

              group('when you land S81 by pull request,', () {
                late UnitLand land;
                late List<String> changed;
                late String parent;
                late String main;

                setUpAll(() async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S81'],
                    message: 'feat: Add S81',
                    pr: true,
                  );
                  await pool.world.units.lands;
                  land = await pool.landOf('S81');
                  final branch = land.pullRequest!.branch;
                  main = await pool.world.git(remote, ['rev-parse', 'main']);
                  parent = await pool.world.git(remote, [
                    'rev-parse',
                    '$branch~1',
                  ]);
                  changed = (await pool.world.git(remote, [
                    'diff',
                    '--name-only',
                    'main',
                    branch,
                  ])).split('\n').where((line) => line.isNotEmpty).toList();
                });

                test(
                  'then its branch is pushed with a commit on main that changes nothing, its whole change S80\'s, and its land goes on (S496).',
                  () {
                    expect(
                      [land.phase, parent, changed],
                      [isNot(LandPhase.failed), main, isEmpty],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80 and S81 passed, each adding dock\'s berth with a migration of its own over harbor\'s first,',
            () {
              late LandPool pool;
              late String s80;

              setUpAll(() async {
                const berth =
                    'class: Dock\ntable: dock\nfields:\n'
                    '  name: String\n  berth: String?\n';
                final first = await harbor.changing('dock', berth);
                final second = await harbor.changing('dock', berth);
                s80 = _migrationsIn(first).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S80': first, 'S81': second},
                );
              });

              group('when S80 lands, and then S81,', () {
                late UnitLand land;
                late List<String> changed;
                late List<String> landed;

                setUpAll(() async {
                  await pool.land('S80');
                  await pool.untilLanded('S80');
                  await pool.world.units.lands;
                  await pool.land('S81');
                  await pool.world.units.lands;
                  land = await pool.landOf('S81');
                  changed = (await pool.world.git(pool.repository, [
                    'diff',
                    '--name-only',
                    'main~1',
                    'main',
                  ])).split('\n').where((line) => line.isNotEmpty).toList();
                  landed = _registryIn(
                    (await _harborOnMain(
                      pool,
                    ))['harbor_server/migrations/migration_registry.txt']!,
                  );
                });

                test(
                  'then S81 lands as a commit that changes nothing, its whole change S80\'s (S496).',
                  () {
                    expect(
                      [land.phase, land.commit, changed],
                      [
                        LandPhase.landed,
                        isNotNull,
                        isEmpty,
                      ],
                    );
                  },
                );

                test(
                  'then main\'s last migration is S80\'s, and S81\'s land says its migration needs none after it.',
                  () {
                    final remade = land.entries!.single.remade;
                    expect(
                      [landed.last, remade?.migration, remade?.follows],
                      [s80, null, s80],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S82, adding buoy\'s depth, and S80, adding dock\'s berth, landed in that order, S80\'s migration made again after S82\'s, '
            'and S81\'s patch, adding ferry\'s capacity with its migration, made over S80\'s as S80 passed,',
            () {
              late LandPool pool;
              late String patch;
              late String s81;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                final capacity = await harbor.changing(
                  'ferry',
                  'class: Ferry\ntable: ferry\nfields:\n'
                      '  name: String\n  capacity: int?\n',
                  over: berth,
                );
                s81 = _migrationsIn(capacity).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': berth},
                );
                patch = await pool.world.patchWriting(
                  pool.coordinator,
                  capacity,
                  over: berth,
                );
                for (final sibling in ['S82', 'S80']) {
                  await pool.land(sibling);
                  await pool.untilLanded(sibling);
                  await pool.world.units.lands;
                  // Each rests from its ask to remove its trees.
                  for (final member in [pool.implementer, pool.reviewer]) {
                    await pool.world.watchWith(member, '$sibling landed as');
                    await pool.world.endTurn(member);
                  }
                }
                await pool.world.units.add(
                  pool.coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S81', 'Reviewed'),
                );
                await pool.world.watchWith(
                  pool.implementer,
                  'unit S81 is yours',
                );
              });

              group('when S81 is handed in with that patch,', () {
                late String handed;
                late List<String> reviewed;
                late List<String> landed;

                setUpAll(() async {
                  handed = await pool.world.units.done(
                    pool.implementer.token,
                    'S81',
                    patch,
                    '',
                  );
                  await pool.world.endTurn(pool.implementer);
                  await pool.world.lineIn(
                    pool.reviewer,
                    'unit S81 to review, round 1',
                  );
                  final review = await pool.world.units.worktrees.pathOf(
                    pool.repository,
                    'S81',
                  );
                  reviewed = _registryIn(
                    await File(
                      '$review/harbor_server/migrations/'
                      'migration_registry.txt',
                    ).readAsString(),
                  );
                  landed = _registryIn(
                    (await _harborOnMain(
                      pool,
                    ))['harbor_server/migrations/migration_registry.txt']!,
                  );
                });

                test(
                  'then its hand-in goes to server-reviewer, its migration judged on its own files, not on S80\'s as it passed (S496).',
                  () {
                    expect(handed.split(' · ').take(2).toList(), [
                      'S81',
                      'to server-reviewer, round 1',
                    ]);
                  },
                );

                test(
                  'then its review\'s worktree has its migration made again after S80\'s as it landed, not its own.',
                  () {
                    expect(
                      [
                        reviewed.take(landed.length).toList(),
                        reviewed.length,
                        reviewed.contains(s81),
                      ],
                      [landed, landed.length + 1, false],
                    );
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S82, adding buoy\'s depth, landed, and S80, adding dock\'s berth, passed and not landed, '
            'and S81\'s patch, adding ferry\'s capacity with its migration, made over S80\'s,',
            () {
              late LandPool pool;
              late String patch;
              late String s80;

              setUpAll(() async {
                final berth = await harbor.changing('dock', _dockWithBerth);
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                final capacity = await harbor.changing(
                  'ferry',
                  'class: Ferry\ntable: ferry\nfields:\n'
                      '  name: String\n  capacity: int?\n',
                  over: berth,
                );
                s80 = _migrationsIn(berth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S82': depth, 'S80': berth},
                );
                patch = await pool.world.patchWriting(
                  pool.coordinator,
                  capacity,
                  over: berth,
                );
                await pool.land('S82');
                await pool.untilLanded('S82');
                await pool.world.units.lands;
                // Each rests from S82's ask to remove its trees.
                for (final member in [pool.implementer, pool.reviewer]) {
                  await pool.world.watchWith(member, 'S82 landed as');
                  await pool.world.endTurn(member);
                }
                await pool.world.units.add(
                  pool.coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S81', 'Reviewed'),
                );
                await pool.world.watchWith(
                  pool.implementer,
                  'unit S81 is yours',
                );
              });

              test(
                'when S81 is handed in with that patch, '
                'then it\'s refused, saying the migration it follows, S80\'s, is in neither main nor a land that made it again (S496; S496\'s ruling of round 4, 3).',
                () async {
                  final refused = await _refusal(
                    pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    ),
                  );

                  expect(
                    refused,
                    endsWith(
                      'and its migration can\'t be made again here: the '
                      'migration it follows, $s80, is in neither this tree '
                      'nor a land that made it again',
                    ),
                  );
                },
              );
            },
          );

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80, adding dock\'s berth, landed, '
            'and S81\'s patch, adding buoy\'s depth with its migration made before S80 landed, its definition.json cut to {,',
            () {
              late LandPool pool;
              late String patch;
              late String s81;

              setUpAll(() async {
                final berth = await harbor.changing(
                  'dock',
                  'class: Dock\ntable: dock\nfields:\n'
                      '  name: String\n  berth: String?\n',
                );
                final depth = await harbor.changing(
                  'buoy',
                  'class: Buoy\ntable: buoy\nfields:\n'
                      '  name: String\n  depth: int?\n',
                );
                s81 = _migrationsIn(depth).single;
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {'S80': berth},
                );
                patch = await pool.world.patchWriting(pool.coordinator, {
                  ...depth,
                  'harbor_server/migrations/$s81/definition.json': '{',
                });
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                // Each rests from S80's ask to remove its trees.
                for (final member in [pool.implementer, pool.reviewer]) {
                  await pool.world.watchWith(member, 'S80 landed as');
                  await pool.world.endTurn(member);
                }
                await pool.world.units.add(
                  pool.coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S81', 'Reviewed'),
                );
                await pool.world.watchWith(
                  pool.implementer,
                  'unit S81 is yours',
                );
              });

              test(
                'when S81 is handed in with that patch, '
                'then it\'s refused with the words that say why its migration couldn\'t be judged (S496).',
                () async {
                  final refused = await _refusal(
                    pool.world.units.done(
                      pool.implementer.token,
                      'S81',
                      patch,
                      '',
                    ),
                  );

                  expect(
                    refused,
                    endsWith(
                      'and its migration can\'t be made again here: its '
                      'migration $s81 couldn\'t be judged: FormatException: '
                      'Unexpected end of input (at character 2)',
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given harbor, a Serverpod project whose tables dock and buoy each have a name, at its first migration,',
        () {
          late Harbor harbor;

          setUpAll(() async {
            harbor = await Harbor.make({
              'dock': 'class: Dock\ntable: dock\nfields:\n  name: String\n',
              'buoy': 'class: Buoy\ntable: buoy\nfields:\n  name: String\n',
            });
          });

          group(
            'and a team whose project app lands on main, main holding harbor, '
            'and S80, adding dock\'s berth with its migration, landed, '
            'and S81, adding buoy\'s depth with its migration, and S82, changing the note at the top of the migration registry, each made before S80 landed, passed,',
            () {
              late LandPool pool;
              late String note;

              setUpAll(() async {
                const registry =
                    'harbor_server/migrations/migration_registry.txt';
                final committed = harbor.committed[registry]!;
                final [_, ...rest] = committed.split('\n');
                note = '### Made by harbor\'s own generator, never by hand';
                pool = await LandPool.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) => 'projects:\n  app:\n    branch: main\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': await harbor.changing('dock', _dockWithBerth),
                    'S81': await harbor.changing(
                      'buoy',
                      'class: Buoy\ntable: buoy\nfields:\n'
                          '  name: String\n  depth: int?\n',
                    ),
                    'S82': {
                      registry: [note, ...rest].join('\n'),
                    },
                  },
                );
                await pool.land('S80');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
              });

              group('when you land S81 and S82 together,', () {
                late List<(int, LandPhase)> lands;
                late List<String> registry;

                setUpAll(() async {
                  await pool.world.units.land(
                    pool.coordinator.token,
                    ['S81', 'S82'],
                    message: 'feat: Add S81\nfeat: Add S82',
                  );
                  await pool.world.units.lands;
                  lands = [
                    for (final land in await pool.world.landsOf(
                      pool.coordinator,
                    ))
                      (land.units.length, land.phase),
                  ];
                  registry =
                      (await _harborOnMain(
                            pool,
                          ))['harbor_server/migrations/migration_registry.txt']!
                          .split(
                            '\n',
                          );
                });

                test(
                  'then both land in the one land, never split, S82\'s patch applied after S81\'s migration was made again, whose registry it changes (S620).',
                  () {
                    expect(lands, [
                      (1, LandPhase.landed),
                      (2, LandPhase.landed),
                    ]);
                  },
                );

                test(
                  'then main\'s registry holds S82\'s note at its top, and three migrations, the last made again for S81.',
                  () {
                    expect(registry.first, note);
                    expect(_registryIn(registry.join('\n')), hasLength(3));
                  },
                );
              });
            },
          );

          group(
            'and a team whose project app lands on main by pull request, pushed to its remote, with a part app, of app/, with a check of its own, '
            'and S80, adding dock\'s berth with its migration, and S81, adding buoy\'s depth with its migration, each over harbor\'s first, passed, each landed by pull request in that order,',
            () {
              late PullLands lands;
              late String head81;

              setUpAll(() async {
                lands = await PullLands.start(
                  sessionBuilder,
                  remakes: remakes,
                  projects: (_) =>
                      'projects:\n  app:\n    branch: main\n'
                      '    push: [main]\n    parts:\n'
                      '      app: { paths: [app/], check: \'true\' }\n',
                  committed: harbor.committed,
                  passed: {
                    'S80': await harbor.changing('dock', _dockWithBerth),
                    'S81': await harbor.changing(
                      'buoy',
                      'class: Buoy\ntable: buoy\nfields:\n'
                          '  name: String\n  depth: int?\n',
                    ),
                  },
                );
                await lands.land('S80');
                await lands.land('S81');
                head81 = await lands.headOf('unit/S81');
              });

              group(
                'when S80\'s CI passes and a minute passes, and after it S81\'s,',
                () {
                  late String main;
                  late String again;
                  late String parent;
                  late UnitLand land;
                  late int merges;

                  setUpAll(() async {
                    await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                      'project': 'pass',
                    });
                    await lands.aMinutePasses();
                    await lands.gh.checksOn(head81, {'project': 'pass'});
                    await lands.aMinutePasses();
                    final world = lands.pool.world;
                    main = await world.git(lands.remote, ['rev-parse', 'main']);
                    again = await lands.headOf('unit/S81');
                    parent = await world.git(lands.remote, [
                      'rev-parse',
                      '$again^',
                    ]);
                    land = await lands.pool.landOf('S81');
                    merges = lands.gh.callsOf('pr merge').length;
                  });

                  test(
                    'then S81 was pushed again on S80\'s merge, its migration made again, though S80 touches none of its parts (S620).',
                    () {
                      expect(again, isNot(head81));
                      expect(parent, main);
                      expect(land.entries!.single.remade?.migration, isNotNull);
                    },
                  );

                  test('then S81 runs its CI again, unmerged.', () {
                    expect(land.phase, LandPhase.checking);
                    expect(merges, 1);
                  });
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

/// What [call] was refused with, as its [AgentException]'s message; null
/// when it wasn't refused (mechanics only).
Future<String?> _refusal(Future<String> call) async {
  try {
    await call;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}

const _dockWithBerth =
    'class: Dock\ntable: dock\nfields:\n  name: String\n  berth: String?\n';

/// The migrations [files] adds, by their folders' names, in their order
/// (mechanics only).
List<String> _migrationsIn(Map<String, String> files) => [
  for (final path in files.keys)
    if (RegExp(
          r'^harbor_server/migrations/([^/]+)/migration\.sql$',
        ).firstMatch(path)
        case final found?)
      found[1]!,
];

/// The migrations a registry's [text] lists, in their order (mechanics
/// only).
List<String> _registryIn(String text) => [
  for (final line in text.split('\n'))
    if (line.trim().isNotEmpty && !line.startsWith('#')) line.trim(),
];

/// The columns of table [table] in a migration's [definition], in their
/// order (mechanics only).
List<String> _columnsOf(String definition, String table) {
  final read = jsonDecode(definition) as Map<String, dynamic>;
  final tables = (read['tables'] as List).cast<Map<String, dynamic>>();
  final found = tables.singleWhere((each) => each['name'] == table);
  return [
    for (final column
        in (found['columns'] as List).cast<Map<String, dynamic>>())
      column['name'] as String,
  ];
}

/// harbor's server package's models and migrations as main holds them,
/// by their paths from the top (mechanics only).
Future<Map<String, String>> _harborOnMain(LandPool pool) async {
  final listed = await pool.world.git(pool.repository, [
    'ls-tree',
    '-r',
    '--name-only',
    'main',
    '--',
    'harbor_server/lib',
    'harbor_server/migrations',
  ]);
  return {
    for (final path in listed.split('\n'))
      if (path.isNotEmpty)
        path: await pool.world.git(pool.repository, ['show', 'main:$path']),
  };
}
