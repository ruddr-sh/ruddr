import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A unit's land (S80; design page 10, The land; S227): `ruddr unit land`
/// lands passed units on their project's branch, a commit each, as the
/// team's settings' `projects` give it, and returns at once while the land
/// runs on: the check, the project's then its parts' that the patches
/// touch, under the project's guard in a scratch worktree with their
/// patches applied; the commits, on the branch's tip now, the project's
/// check run again where it moved meanwhile, and their patches applied
/// again on it (S280); the push; and the project's after-land script,
/// handed each commit and its unit; then the units that start after its
/// land. A check
/// that fails gives its unit back to its member; any other failure wakes
/// the coordinator, and once committed holds those units; a land that
/// passes wakes it for nothing.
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
              wakes = await world.wakesButRestsOf(coordinator);
              staged = await world.git(repository, [
                'diff',
                '--cached',
                '--name-only',
              ]);
            });

            test(
              'then it prints that S80 lands on main now.',
              () {
                expect(printed, 'S80 · landing on main now');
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

            test(
              'then nothing but its pass woke you, beside its implementer\'s rests (S439).',
              () {
                expect(wakes, [startsWith('unit S80 passed, round 1')]);
              },
            );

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
            late List<String> findings;
            late String tip;
            late TeamUnit unit;
            late String log;
            late UnitLand land;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80\'s line');
              await world.units.lands;
              wake = await world.lineIn(coordinator, 'unit S80 went back');
              findings = await world.lineIn(implementer, 'unit S80 findings');
              tip = await world.git(repository, ['rev-parse', 'main']);
              unit = await world.unitOf(coordinator, 'S80');
              land = (await world.landsOf(coordinator)).single;
              log = await File(
                '$repository/.ruddr/land-${land.key}.log',
              ).readAsString();
            });

            test(
              'then you are woken: S80 went back to its member, the project\'s check failed with exit 3, with its log and its worktree, named by its land, and its last line (S469).',
              () {
                expect(wake, [
                  'unit S80 went back to server-implementer, round 1: the '
                      'project\'s check failed with exit 3 · its log '
                      '$repository/.ruddr/land-${land.key}.log · its worktree '
                      '$repository/.ruddr/land-${land.key}',
                  'notes are short',
                ]);
              },
            );

            test(
              'then server-implementer gets its findings, round 1, from ruddr: a blocker, the step that failed on main at its tip, and its failing lines (S469).',
              () {
                expect(findings, [
                  'unit S80 findings, round 1, from ruddr · fix them, then '
                      'ruddr unit done S80 --patch <file>',
                  'blocker: the project\'s check failed with exit 3 on main at '
                      '${before.substring(0, 7)} · its log '
                      '$repository/.ruddr/land-${land.key}.log · its worktree '
                      '$repository/.ruddr/land-${land.key}',
                  'notes are short',
                ]);
              },
            );

            test('then main stays where it was.', () {
              expect(tip, before);
            });

            test('then S80 is its member\'s to fix.', () {
              expect(unit.status, UnitStatus.fixing);
            });

            test(
              'then its log holds what the check printed, between the lines that say its step (S469).',
              () {
                expect(
                  log,
                  'ruddr-land-${land.key}: step 0 starts - check\n'
                  'notes are short\n'
                  'ruddr-land-${land.key}: step 0 exit 3\n',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, checked by a command that notes each start and waits for a gate, and S80 passed in round 1,',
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
    check: echo start >> $scripts/started; read go < $scripts/gate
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
            'when you land it, your own commit moves main while its check waits, and its check passes, then again,',
            () {
              late String yours;
              late List<String> since;
              late int checks;
              late TeamUnit unit;

              setUpAll(() async {
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
                await until(
                  () => File('$scripts/started').existsSync(),
                );
                await File('$repository/other.txt').writeAsString('other\n');
                await world.git(repository, ['add', 'other.txt']);
                await world.git(repository, ['commit', '-q', '-m', 'Other']);
                yours = await world.git(repository, ['rev-parse', 'main']);
                await File('$scripts/gate').writeAsString('go\n');
                await until(
                  () => File('$scripts/started').readAsLinesSync().length == 2,
                  what: 'its check again',
                );
                await File('$scripts/gate').writeAsString('go\n');
                await world.units.lands;
                checks = File('$scripts/started').readAsLinesSync().length;
                since = (await world.git(repository, [
                  'log',
                  '--reverse',
                  '--format=%s',
                  '$yours..main',
                ])).split('\n');
                unit = await world.unitOf(coordinator, 'S80');
              });

              test(
                'then S80 checked its project\'s check again on your own commit, which that check reads, and landed on it: main is S80\'s commit after yours.',
                () {
                  expect(
                    [since, checks],
                    [
                      ['feat: Add S80\'s line'],
                      2,
                    ],
                  );
                },
              );

              test('then S80 is landed.', () {
                expect(unit.status, UnitStatus.landed);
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
        'Given a team whose project app lands on main, checked under its guard by a command that notes where it ran as "project", with a part notes, of notes.txt, checked by one that notes it as "notes", and a part other, of other/, checked by one that notes it as "other", and S80, which writes notes.txt, passed in round 1,',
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
    parts:
      notes:
        paths: [notes.txt]
        check: echo "notes \$(pwd -P)" >> $scripts/ran.txt
      other:
        paths: [other/]
        check: echo "other \$(pwd -P)" >> $scripts/ran.txt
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
            'when you land it,',
            () {
              late String repository;
              late String worktree;
              late String guarded;
              late String ran;
              late String commit;
              late UnitLand land;

              setUpAll(() async {
                repository = world.repositoryOf(coordinator);
                await world.units.land(coordinator.token, [
                  'S80',
                ], message: 'feat: Add S80\'s line');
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
                'then the project\'s check ran, then the notes part\'s, both in its one worktree, and the other part\'s didn\'t.',
                () {
                  expect(ran, 'project $worktree\nnotes $worktree\n');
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
