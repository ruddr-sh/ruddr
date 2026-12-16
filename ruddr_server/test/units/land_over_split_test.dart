import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/land_gates.dart';
import 'support/unit_world.dart';

/// A land never checks a unit apart from the units it's built over
/// (S361): a check that fails splits only between groups, each unit with
/// the units of its land it's built over and those built over it. A land
/// of one such group isn't split: the first unit whose patch doesn't apply
/// goes back to its member, and the others stay passed, out of the queue,
/// to land with its next round; when their check fails, each goes back.
void main() {
  withServerpod(
    'Lands of units built one over another',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its check noting each run in checks.txt, with a part notes, of notes.txt, whose check waits at a gate, passing once the gate says long, '
        'and S80, replacing the line of notes.txt with its own, landing, its check waiting at the gate, '
        'and S358 passed, replacing the line of notes.txt with its own too, and A237, writing a237.txt, built over S358 and passed,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await gatedFolder();
            team = await _Team.start(
              sessionBuilder,
              projects:
                  '''
projects:
  app:
    branch: main
    check: echo ran >> $scripts/checks.txt
    parts:
      notes:
        paths: [notes.txt]
        check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''',
            );
            await team.passed('S80', {'notes.txt': 'S80\'s line\n'});
            await team.passed('S358', {'notes.txt': 'S358\'s line\n'});
            await team.passed(
              'A237',
              {'a237.txt': 'A237\n'},
              over: ('S358', {'notes.txt': 'S358\'s line\n'}),
            );
            await team.world.units.land(team.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
          });

          group(
            'when you land S358 and A237 together while S80\'s check waits, and the gate then says long,',
            () {
              late List<String> landed;
              late String s80;
              late TeamUnit s358;
              late List<String> findings;
              late TeamUnit a237;
              late List<(UnitStepKind, String)> a237Steps;
              late List<List<Object>> lands;
              late List<String> ran;
              late List<String> wakes;

              setUpAll(() async {
                await team.world.units.land(
                  team.coordinator.token,
                  [
                    'S358',
                    'A237',
                  ],
                  message: 'feat: Add S358\nfeat: Add A237',
                );
                await say(scripts, 'long');
                await team.world.units.lands;
                landed = await team.landed();
                s80 = await team.world.git(team.repository, [
                  'rev-parse',
                  'main',
                ]);
                s358 = await team.world.unitOf(team.coordinator, 'S358');
                findings = await team.world.lineIn(
                  team.implementer,
                  'unit S358 findings',
                );
                a237 = await team.world.unitOf(team.coordinator, 'A237');
                a237Steps = await team.world.stepsOf(team.coordinator, 'A237');
                lands = await team.lands();
                ran = await File('$scripts/checks.txt').readAsLines();
                wakes = await team.world.wakesOf(team.coordinator);
              });

              test('then main holds S80 alone.', () {
                expect(landed, ['feat: Add S80']);
              });

              test(
                'then S358 went back to server-implementer as soon as S80 landed, with its findings: a blocker that its patch doesn\'t apply on S80\'s commit, the file it conflicts in, and that commit, which changed it since S358\'s base.',
                () {
                  expect(
                    [s358.status, ...findings.skip(1)],
                    [
                      UnitStatus.fixing,
                      'blocker: its patch doesn\'t apply on main at '
                          '${s80.substring(0, 7)}',
                      'a conflict in notes.txt',
                      'notes.txt changed since its base '
                          '${team.before.substring(0, 7)} in '
                          '${s80.substring(0, 7)} (feat: Add S80)',
                    ],
                  );
                },
              );

              test(
                'then A237 is passed still, its last step taking it out of the land queue.',
                () {
                  expect(
                    [a237.status, a237Steps.last],
                    [UnitStatus.passed, (UnitStepKind.moved, 'ruddr')],
                  );
                },
              );

              test(
                'then their land failed with no check run, and no other land took A237: the one check that ran was S80\'s.',
                () {
                  expect(
                    [lands, ran],
                    [
                      [
                        [
                          ['S80'],
                          LandPhase.landed,
                        ],
                        [
                          ['S358', 'A237'],
                          LandPhase.failed,
                        ],
                      ],
                      ['ran'],
                    ],
                  );
                },
              );

              test(
                'then you were woken as S358 went back, naming A237 as passed, out of the queue, to land with S358\'s next round.',
                () {
                  expect(
                    wakes
                        .where((wake) => wake.startsWith('unit S358 went back'))
                        .single
                        .split('\n'),
                    [
                      'unit S358 went back to server-implementer, round 1: its '
                          'patch doesn\'t apply · A237 stays passed, out of the '
                          'queue: land it with S358\'s next round',
                      'a conflict in notes.txt',
                      'notes.txt changed since its base '
                          '${team.before.substring(0, 7)} in '
                          '${s80.substring(0, 7)} (feat: Add S80)',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check noting each run in checks.txt, with a part notes, of notes.txt, whose check waits at a gate, passing once the gate says long, '
        'and S80, replacing the line of notes.txt with its own, landing, its check waiting at the gate, '
        'and S358 passed, writing s358.txt, and A237, replacing the line of notes.txt with its own too, built over S358 and passed,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await gatedFolder();
            team = await _Team.start(
              sessionBuilder,
              projects:
                  '''
projects:
  app:
    branch: main
    check: echo ran >> $scripts/checks.txt
    parts:
      notes:
        paths: [notes.txt]
        check: '${gatedCheck(scripts, passingWord: 'long', failureExit: 3)}'
''',
            );
            await team.passed('S80', {'notes.txt': 'S80\'s line\n'});
            await team.passed('S358', {'s358.txt': 'S358\n'});
            await team.passed(
              'A237',
              {'notes.txt': 'A237\'s line\n'},
              over: ('S358', {'s358.txt': 'S358\n'}),
            );
            await team.world.units.land(team.coordinator.token, [
              'S80',
            ], message: 'feat: Add S80');
            await untilChecking(scripts);
          });

          group(
            'when you land S358 and A237 together while S80\'s check waits, and the gate then says long,',
            () {
              late List<String> landed;
              late String s80;
              late TeamUnit a237;
              late List<String> findings;
              late TeamUnit s358;
              late List<(UnitStepKind, String)> s358Steps;
              late List<List<Object>> lands;
              late List<String> wakes;

              setUpAll(() async {
                await team.world.units.land(
                  team.coordinator.token,
                  [
                    'S358',
                    'A237',
                  ],
                  message: 'feat: Add S358\nfeat: Add A237',
                );
                await say(scripts, 'long');
                await team.world.units.lands;
                landed = await team.landed();
                s80 = await team.world.git(team.repository, [
                  'rev-parse',
                  'main',
                ]);
                a237 = await team.world.unitOf(team.coordinator, 'A237');
                findings = await team.world.lineIn(
                  team.implementer,
                  'unit A237 findings',
                );
                s358 = await team.world.unitOf(team.coordinator, 'S358');
                s358Steps = await team.world.stepsOf(team.coordinator, 'S358');
                lands = await team.lands();
                wakes = await team.world.wakesOf(team.coordinator);
              });

              test('then main holds S80 alone: nothing of theirs landed.', () {
                expect(landed, ['feat: Add S80']);
              });

              test(
                'then A237 went back to server-implementer as soon as S80 landed, with its findings: a blocker that its patch doesn\'t apply on S80\'s commit, the file it conflicts in, and that commit, which changed it since A237\'s base.',
                () {
                  expect(
                    [a237.status, ...findings.skip(1)],
                    [
                      UnitStatus.fixing,
                      'blocker: its patch doesn\'t apply on main at '
                          '${s80.substring(0, 7)}',
                      'a conflict in notes.txt',
                      'notes.txt changed since its base '
                          '${team.before.substring(0, 7)} in '
                          '${s80.substring(0, 7)} (feat: Add S80)',
                    ],
                  );
                },
              );

              test(
                'then S358 is passed still, its last step taking it out of the land queue.',
                () {
                  expect(
                    [s358.status, s358Steps.last],
                    [UnitStatus.passed, (UnitStepKind.moved, 'ruddr')],
                  );
                },
              );

              test(
                'then their land failed, and no other land took S358.',
                () {
                  expect(lands, [
                    [
                      ['S80'],
                      LandPhase.landed,
                    ],
                    [
                      ['S358', 'A237'],
                      LandPhase.failed,
                    ],
                  ]);
                },
              );

              test(
                'then you were woken as A237 went back, naming S358 as passed, out of the queue, to land with A237\'s next round.',
                () {
                  expect(
                    wakes
                        .where((wake) => wake.startsWith('unit A237 went back'))
                        .single
                        .split('\n'),
                    [
                      'unit A237 went back to server-implementer, round 1: its '
                          'patch doesn\'t apply · S358 stays passed, out of the '
                          'queue: land it with A237\'s next round',
                      'a conflict in notes.txt',
                      'notes.txt changed since its base '
                          '${team.before.substring(0, 7)} in '
                          '${s80.substring(0, 7)} (feat: Add S80)',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part s358, of s358.txt, whose check prints "s358.txt is wrong" and fails with exit 3, '
        'and S358 passed, writing s358.txt, and A237, writing a237.txt, built over S358 and passed,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _Team.start(
              sessionBuilder,
              projects: '''
projects:
  app:
    branch: main
    parts:
      s358:
        paths: [s358.txt]
        check: 'echo "s358.txt is wrong"; exit 3'
''',
            );
            await team.passed('S358', {'s358.txt': 'S358\n'});
            await team.passed(
              'A237',
              {'a237.txt': 'A237\n'},
              over: ('S358', {'s358.txt': 'S358\n'}),
            );
          });

          group('when you land the two together,', () {
            late List<String> landed;
            late List<List<Object>> lands;
            late List<TeamUnit> back;
            late List<String> s358Findings;
            late List<String> a237Findings;
            late UnitLand failed;
            late List<String> wakes;

            setUpAll(() async {
              await team.world.units.land(team.coordinator.token, [
                'S358',
                'A237',
              ], message: 'feat: Add S358\nfeat: Add A237');
              await team.world.units.lands;
              landed = await team.landed();
              lands = await team.lands();
              back = [
                await team.world.unitOf(team.coordinator, 'S358'),
                await team.world.unitOf(team.coordinator, 'A237'),
              ];
              s358Findings = await team.world.lineIn(
                team.implementer,
                'unit S358 findings',
              );
              a237Findings = await team.world.lineIn(
                team.implementer,
                'unit A237 findings',
              );
              failed = (await team.world.landsOf(team.coordinator)).single;
              wakes = await team.world.wakesOf(team.coordinator);
            });

            test('then main holds neither.', () {
              expect(landed, isEmpty);
            });

            test(
              'then their land failed whole, never split: neither was checked alone.',
              () {
                expect(lands, [
                  [
                    ['S358', 'A237'],
                    LandPhase.failed,
                  ],
                ]);
              },
            );

            test(
              'then both went back to server-implementer, each with its findings: a blocker, the check that failed, and its failing line.',
              () {
                expect(
                  [
                    for (final unit in back) unit.status,
                    s358Findings[1],
                    s358Findings.last,
                    a237Findings[1],
                    a237Findings.last,
                  ],
                  [
                    UnitStatus.fixing,
                    UnitStatus.fixing,
                    startsWith(
                      'blocker: the s358 part\'s check failed with exit 3 on '
                      'main at ',
                    ),
                    's358.txt is wrong',
                    startsWith(
                      'blocker: the s358 part\'s check failed with exit 3 on '
                      'main at ',
                    ),
                    's358.txt is wrong',
                  ],
                );
              },
            );

            test(
              'then you were woken as each went back, S358 first, with the failing line.',
              () {
                expect(
                  [
                    for (final wake in wakes)
                      if (wake.contains(' went back to ')) wake.split('\n'),
                  ],
                  [
                    [
                      'unit S358 went back to server-implementer, round 1: the '
                          's358 part\'s check failed with exit 3 · its log '
                          '${failed.worktree}.log · its worktree '
                          '${failed.worktree}',
                      's358.txt is wrong',
                    ],
                    [
                      'unit A237 went back to server-implementer, round 1: the '
                          's358 part\'s check failed with exit 3 · its log '
                          '${failed.worktree}.log · its worktree '
                          '${failed.worktree}',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part l400, of l400.txt, whose check prints "l400.txt is wrong" and fails with exit 3, '
        'and S358, writing s358.txt, L400, writing l400.txt, and A237, writing a237.txt, built over S358, passed in that order,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _Team.start(
              sessionBuilder,
              projects: '''
projects:
  app:
    branch: main
    parts:
      l400:
        paths: [l400.txt]
        check: 'echo "l400.txt is wrong"; exit 3'
''',
            );
            await team.passed('S358', {'s358.txt': 'S358\n'});
            await team.passed('L400', {'l400.txt': 'L400\n'});
            await team.passed(
              'A237',
              {'a237.txt': 'A237\n'},
              over: ('S358', {'s358.txt': 'S358\n'}),
            );
          });

          group('when you land the three together,', () {
            late List<List<Object>> lands;
            late List<String> landed;
            late UnitLand split;
            late List<String> wakes;

            setUpAll(() async {
              await team.world.units.land(
                team.coordinator.token,
                ['S358', 'L400', 'A237'],
                message: 'feat: Add S358\nfeat: Add L400\nfeat: Add A237',
              );
              await team.world.units.lands;
              lands = await team.lands();
              landed = await team.landed();
              split = (await team.world.landsOf(team.coordinator)).first;
              wakes = await team.world.wakesOf(team.coordinator);
            });

            test(
              'then their check split into S358 with A237, and L400: the three split, S358 and A237 landed, L400 failed.',
              () {
                expect(lands, [
                  [
                    ['S358', 'L400', 'A237'],
                    LandPhase.split,
                  ],
                  [
                    ['S358', 'A237'],
                    LandPhase.landed,
                  ],
                  [
                    ['L400'],
                    LandPhase.failed,
                  ],
                ]);
              },
            );

            test('then main holds S358, then A237, a commit each.', () {
              expect(landed, ['feat: Add S358', 'feat: Add A237']);
            });

            test(
              'then you were woken as the three split, its halves checking in turn: S358 and A237, then L400.',
              () {
                expect(
                  wakes
                      .where((wake) => wake.contains(' split: '))
                      .single
                      .split('\n'),
                  [
                    'unit S358, L400 and A237 split: the l400 part\'s check '
                        'failed with exit 3 · its log ${split.worktree}.log · '
                        'its worktree ${split.worktree} · its halves check in '
                        'turn: S358 '
                        'and A237, then L400',
                    'l400.txt is wrong',
                  ],
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team of [quietTeam], with its server-implementer and its
/// server-reviewer, its settings adding [projects] (mechanics only).
final class _Team {
  _Team._(
    this.world,
    this.coordinator,
    this.implementer,
    this.reviewer,
    this.repository,
    this.before,
  );

  final UnitWorld world;
  final Teammate coordinator;
  final Teammate implementer;
  final Teammate reviewer;
  final String repository;

  /// main's commit before any land.
  final String before;

  static Future<_Team> start(
    TestSessionBuilder sessionBuilder, {
    required String projects,
  }) async {
    final world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
    await File(world.teamYaml).writeAsString('$quietTeam\n$projects');
    final repository = world.repositoryOf(coordinator);
    final before = await world.git(repository, ['rev-parse', 'main']);
    return _Team._(
      world,
      coordinator,
      implementer,
      reviewer,
      repository,
      before,
    );
  }

  /// Unit [name], its patch writing [files], passed after its one round:
  /// built over [over]'s unit when given, its patch made over the files
  /// that one writes.
  Future<void> passed(
    String name,
    Map<String, String> files, {
    (String, Map<String, String>)? over,
  }) async => world.passedWith(
    coordinator,
    implementer,
    reviewer,
    name,
    await world.patchWriting(coordinator, files, over: over?.$2 ?? const {}),
    over: over?.$1,
  );

  /// The subjects of main's commits since [before], the first first.
  Future<List<String>> landed() async => [
    for (final line in (await world.git(repository, [
      'log',
      '--reverse',
      '--format=%s',
      '$before..main',
    ])).split('\n'))
      if (line.isNotEmpty) line,
  ];

  /// The coordinator's lands, the first called first: each its units'
  /// names and its phase.
  Future<List<List<Object>>> lands() async {
    final names = {
      for (final unit in world.units.unitsOf(coordinator.chatId))
        unit.id: unit.name,
    };
    return [
      for (final land in await world.landsOf(coordinator))
        [
          [for (final id in land.units) names[id]!],
          land.phase,
        ],
    ];
  }
}
