import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart';

/// Units land through one queue in Ruddr's server (S227; patches/c5, area 7
/// of design/patches): `ruddr unit land` queues them, each land checked
/// alone with the units its call names (S243), each still a commit of its
/// own; a check that fails is split in two, and again, until it finds its
/// unit, which goes back to its member with why, and the rest land, each
/// split waking you with what failed and keeping its log till its halves
/// ended (S240); the check comes from the parts a unit's patch touches, as
/// the team's settings declare them, and each part's after-step runs once
/// it landed; your own commit waits its turn in the same queue; and a queue
/// the server restarts through goes on.
void main() {
  withServerpod(
    'The land queue',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its check noting each run in checks.txt, with a part notes, of notes.txt, whose check waits at a gate, passing once the gate says long, '
        'and S80, which writes notes.txt, landing, its check waiting at the gate, and S81 and S82 passed, in that order, writing s81.txt and s82.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            scripts = await gatedFolder();
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: echo ran >> $scripts/checks.txt
    parts:
      notes:
        paths: [notes.txt]
        check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final (name, file) in [
              ('S80', 'notes.txt'),
              ('S81', 's81.txt'),
              ('S82', 's82.txt'),
            ]) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {file: '$name\n'}),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
          });

          group(
            'when you land S82, then S81, while S80\'s check waits, and the gate then says long,',
            () {
              late String landed;
              late List<List<String>> checked;
              late List<String> ran;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S82',
                ], message: 'feat: Add S82');
                await world.units.land(coordinator.token, [
                  'S81',
                ], message: 'feat: Add S81');
                await say(scripts, 'long');
                await world.units.lands;
                landed = await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$before..main',
                ]);
                final names = {
                  for (final unit in world.units.unitsOf(coordinator.chatId))
                    unit.id: unit.name,
                };
                checked = [
                  for (final land in await world.landsOf(coordinator))
                    [for (final id in land.units) names[id]!],
                ];
                ran = await File('$scripts/checks.txt').readAsLines();
              });

              test(
                'then main holds S80, S82 and S81, each a commit of its own, in the order they were called.',
                () {
                  expect(landed, 'feat: Add S80\nfeat: Add S82\nfeat: Add S81');
                },
              );

              test(
                'then each checked alone, one after another, with its own unit: three checks ran.',
                () {
                  expect(
                    [checked, ran.length],
                    [
                      [
                        ['S80'],
                        ['S82'],
                        ['S81'],
                      ],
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
        'Given a team whose project app lands on main, with a part s83, of s83.txt, whose check prints "s83.txt is wrong" and fails with exit 3, '
        'and S81, S82 and S83 passed, writing s81.txt, s82.txt and s83.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      s83:
        paths: [s83.txt]
        check: 'echo "s83.txt is wrong"; exit 3'
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S81', 'S82', 'S83']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
          });

          group('when you land the three together,', () {
            late String landed;
            late List<List<Object>> lands;
            late TeamUnit failing;
            late List<String> findings;
            late List<String> wakes;
            late List<String> splits;

            setUpAll(() async {
              await world.units.land(
                coordinator.token,
                [
                  'S81',
                  'S82',
                  'S83',
                ],
                message: 'feat: Add S81\nfeat: Add S82\nfeat: Add S83',
              );
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              final names = {
                for (final unit in world.units.unitsOf(coordinator.chatId))
                  unit.id: unit.name,
              };
              lands = [
                for (final land in await world.landsOf(coordinator))
                  [
                    [for (final id in land.units) names[id]!],
                    land.phase,
                  ],
              ];
              failing = await world.unitOf(coordinator, 'S83');
              findings = await world.lineIn(implementer, 'unit S83 findings');
              wakes = await world.wakesButRestsOf(coordinator);
              splits = [
                for (final land in await world.landsOf(coordinator))
                  if (land.phase == LandPhase.split) land.worktree!,
              ];
            });

            test(
              'then main holds S81 and S82, each a commit of its own, and not S83.',
              () {
                expect(landed, 'feat: Add S81\nfeat: Add S82');
              },
            );

            test(
              'then its check was split till it found S83: the three split, S81 landed, S82 and S83 split, S82 landed, S83 failed.',
              () {
                expect(lands, [
                  [
                    ['S81', 'S82', 'S83'],
                    LandPhase.split,
                  ],
                  [
                    ['S81'],
                    LandPhase.landed,
                  ],
                  [
                    ['S82', 'S83'],
                    LandPhase.split,
                  ],
                  [
                    ['S82'],
                    LandPhase.landed,
                  ],
                  [
                    ['S83'],
                    LandPhase.failed,
                  ],
                ]);
              },
            );

            test(
              'then S83 went back to server-implementer, with its findings: a blocker, the check that failed, and its failing line.',
              () {
                expect(
                  [
                    failing.status,
                    findings.first,
                    findings[1],
                    findings.last,
                  ],
                  [
                    UnitStatus.fixing,
                    'unit S83 findings, round 1, from ruddr · fix them, then '
                        'ruddr unit done S83 --patch <file>',
                    startsWith(
                      'blocker: the s83 part\'s check failed with exit 3 on '
                      'main at ',
                    ),
                    's83.txt is wrong',
                  ],
                );
              },
            );

            test(
              'then you were woken as the three split, as S82 and S83 split, and as S83 went back, beside the passes and its implementer\'s rests (S439), each time with its failing line.',
              () {
                expect(
                  [
                    for (final wake in wakes)
                      if (!wake.contains(' passed, round ')) wake.split('\n'),
                  ],
                  [
                    [
                      'unit S81, S82 and S83 split: the s83 part\'s check '
                          'failed with exit 3 · its log ${splits.first}.log · '
                          'its worktree '
                          '${splits.first} · its halves check in turn: S81, '
                          'then S82 and S83',
                      's83.txt is wrong',
                    ],
                    [
                      'unit S82 and S83 split: the s83 part\'s check failed '
                          'with exit 3 · its log ${splits.last}.log · its '
                          'worktree '
                          '${splits.last} · its halves check in turn: S82, '
                          'then S83',
                      's83.txt is wrong',
                    ],
                    [
                      startsWith(
                        'unit S83 went back to server-implementer, round 1: '
                        'the s83 part\'s check failed with exit 3 · its log ',
                      ),
                      's83.txt is wrong',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with parts s81, of s81.txt, and s83, of s83.txt, each checked by a check that waits at a gate, passing once the gate says long, '
        'and S81 and S83 passed, writing s81.txt and s83.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            scripts = await gatedFolder();
            final gated = gatedCheck(
              scripts,
              passingWord: 'long',
              failureExit: 3,
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      s81:
        paths: [s81.txt]
        check: '$gated'
      s83:
        paths: [s83.txt]
        check: '$gated'
''');
            for (final name in ['S81', 'S83']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
          });

          group(
            'when you land the two together, and the gate says long to s81\'s check and short to s83\'s, so their check fails,',
            () {
              late List<String> wake;
              late int splitWakes;
              late List<List<Object>> lands;
              late UnitLand split;
              late List<bool> kept;

              setUpAll(() async {
                await world.units.land(
                  coordinator.token,
                  ['S81', 'S83'],
                  message: 'feat: Add S81\nfeat: Add S83',
                );
                await untilChecking(scripts);
                await sayThenUntilNext(scripts, 'long');
                await sayThenUntilNext(scripts, 'short');
                wake = await world.lineIn(
                  coordinator,
                  'unit S81 and S83 split:',
                );
                splitWakes = [
                  for (final watch in world.watchesOf(coordinator))
                    for (final line in watch)
                      if (line.contains(' split: ')) line,
                ].length;
                final names = {
                  for (final unit in world.units.unitsOf(coordinator.chatId))
                    unit.id: unit.name,
                };
                final rows = await world.landsOf(coordinator);
                lands = [
                  for (final land in rows)
                    [
                      [for (final id in land.units) names[id]!],
                      land.phase,
                    ],
                ];
                split = rows.first;
                kept = [
                  Directory(split.worktree!).existsSync(),
                  File('${split.worktree}.log').existsSync(),
                ];
              });

              test(
                'then you were woken once, as it split, with what failed, its log, its worktree, its halves and its failing lines.',
                () {
                  expect(
                    [splitWakes, wake],
                    [
                      1,
                      [
                        'unit S81 and S83 split: the s83 part\'s check failed '
                            'with exit 3 · its log ${split.worktree}.log · its '
                            'worktree '
                            '${split.worktree} · its halves check in turn: '
                            'S81, then S83',
                        'notes are long',
                        'notes are short',
                      ],
                    ],
                  );
                },
              );

              test(
                'then its halves took its place in the queue: S81 checks, and S83 waits.',
                () {
                  expect(lands, [
                    [
                      ['S81', 'S83'],
                      LandPhase.split,
                    ],
                    [
                      ['S81'],
                      LandPhase.checking,
                    ],
                    [
                      ['S83'],
                      LandPhase.queued,
                    ],
                  ]);
                },
              );

              test(
                'then its worktree and its log are still there while S81 checks.',
                () {
                  expect(kept, [true, true]);
                },
              );

              group(
                'and once the gate says long to S81\'s check, so S81 lands and S83 checks,',
                () {
                  late List<LandPhase> phases;
                  late List<bool> stayed;

                  setUpAll(() async {
                    await sayThenUntilNext(scripts, 'long');
                    phases = [
                      for (final land in await world.landsOf(coordinator))
                        land.phase,
                    ];
                    stayed = [
                      Directory(split.worktree!).existsSync(),
                      File('${split.worktree}.log').existsSync(),
                    ];
                  });

                  test(
                    'then its worktree and its log are still there while S83 checks, S81 landed.',
                    () {
                      expect(
                        [phases, stayed],
                        [
                          [
                            LandPhase.split,
                            LandPhase.landed,
                            LandPhase.checking,
                          ],
                          [true, true],
                        ],
                      );
                    },
                  );

                  group(
                    'and once the gate says short to S83\'s check, so S83 goes back,',
                    () {
                      late List<LandPhase> phases;
                      late List<bool> left;

                      setUpAll(() async {
                        await say(scripts, 'short');
                        await world.units.lands;
                        phases = [
                          for (final land in await world.landsOf(coordinator))
                            land.phase,
                        ];
                        left = [
                          Directory(split.worktree!).existsSync(),
                          File('${split.worktree}.log').existsSync(),
                        ];
                      });

                      test(
                        'then its worktree and its log are gone, its halves ended.',
                        () {
                          expect(
                            [phases, left],
                            [
                              [
                                LandPhase.split,
                                LandPhase.landed,
                                LandPhase.failed,
                              ],
                              [false, false],
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with parts s81, of s81.txt, and s83, of s83.txt, each checked by a check that waits at a gate, passing once the gate says long, '
        'and S81 and S83, landing together, their check split as the gate said long to s81\'s check and short to s83\'s, S81\'s half checking at the gate,',
        () {
          late UnitWorld world;
          late UnitLand split;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            final coordinator = await world.coordinator();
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
            final scripts = await gatedFolder();
            final gated = gatedCheck(
              scripts,
              passingWord: 'long',
              failureExit: 3,
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      s81:
        paths: [s81.txt]
        check: '$gated'
      s83:
        paths: [s83.txt]
        check: '$gated'
''');
            for (final name in ['S81', 'S83']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(
              coordinator.token,
              ['S81', 'S83'],
              message: 'feat: Add S81\nfeat: Add S83',
            );
            await untilChecking(scripts);
            await sayThenUntilNext(scripts, 'long');
            await sayThenUntilNext(scripts, 'short');
            split = (await world.landsOf(coordinator)).first;
          });

          group('when the server restarts,', () {
            late List<bool> kept;

            setUpAll(() async {
              await world.restart();
              kept = [
                Directory(split.worktree!).existsSync(),
                File('${split.worktree}.log').existsSync(),
              ];
            });

            test(
              'then the split\'s worktree and its log are still there while S81 checks.',
              () {
                expect(kept, [true, true]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main under the team\'s guard, its check `dart format --set-exit-if-changed`, '
        'and S81 and S83 passed, S81 writing s81.txt and S83 writing s83.dart unformatted,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            // The guard the team's settings name, its run held small, with
            // a ledger of its own: the machine's holds every guarded run
            // going on it, this test's own among them, and its room for
            // them, which a land's load can hold for longer than a test
            // waits (S253). Its run starts at once and keeps no floor of
            // free memory or disk: the machine's room is the machine's,
            // and a GitHub runner's 8 GB and its /dev/shm of 3.9 GB, where
            // the land checks, have none of the floors this machine keeps
            // (S412).
            final guard = File(
              '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
            ).absolute.path;
            final ledger = await scratchFolder('guard');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    guard: GUARD_OWN_COPY=1 GUARD_STATE=$ledger GUARD_PROFILE=small MAX_MEMORY=512M MAX_CPUS=1 GUARD_WAIT=0 MIN_AVAILABLE_MB=0 MIN_DISK_MB=0 $guard
    check: ${Platform.resolvedExecutable} format --output=none --set-exit-if-changed .
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {'s81.txt': 'S81\n'}),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S83',
              await world.patchWriting(coordinator, {
                's83.dart': "void main(){print('S83');}\n",
              }),
            );
          });

          group('when you land the two together,', () {
            late List<String> wake;
            late List<String> findings;

            setUpAll(() async {
              await world.units.land(
                coordinator.token,
                ['S81', 'S83'],
                message: 'feat: Add S81\nfeat: Add S83',
              );
              await world.units.lands;
              wake = await world.lineIn(coordinator, 'unit S81 and S83 split:');
              findings = await world.lineIn(implementer, 'unit S83 findings');
            });

            test(
              'then you were woken as their check split, the file it changed among its failing lines.',
              () {
                expect(
                  [wake.first, wake],
                  [
                    startsWith(
                      'unit S81 and S83 split: the project\'s check failed '
                      'with exit 1 · its log ',
                    ),
                    contains('Changed s83.dart'),
                  ],
                );
              },
            );

            test(
              'then S83 went back to server-implementer, the file it changed among its findings.',
              () {
                expect(
                  [findings.first, findings],
                  [
                    'unit S83 findings, round 1, from ruddr · fix them, then '
                        'ruddr unit done S83 --patch <file>',
                    contains('Changed s83.dart'),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 passed before S81, writing s80.txt and s81.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S80', 'S81']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  '${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
          });

          group('when you land S81, then S80, in one call, a line each,', () {
            late String landed;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S81',
                'S80',
              ], message: 'feat: Add S81\nfeat: Add S80');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
            });

            test(
              'then main holds S80\'s commit before S81\'s, in the order they passed.',
              () {
                expect(landed, 'feat: Add S80\nfeat: Add S81');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 and S81 passed, each replacing the line of notes.txt with its own, so each applies on main alone but not after the other,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S80', 'S81']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'notes.txt': '$name\'s line\n',
                }),
              );
            }
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String answer;
            late String landed;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              answer = await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              back = await world.unitOf(coordinator, 'S81');
              findings = await world.lineIn(implementer, 'unit S81 findings');
            });

            test(
              'then the call queues them: it answers that they land on main now.',
              () {
                expect(answer, 'S80 and S81 · landing on main now');
              },
            );

            test('then main holds S80 alone.', () {
              expect(landed, 'feat: Add S80');
            });

            test(
              'then S81 went back to server-implementer, with its findings: a blocker that its patch doesn\'t apply, and the file it conflicts in.',
              () {
                expect(
                  [back.status, findings[1], findings.last],
                  [
                    UnitStatus.fixing,
                    startsWith('blocker: its patch doesn\'t apply on main at '),
                    'a conflict in notes.txt',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 passed, replacing the line of notes.txt, then main moved on to a commit of yours that replaces it too,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'notes.txt': 'S80\'s line\n',
              }),
            );
            final repository = world.repositoryOf(coordinator);
            await File('$repository/notes.txt').writeAsString('Your line\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          test(
            'when you land S80, then the call refuses it, naming the file it conflicts in, and queues nothing.',
            () async {
              Object? refused;
              try {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80');
              } on AgentException catch (error) {
                refused = error.message;
              }
              final lands = await world.landsOf(coordinator);

              expect(
                [refused, lands],
                [
                  'S80 doesn\'t apply on main: a conflict in notes.txt',
                  isEmpty,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, checked by a command that notes "server" in ran.txt, its after-step noting "server" and what it\'s handed in after.txt, '
        'and a part app, of app/, checked by a command that notes "app", its after-step staging the app as a script that notes "app" and what it\'s handed, '
        'and A90 passed, writing app/main.dart,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            scripts = await scratchFolder('land');
            await File(
              '$scripts/stage.sh',
            ).writeAsString('echo "app \$*" >> $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      server:
        paths: [server/]
        check: echo server >> $scripts/ran.txt
        after: echo server >> $scripts/after.txt
      app:
        paths: [app/]
        check: echo app >> $scripts/ran.txt
        after: sh $scripts/stage.sh
''');
            repository = world.repositoryOf(coordinator);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'A90',
              await world.patchWriting(coordinator, {
                'app/main.dart': 'void main() {}\n',
              }),
            );
          });

          group('when you land it,', () {
            late String commit;
            late List<String> ran;
            late List<String> after;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'A90',
              ], message: 'feat: Add the app');
              await world.units.lands;
              await world.units.steps;
              commit = await world.git(repository, ['rev-parse', 'main']);
              ran = await File('$scripts/ran.txt').readAsLines();
              after = await File('$scripts/after.txt').readAsLines();
            });

            test('then only the app\'s check ran.', () {
              expect(ran, ['app']);
            });

            test(
              'then only the app\'s after-step ran, staging the app, handed its commit and A90.',
              () {
                expect(after, ['app $commit A90']);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part notes, of notes/, whose check waits at a gate, passing once the gate says long, '
        'and S80, which writes notes/s80.txt, landing, its check waiting at the gate, S81, which writes notes/s81.txt, landing behind it, and docs.txt staged in your tree,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String scripts;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            scripts = await gatedFolder();
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      notes:
        paths: [notes/]
        check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S80', 'S81']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'notes/${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
            await world.units.land(coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            await File('$repository/docs.txt').writeAsString('The queue\n');
            await world.git(repository, ['add', 'docs.txt']);
          });

          group(
            'when you commit it with the message "docs: Note the queue" while S80\'s check waits, and the gate then says long to each check,',
            () {
              late String printed;
              late String landed;
              late String staged;
              late String docs;

              setUpAll(() async {
                printed = await world.units.commit(
                  coordinator.token,
                  message: 'docs: Note the queue',
                );
                await sayToEach(scripts, 'long', checks: 2);
                await world.units.lands;
                landed = await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$before..main',
                ]);
                staged = await world.git(repository, [
                  'diff',
                  '--cached',
                  '--name-only',
                ]);
                docs = await world.git(repository, ['show', 'main:docs.txt']);
              });

              test(
                'then it prints that your commit lands on main behind S80 alone.',
                () {
                  expect(
                    printed,
                    'your commit · queued to land on main, behind S80',
                  );
                },
              );

              test(
                'then main holds S80\'s commit, then yours, which touches no part, ahead of S81\'s, on the commit S80\'s check moved it to.',
                () {
                  expect(
                    landed,
                    'feat: Add S80\ndocs: Note the queue\nfeat: Add S81',
                  );
                },
              );

              test(
                'then your tree stages nothing, and main holds docs.txt.',
                () {
                  expect([staged, docs], ['', 'The queue']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate for a land that adds server/s81.txt, and whose after-step, the server\'s install, notes what it\'s handed in installs.txt and, for S80, waits at a gate of its own, '
        'and S80 landed, its install waiting at its gate, S81 landing, its check waiting at its gate, and S82 queued behind it, each writing server/<its name>.txt,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String checks;
          late String installs;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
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
            checks = await gatedFolder();
            installs = await gatedFolder();
            await File('$installs/install.sh').writeAsString(
              'echo "\$*" >> $installs/installs.txt\n'
              'case "\$*" in *S80*) read word < $installs/gate ;; esac\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    parts:
      server:
        paths: [server/]
        check: 'git diff --cached --quiet HEAD -- server/s81.txt || { ${gatedCheck(checks, passingWord: 'long', failureExit: 3)}; }'
        after: sh $installs/install.sh
''');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            for (final name in ['S80', 'S81', 'S82']) {
              await world.passedWith(
                coordinator,
                implementer,
                reviewer,
                name,
                await world.patchWriting(coordinator, {
                  'server/${name.toLowerCase()}.txt': '$name\n',
                }),
              );
            }
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await until(() => noted('$installs/installs.txt'));
            await world.units.land(coordinator.token, [
              'S81',
            ], message: 'feat: Add S81');
            await untilChecking(checks);
            await world.units.land(coordinator.token, [
              'S82',
            ], message: 'feat: Add S82');
          });

          group(
            'when the server restarts, as S80\'s install restarts it, and the install\'s gate then says done and the check\'s says long,',
            () {
              late List<String> commits;
              late List<String> installed;
              late List<String> wakes;

              setUpAll(() async {
                await world.restart();
                await say(installs, 'done');
                await say(checks, 'long');
                await world.units.lands;
                await world.units.steps;
                commits = (await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%H %s',
                  '$before..main',
                ])).split('\n');
                installed = await File(
                  '$installs/installs.txt',
                ).readAsLines();
                wakes = await world.wakesButRestsOf(coordinator);
              });

              test(
                'then main holds S80, S81 and S82, each a commit of its own, in their order.',
                () {
                  expect(
                    [for (final commit in commits) commit.split(' ').last],
                    ['S80', 'S81', 'S82'],
                  );
                },
              );

              test(
                'then the server was installed once for each, in their order, each handed its commit and its unit.',
                () {
                  expect(installed, [
                    for (final commit in commits)
                      '${commit.split(' ').first} ${commit.split(' ').last}',
                  ]);
                },
              );

              test(
                'then nothing but their passes woke you, beside their implementer\'s rests (S439).',
                () {
                  expect(wakes, [
                    startsWith('unit S80 passed, round 1'),
                    startsWith('unit S81 passed, round 1'),
                    startsWith('unit S82 passed, round 1'),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with no checkers listed, its own check noting each run in checks.txt, a part server, of server/, whose check waits at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S79, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, and D90, writing docs/d90.md, passed,',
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
    check: >-
      printf '%s | %s\\n' "\$(git diff --cached --name-only)"
      "\$(git ls-tree --name-only HEAD -- server/s80.txt)" >> $scripts/checks.txt
    after: bash $scripts/after.sh
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
''',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
                'D90': {'docs/d90.md': 'D90\n'},
              },
            );
            await pool.afterWaitsFor('S79');
          });

          group(
            'when you land S79, its check passes, its after-land script waiting, you land S80, then D90 while S80\'s check waits, '
            'and S80\'s check passes, D90\'s passes before S80 moves main, and S79\'s script ends,',
            () {
              late List<String> ran;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S79');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final after = (await untilGated(pool.afters, 1)).single;
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 2)).last;
                await pool.land('D90');
                await sayAt(s80, 'pass');
                await pool.untilPhase('D90', LandPhase.committing);
                await sayAt(after, 'pass');
                await pool.untilLanded('D90');
                await pool.world.units.lands;
                ran = await File('${pool.scripts}/checks.txt').readAsLines();
                landed = await pool.landed();
              });

              test(
                'then D90, taken at S80\'s pass and checked over it, ran its project\'s check once: the project\'s check ran once for each land.',
                () {
                  expect(ran, [
                    'server/s79.txt | ',
                    'server/s80.txt | ',
                    'docs/d90.md | server/s80.txt',
                  ]);
                },
              );

              test('then main holds S79, S80, then D90.', () {
                expect(landed, [
                  'feat: Add S79',
                  'feat: Add S80',
                  'feat: Add D90',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with no checkers listed, its own check noting each run in checks.txt, a part server, of server/, whose check waits at a gate of its own, passing once it says pass, and an after-land script waiting at a gate of its own for S80, '
        'and S80, writing server/s80.txt, and D90, writing docs/d90.md, passed,',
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
    check: >-
      printf '%s | %s\\n' "\$(git diff --cached --name-only)"
      "\$(git ls-tree --name-only HEAD -- server/s80.txt)" >> $scripts/checks.txt
    after: bash $scripts/after.sh
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'D90': {'docs/d90.md': 'D90\n'},
              },
            );
            await pool.afterWaitsFor('S80');
          });

          group(
            'when you land S80, its check passes, S80 moving main, its after-land script waiting, you land D90, whose check passes, '
            'and S80\'s script ends,',
            () {
              late List<String> ran;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                final after = (await untilGated(pool.afters, 1)).single;
                await pool.land('D90');
                await pool.untilPhase('D90', LandPhase.committing);
                await sayAt(after, 'pass');
                await pool.untilLanded('D90');
                await pool.world.units.lands;
                ran = await File('${pool.scripts}/checks.txt').readAsLines();
                landed = await pool.landed();
              });

              test(
                'then D90, taken once S80 moved main, ran its project\'s check once, on main as S80 left it: the project\'s check ran once for each land.',
                () {
                  expect(ran, [
                    'server/s80.txt | ',
                    'docs/d90.md | server/s80.txt',
                  ]);
                },
              );

              test('then main holds S80, then D90.', () {
                expect(landed, ['feat: Add S80', 'feat: Add D90']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
