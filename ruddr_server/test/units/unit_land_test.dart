import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit's land (S80; design page 10, The land): `ruddr unit land` lands
/// passed units as one commit on their project's branch, as the team's
/// settings' `projects` give it, and returns at once while the land runs
/// on: the check, the project's then the land's, under the project's guard
/// in a scratch worktree with their patches applied; the commit; the
/// branch moved only from the tip it checked; the push; and the project's
/// after-land script, handed the commit and the units; then the units that
/// start after its land. A failure wakes the coordinator, and once
/// committed holds those units; a land that passes wakes it for nothing.
void main() {
  withServerpod(
    'A unit\'s land',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, checked under its guard that notes.txt holds S80\'s line, with an after-land script that notes what it\'s handed, and S80 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String remote;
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
            remote = await world.remoteOf(coordinator);
            scripts = await scratchFolder('land');
            await File('$scripts/guard.sh').writeAsString(
              'log=\$1; shift; printf "%s\\n" "\$log" > $scripts/guarded.txt; '
              '"\$@" > "\$log" 2>&1\n',
            );
            await File(
              '$scripts/after.sh',
            ).writeAsString('printf "%s\\n" "\$@" > $scripts/after.txt\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    guard: sh $scripts/guard.sh
    check: grep -q "S80 round 1" notes.txt
    after: sh $scripts/after.sh
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            before = await world.git(world.repositoryOf(coordinator), [
              'rev-parse',
              'main',
            ]);
          });

          group('when you land it with the message "feat: Add S80\'s line",', () {
            late String repository;
            late String printed;
            late String tip;
            late String commit;
            late String notes;
            late String remoteTip;
            late String guarded;
            late String after;
            late TeamUnit unit;
            late List<(UnitStepKind, String)> steps;
            late List<String> wakes;
            late String staged;
            late UnitLand land;

            setUpAll(() async {
              repository = world.repositoryOf(coordinator);
              printed = await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              land = (await world.landsOf(coordinator)).single;
              tip = await world.git(repository, ['rev-parse', 'main']);
              commit = await world.git(repository, [
                'log',
                '-1',
                '--format=%s%n%P',
                'main',
              ]);
              notes = await world.git(repository, ['show', 'main:notes.txt']);
              remoteTip = await world.git(remote, ['rev-parse', 'main']);
              guarded = await File('$scripts/guarded.txt').readAsString();
              after = await File('$scripts/after.txt').readAsString();
              unit = await world.unitOf(coordinator, 'S80');
              steps = await world.stepsOf(coordinator, 'S80');
              wakes = await world.wakesOf(coordinator);
              staged = await world.git(repository, [
                'diff',
                '--cached',
                '--name-only',
              ]);
            });

            test(
              'then it prints that S80 lands on main, its check running.',
              () {
                expect(
                  printed,
                  'S80 · landing on main: its check runs, and a failure wakes '
                  'you',
                );
              },
            );

            test(
              'then main is one commit on, with that message, holding S80\'s line.',
              () {
                expect(
                  (commit, notes),
                  ('feat: Add S80\'s line\n$before', 'first\nS80 round 1'),
                );
              },
            );

            test('then the remote\'s main is that commit.', () {
              expect(remoteTip, tip);
            });

            test(
              'then its check ran under the guard, given its log, named by its land.',
              () {
                expect(guarded, '$repository/.ruddr/land-${land.key}.log\n');
              },
            );

            test('then the after-land script got the commit and S80.', () {
              expect(after, '$tip\nS80\n');
            });

            test('then S80 is landed, its last step the land.', () {
              expect(
                (unit.status, steps.last),
                (UnitStatus.landed, (UnitStepKind.landed, 'ruddr')),
              );
            });

            test('then nothing but its pass woke you.', () {
              expect(wakes, [startsWith('unit S80 passed, round 1')]);
            });

            test(
              'then your tree\'s index holds the commit, nothing in it staged.',
              () {
                expect(staged, isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that prints "notes are short" and fails with exit 3, and S80 passed in round 1,',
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
    check: echo "notes are short"; exit 3
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
          });

          group('when you land it,', () {
            late List<String> wake;
            late String tip;
            late TeamUnit unit;
            late String log;
            late UnitLand land;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              wake = await world.lineIn(coordinator, 'unit S80 not landed');
              tip = await world.git(repository, ['rev-parse', 'main']);
              unit = await world.unitOf(coordinator, 'S80');
              land = (await world.landsOf(coordinator)).single;
              log = await File(
                '$repository/.ruddr/land-${land.key}.log',
              ).readAsString();
            });

            test(
              'then you are woken: its check failed with exit 3, nothing committed, with its log and its worktree, named by its land, the findings that give it back and its last line.',
              () {
                expect(wake, [
                  'unit S80 not landed: its check failed with exit 3, so '
                      'nothing was committed · its log '
                      '$repository/.ruddr/land-${land.key}.log · its worktree '
                      '$repository/.ruddr/land-${land.key} · ruddr unit '
                      'findings S80 gives it back',
                  'notes are short',
                ]);
              },
            );

            test('then main stays where it was.', () {
              expect(tip, before);
            });

            test('then S80 stays passed, to land again.', () {
              expect(unit.status, UnitStatus.passed);
            });

            test('then its log holds what the check printed.', () {
              expect(log, 'notes are short\n');
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that waits for a gate, and S80 passed in round 1,',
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
            final gate = await Process.run('mkfifo', ['$scripts/gate']);
            if (gate.exitCode != 0) throw StateError('${gate.stderr}');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: touch $scripts/started; read go < $scripts/gate
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            repository = world.repositoryOf(coordinator);
          });

          group(
            'when you land it, and your own commit moves main while its check waits,',
            () {
              late String from;
              late String yours;
              late List<String> wake;
              late String tip;
              late TeamUnit unit;

              setUpAll(() async {
                from = await world.git(repository, ['rev-parse', 'main']);
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await until(
                  () => File('$scripts/started').existsSync(),
                  within: const Duration(seconds: 30),
                );
                await File('$repository/other.txt').writeAsString('other\n');
                await world.git(repository, ['add', 'other.txt']);
                await world.git(repository, ['commit', '-q', '-m', 'Other']);
                yours = await world.git(repository, ['rev-parse', 'main']);
                await File('$scripts/gate').writeAsString('go\n');
                await world.units.lands;
                wake = await world.lineIn(
                  coordinator,
                  'unit S80 not landed',
                );
                tip = await world.git(repository, ['rev-parse', 'main']);
                unit = await world.unitOf(coordinator, 'S80');
              });

              test(
                'then you are woken: main moved while its check ran, nothing committed, with the findings that give it back.',
                () {
                  expect(wake, [
                    'unit S80 not landed: main moved while its check ran, '
                        'from ${from.substring(0, 7)} to '
                        '${yours.substring(0, 7)}, so nothing was committed: '
                        'land again · ruddr unit findings S80 gives it back',
                  ]);
                },
              );

              test('then main is your own commit.', () {
                expect(tip, yours);
              });

              test('then S80 stays passed, to land again.', () {
                expect(unit.status, UnitStatus.passed);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that waits for a gate, and S80 passed in round 1,',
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
            final gate = await Process.run('mkfifo', ['$scripts/gate']);
            if (gate.exitCode != 0) throw StateError('${gate.stderr}');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: touch $scripts/started; read go < $scripts/gate
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            repository = world.repositoryOf(coordinator);
          });

          group(
            'when you land it, and its check ends once it has waited at the gate,',
            () {
              late List<bool> busy;

              setUpAll(() async {
                final work = world.units.worktrees.work;
                busy = [work.busyIn(repository)];
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await until(
                  () => File('$scripts/started').existsSync(),
                  within: const Duration(seconds: 30),
                );
                busy.add(work.busyIn(repository));
                await File('$scripts/gate').writeAsString('go\n');
                await world.units.lands;
                busy.add(work.busyIn(repository));
              });

              test(
                'then the server\'s work in its repository holds the land while its check waits, and none before or after it, so a rename of its project waits for it.',
                () {
                  expect(busy, [false, true, false]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with an after-land script that prints "the build broke" and fails with exit 2, S80 passed in round 1, and S81 queued for server-implementer to start after S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String remote;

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
            remote = await world.remoteOf(coordinator);
            final scripts = await scratchFolder('land');
            await File(
              '$scripts/after.sh',
            ).writeAsString('echo "the build broke" >&2\nexit 2\n');
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/after.sh
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              afterLand: 'S80',
              brief: briefOf('S81', 'Next'),
            );
          });

          group('when you land it,', () {
            late String repository;
            late String tip;
            late List<String> wake;
            late String remoteTip;
            late TeamUnit unit;
            late TeamUnit next;
            late UnitLand land;

            setUpAll(() async {
              repository = world.repositoryOf(coordinator);
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              land = (await world.landsOf(coordinator)).single;
              tip = await world.git(repository, ['rev-parse', 'main']);
              wake = await world.lineIn(coordinator, 'unit S80 landed');
              remoteTip = await world.git(remote, ['rev-parse', 'main']);
              unit = await world.unitOf(coordinator, 'S80');
              next = await world.unitOf(coordinator, 'S81');
            });

            test(
              'then you are woken: S80 landed, its after-land script failed with exit 2, with its log, named by its land, S81 held, and its last line.',
              () {
                expect(wake, [
                  'unit S80 landed as ${tip.substring(0, 7)} · its after-land '
                      'script failed with exit 2 · its log '
                      '$repository/.ruddr/after-land-${land.key}.log · S81 '
                      'waits for its land, held: ruddr unit release S81',
                  'the build broke',
                ]);
              },
            );

            test('then S80 is landed.', () {
              expect(unit.status, UnitStatus.landed);
            });

            test('then S81 is held, to start once you release it.', () {
              expect(next.status, UnitStatus.held);
            });

            test('then the remote\'s main is the landed commit.', () {
              expect(remoteTip, tip);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and your own change to notes.txt staged in your tree,',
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            await File('$repository/notes.txt').writeAsString('first\nmine\n');
            await world.git(repository, ['add', 'notes.txt']);
          });

          group('when you land it,', () {
            late List<String> wake;
            late String tip;
            late String staged;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              wake = await world.lineIn(coordinator, 'unit S80 not landed');
              tip = await world.git(repository, ['rev-parse', 'main']);
              staged = await world.git(repository, ['show', ':notes.txt']);
            });

            test(
              'then you are woken: your index holds staged changes to its files, nothing committed, with the findings that give it back.',
              () {
                expect(wake, [
                  'unit S80 not landed: $repository\'s index holds staged '
                      'changes to its files, so nothing was committed: '
                      'commit or unstage them, then land again · ruddr unit '
                      'findings S80 gives it back',
                ]);
              },
            );

            test('then main stays where it was, your change staged.', () {
              expect((tip, staged), (before, 'first\nmine'));
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked under its guard by a command that notes where it ran as "project", and S80 passed in round 1,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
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
            scripts = await scratchFolder('land');
            await File('$scripts/guard.sh').writeAsString(
              'log=\$1; shift; printf "%s\\n" "\$log" >> $scripts/guarded.txt; '
              '"\$@" > "\$log" 2>&1\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    guard: sh $scripts/guard.sh
    check: echo "project \$(pwd -P)" >> $scripts/ran.txt
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            before = await world.git(world.repositoryOf(coordinator), [
              'rev-parse',
              'main',
            ]);
          });

          group(
            'when you land it with a check that notes where it ran as "land",',
            () {
              late String repository;
              late String worktree;
              late String guarded;
              late String ran;
              late String commit;
              late UnitLand land;

              setUpAll(() async {
                repository = world.repositoryOf(coordinator);
                await world.units.land(
                  coordinator.token,
                  ['S80'],
                  message: 'feat: Add S80\'s line',
                  check: 'echo "land \$(pwd -P)" >> $scripts/ran.txt',
                );
                await world.units.lands;
                land = (await world.landsOf(coordinator)).single;
                worktree =
                    '${Directory(repository).resolveSymbolicLinksSync()}'
                    '/.ruddr/land-${land.key}';
                guarded = await File('$scripts/guarded.txt').readAsString();
                ran = await File('$scripts/ran.txt').readAsString();
                commit = await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%s%n%P',
                  'main',
                ]);
              });

              test(
                'then the project\'s check ran, then yours, both in its one worktree.',
                () {
                  expect(ran, 'project $worktree\nland $worktree\n');
                },
              );

              test(
                'then its guard ran them once, given its log, named by its land.',
                () {
                  expect(guarded, '$repository/.ruddr/land-${land.key}.log\n');
                },
              );

              test('then main is one commit on, with its message.', () {
                expect(commit, 'feat: Add S80\'s line\n$before');
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that passes, and S80 passed in round 1,',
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
    check: "true"
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
          });

          group(
            'when you land it with a check that prints "yours failed" and fails with exit 4,',
            () {
              late List<String> wake;
              late String tip;
              late UnitLand land;

              setUpAll(() async {
                await world.units.land(
                  coordinator.token,
                  ['S80'],
                  message: 'feat: Add S80\'s line',
                  check: 'echo "yours failed"; exit 4',
                );
                await world.units.lands;
                land = (await world.landsOf(coordinator)).single;
                wake = await world.lineIn(
                  coordinator,
                  'unit S80 not landed',
                );
                tip = await world.git(repository, ['rev-parse', 'main']);
              });

              test(
                'then you are woken: its check failed with exit 4, nothing committed, with its log and its worktree, named by its land, the findings that give it back and its last line.',
                () {
                  expect(wake, [
                    'unit S80 not landed: its check failed with exit 4, so '
                        'nothing was committed · its log '
                        '$repository/.ruddr/land-${land.key}.log · its worktree '
                        '$repository/.ruddr/land-${land.key} · ruddr unit '
                        'findings S80 gives it back',
                    'yours failed',
                  ]);
                },
              );

              test('then main stays where it was.', () {
                expect(tip, before);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, S80 passed in round 1, and your tree\'s index locked by another git,',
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            repository = world.repositoryOf(coordinator);
            before = await world.git(repository, ['rev-parse', 'main']);
            final lock = File('$repository/.git/index.lock');
            await lock.writeAsString('');
            addTearDown(() => lock.delete());
          });

          group('when you land it,', () {
            late List<String> wake;
            late String tip;
            late String parent;
            late String index;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              wake = await world.lineIn(coordinator, 'unit S80 landed');
              tip = await world.git(repository, ['rev-parse', 'main']);
              parent = await world.git(repository, ['rev-parse', 'main^']);
              index = await world.git(repository, ['show', ':notes.txt']);
            });

            test(
              'then you are woken: S80 landed, but your index didn\'t take its files, with git\'s words.',
              () {
                expect(
                  wake.first,
                  'unit S80 landed as ${tip.substring(0, 7)}, but '
                  '$repository\'s index didn\'t take its files: git reset '
                  'them there',
                );
                expect(
                  wake.skip(1).join('\n'),
                  contains('index.lock\': File exists.'),
                );
              },
            );

            test('then main is one commit on.', () {
              expect(parent, before);
            });

            test('then your index keeps notes.txt as it was.', () {
              expect(index, 'first');
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with an after-land script that waits at a gate, S80 passed in round 1, and S81 queued for server-implementer to start after S80\'s land,',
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
            scripts = await scratchFolder('land');
            final gate = await Process.run('mkfifo', ['$scripts/gate']);
            if (gate.exitCode != 0) throw StateError('${gate.stderr}');
            await File(
              '$scripts/after.sh',
            ).writeAsString(
              'touch $scripts/started\nread go < $scripts/gate\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              afterLand: 'S80',
              brief: briefOf('S81', 'Next'),
            );
          });

          group(
            'when you land S80, its after-land script waiting at its gate,',
            () {
              late TeamUnit landed;
              late TeamUnit next;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await until(
                  () => File('$scripts/started').existsSync(),
                  within: const Duration(seconds: 30),
                );
                landed = await world.unitOf(coordinator, 'S80');
                next = await world.unitOf(coordinator, 'S81');
                await File('$scripts/gate').writeAsString('go\n');
                await world.units.lands;
              });

              test('then S80 is landed.', () {
                expect(landed.status, UnitStatus.landed);
              });

              test('then S81 still waits, queued and handed to no one.', () {
                expect((next.status, next.handedAt), (UnitStatus.queued, null));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with an after-land script that waits at a gate, S80 landing with its after-land script waiting there, and S81 queued for server-implementer to start after S80\'s land,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String scripts;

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
            scripts = await scratchFolder('land');
            final gate = await Process.run('mkfifo', ['$scripts/gate']);
            if (gate.exitCode != 0) throw StateError('${gate.stderr}');
            await File(
              '$scripts/after.sh',
            ).writeAsString(
              'touch $scripts/started\nread go < $scripts/gate\n',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    after: sh $scripts/after.sh
''');
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
            await world.units.pass(reviewer.token, 'S80');
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              afterLand: 'S80',
              brief: briefOf('S81', 'Next'),
            );
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await until(
              () => File('$scripts/started').existsSync(),
              within: const Duration(seconds: 30),
            );
          });

          group('when its after-land script ends,', () {
            late List<String> told;
            late TeamUnit next;

            setUpAll(() async {
              await File('$scripts/gate').writeAsString('go\n');
              await world.units.lands;
              told = await world.lineIn(implementer, 'unit S81 is yours');
              next = await world.unitOf(coordinator, 'S81');
            });

            test('then S81 is handed to server-implementer.', () {
              expect(next.status, UnitStatus.working);
              expect(told.first, startsWith('unit S81 is yours'));
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, and S80 in review in round 1,',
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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S80',
              round: 1,
            );
          });

          test(
            'when you land it, then it is refused: a land takes passed units.',
            () async {
              expect(
                await failureOf(
                  () => world.units.land(coordinator.token, [
                    'S80',
                  ], message: 'feat: Add S80\'s line'),
                ),
                agentError(
                  AgentErrorKind.invalid,
                  'S80 is in review, round 1: a land takes passed units',
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
