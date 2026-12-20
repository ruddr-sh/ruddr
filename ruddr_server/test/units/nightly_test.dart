import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A project's nightly (S473; lands-speed/p5 C, the owner, 2026-12-15):
/// "Lands keep the four folders and their speed. Every night, all 920
/// files run at projects' tip, in about 75 to 95 minutes. Their failures
/// become units by morning, each with the lands that came in since the
/// last clean night." At its time it runs its tests at its branch's tip,
/// in a worktree of its own, beside the checkers, so no land waits on it;
/// each failing file runs again by itself; it's clean only when each file
/// its files line listed passed whole in a json report (the ruling on
/// S473's round 3); at its end it wakes its coordinator with one line,
/// saying how long it took: clean, naming each file that passed alone, a
/// flake, and moving the last clean tip; or each listed file that didn't
/// pass whole, by the tests that failed of it or as not run, with the
/// lands since the last clean night, the clean tip kept. A night the
/// server missed runs at its next start, once.
void main() {
  withServerpod(
    'A project\'s nightly',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its nightly at 02:00 failing in test/a_test.dart, which fails again alone, and in test/b_test.dart, which passes alone, '
        'and its last clean night at main\'s tip, with S80 landed since, at 01:59,',
        () {
          late _Team team;
          late String clean;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _failingAB,
              rerun: _failsAPassesB,
              at: DateTime(2026, 12, 15, 1, 59),
            );
            clean = await team.tip();
            await team.cleanNightAt(clean, night: '2026-12-14');
            await team.landS80();
          });

          group('when 02:00 comes,', () {
            late List<String> wake;
            late List<NightlyRun> nights;
            late String tip;
            late String commit;

            setUpAll(() async {
              team.clock = DateTime(2026, 12, 15, 2);
              team.fireNightly();
              wake = await team.nightlyWake();
              nights = await team.world.nightsOf('app');
              tip = await team.tip();
              commit = tip;
            });

            test(
              'then you are woken with its line: it failed at main\'s tip, in 0 s, 1 of its 2 files not passing whole, each test that failed twice by its file, the file that passed alone, and S80 since the last clean night, by its commit (S473; lands-speed/p5 C).',
              () {
                final night = nights.last;
                expect(wake, [
                  'the nightly of app at ${tip.substring(0, 9)} failed, in '
                      '0 s: 1 of 2 files didn\'t pass whole · its log '
                      '${night.worktree}.log',
                  '- test/a_test.dart: Given a, then it holds.',
                  'passed alone, each a flake: test/b_test.dart',
                  'since the last clean night, at ${clean.substring(0, 9)}: '
                      'S80 as ${commit.substring(0, 9)}',
                ]);
              },
            );

            test(
              'then its night is of the 15th, at main\'s tip, ended and not clean, so the last clean tip stays the night before\'s (S473).',
              () {
                expect(
                  [
                    for (final night in nights)
                      (
                        night.night,
                        night.tip,
                        night.endedAt != null,
                        night.clean,
                      ),
                  ],
                  [
                    ('2026-12-14', clean, true, true),
                    ('2026-12-15', tip, true, false),
                  ],
                );
              },
            );

            test(
              'then its worktree is gone and its log stays beside it (S473).',
              () {
                final night = nights.last;
                expect(
                  (
                    worktree: Directory(night.worktree).existsSync(),
                    log: File('${night.worktree}.log').existsSync(),
                  ),
                  (worktree: false, log: true),
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 under a guard of its own that notes the name each run is given, failing in test/b_test.dart alone, which passes alone, at 01:59,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _failingB,
              rerun: _failsAPassesB,
              at: DateTime(2026, 12, 15, 1, 59),
              guarded: true,
            );
          });

          test(
            'when 02:00 comes, '
            'then its tests ran under its guard named as the nightly\'s tests, then test/b_test.dart\'s run alone named as their rerun, so it never sizes their whole run (S537).',
            () async {
              team.clock = DateTime(2026, 12, 15, 2);
              team.fireNightly();
              await team.nightlyWake();

              expect(
                File('${team.scripts}/guarded.txt').readAsLinesSync(),
                ['nightly nightly tests', 'nightly nightly rerun'],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 failing in test/b_test.dart alone, which passes alone, '
        'and its last clean night at main\'s tip, with S80 landed since, at 01:59,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _failingB,
              rerun: _failsAPassesB,
              at: DateTime(2026, 12, 15, 1, 59),
            );
            await team.cleanNightAt(await team.tip(), night: '2026-12-14');
            await team.landS80();
          });

          group('when 02:00 comes,', () {
            late List<String> wake;
            late List<NightlyRun> nights;
            late String tip;

            setUpAll(() async {
              team.clock = DateTime(2026, 12, 15, 2);
              team.fireNightly();
              wake = await team.nightlyWake();
              nights = await team.world.nightsOf('app');
              tip = await team.tip();
            });

            test(
              'then you are woken with its line: it\'s clean at main\'s tip, in 0 s, a file failed then passed alone, its log, naming the file, a flake (S473; S473\'s answer, 3 and 7).',
              () {
                expect(wake, [
                  'the nightly of app at ${tip.substring(0, 9)} is clean, in '
                      '0 s: 1 file failed, then passed alone · its log '
                      '${nights.last.worktree}.log',
                  'passed alone, each a flake: test/b_test.dart',
                ]);
              },
            );

            test(
              'then its night is clean at main\'s tip, which moves the last clean tip there (S473).',
              () {
                expect((nights.last.tip, nights.last.clean), (tip, true));
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 passing, which ran its night of the 14th, and S80 landed, at 01:00 on the 15th,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _passingAB,
              rerun: 'exit 0',
              at: DateTime(2026, 12, 15, 1),
            );
            await team.cleanNightAt(await team.tip(), night: '2026-12-14');
            await team.landS80();
          });

          group(
            'when the server is down past 02:00, starts at 09:00, then starts again at 10:00,',
            () {
              late List<String> nights;
              late List<String> wakes;

              setUpAll(() async {
                await team.world.restart(
                  whileDown: () async => team.clock = DateTime(2026, 12, 15, 9),
                );
                await team.nightlyWake();
                await team.world.restart(
                  whileDown: () async =>
                      team.clock = DateTime(2026, 12, 15, 10),
                );
                nights = [
                  for (final night in await team.world.nightsOf('app'))
                    night.night,
                ];
                wakes = [
                  for (final wake in await team.world.wakesOf(team.coordinator))
                    if (wake.startsWith('the nightly of app')) wake,
                ];
              });

              test(
                'then the missed night of the 15th ran at the start at 09:00, once, and the start at 10:00 ran none (S473).',
                () {
                  expect(
                    [nights, wakes.length],
                    [
                      ['2026-12-14', '2026-12-15'],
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
        'Given a team whose project app lands on main, its nightly at 02:00 whose tests run until a go file is there, and S80 passed, at 01:59,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('nightly');
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  'touch $scripts/started; '
                  'while [ ! -e $scripts/go ]; do sleep 0.1; done; '
                  '$_passingAB',
              rerun: 'exit 0',
              at: DateTime(2026, 12, 15, 1, 59),
            );
          });

          group(
            'when 02:00 comes, you land S80 while the night\'s tests run, and they end at 03:24,',
            () {
              late String landed;
              late bool running;
              late NightlyRun night;
              late List<String> wake;

              setUpAll(() async {
                team.clock = DateTime(2026, 12, 15, 2);
                team.fireNightly();
                await until(
                  File('$scripts/started').existsSync,
                  what: 'the night\'s tests started',
                );
                await team.landS80();
                landed = await team.landed();
                running =
                    (await team.world.nightsOf('app')).single.endedAt == null;
                team.clock = DateTime(2026, 12, 15, 3, 24);
                await File('$scripts/go').create();
                wake = await team.nightlyWake();
                night = (await team.world.nightsOf('app')).single;
              });

              test(
                'then S80 landed on main while the night still ran: no land waits on a nightly (S473; lands-speed/p5 C).',
                () {
                  expect(
                    (landed: landed, running: running),
                    (
                      landed: 'feat: Add S80',
                      running: true,
                    ),
                  );
                },
              );

              test(
                'then the night ended clean after it, at the tip it started from, main\'s before S80 (S473).',
                () {
                  expect((night.clean, night.tip), (true, team.before));
                },
              );

              test(
                'then its line says it\'s clean, in the 1 h 24 min from its start at 02:00 to its end at 03:24, and its log (S473; S473\'s answer, 7).',
                () {
                  expect(wake, [
                    'the nightly of app at ${team.before.substring(0, 9)} is '
                        'clean, in 1 h 24 min · its log ${night.worktree}.log',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 listing test/a_test.dart and test/units/land_pool_test.dart, whose tests pass test/a_test.dart whole, then stop as the units\' setup fails, with exit 1, before any units test runs, '
        'and its last clean night at main\'s tip, at 01:59,',
        () {
          late _Team team;
          late String clean;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: ['test/a_test.dart', 'test/units/land_pool_test.dart'],
              tests:
                  'pass test/a_test.dart; '
                  'echo "units.sh: npm error code EAI_AGAIN"; exit 1',
              rerun: 'exit 0',
              at: DateTime(2026, 12, 15, 1, 59),
            );
            clean = await team.tip();
            await team.cleanNightAt(clean, night: '2026-12-14');
          });

          group('when 02:00 comes,', () {
            late List<String> wake;
            late List<NightlyRun> nights;

            setUpAll(() async {
              team.clock = DateTime(2026, 12, 15, 2);
              team.fireNightly();
              wake = await team.nightlyWake();
              nights = await team.world.nightsOf('app');
            });

            test(
              'then you are woken with its line: it failed, 1 of its 2 files not passing whole, nothing having run again, and test/units/land_pool_test.dart not run (S473; the ruling on its round 3).',
              () {
                expect(wake.take(2), [
                  'the nightly of app at ${clean.substring(0, 9)} failed, in '
                      '0 s: 1 of 2 files didn\'t pass whole; nothing ran '
                      'again: their output names no failing test · its log '
                      '${nights.last.worktree}.log',
                  '- test/units/land_pool_test.dart: not run',
                ]);
              },
            );

            test(
              'then its night isn\'t clean, so the last clean tip stays the night before\'s (S473; the ruling on its round 3).',
              () {
                expect(
                  [for (final night in nights) (night.night, night.clean)],
                  [('2026-12-14', true), ('2026-12-15', false)],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its lands\' after-land script failing, its nightly at 02:00 failing in test/a_test.dart, which fails again alone, '
        'and its last clean night at main\'s tip, with S80 landed since, its branch moved and its after-land failed, at 01:59,',
        () {
          late _Team team;
          late String clean;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _failingA,
              rerun: _failsAPassesB,
              at: DateTime(2026, 12, 15, 1, 59),
              after: 'exit 1',
            );
            clean = await team.tip();
            await team.cleanNightAt(clean, night: '2026-12-14');
            await team.landS80();
          });

          test(
            'when 02:00 comes, '
            'then its line names S80 by its unit since the last clean night, as its land committed it (S473; S473\'s answer, 5).',
            () async {
              team.clock = DateTime(2026, 12, 15, 2);
              team.fireNightly();
              final wake = await team.nightlyWake();

              expect(
                wake.last,
                'since the last clean night, at ${clean.substring(0, 9)}: '
                'S80 as ${(await team.tip()).substring(0, 9)}',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 passing, which never ran a night, at 01:59 on the 15th,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _passingAB,
              rerun: 'exit 0',
              at: DateTime(2026, 12, 15, 1, 59),
            );
          });

          group('when the server is down past 02:00 and starts at 09:00,', () {
            late List<String> nights;
            late List<String> wakes;

            setUpAll(() async {
              await team.world.restart(
                whileDown: () async => team.clock = DateTime(2026, 12, 15, 9),
              );
              await untilDone(team.world.nightlies.settled, 'its look to end');
              nights = [
                for (final night in await team.world.nightsOf('app'))
                  night.night,
              ];
              wakes = [
                for (final wake in await team.world.wakesOf(team.coordinator))
                  if (wake.startsWith('the nightly of app')) wake,
              ];
            });

            test(
              'then no night ran at the start, nor woke you: a project\'s first night waits for its 02:00 (S473; S473\'s answer of 2026-12-16).',
              () {
                expect([nights, wakes], [isEmpty, isEmpty]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 whose tests note each start and run until a go file is there, at 01:59,',
        () {
          late _Team team;
          late String scripts;

          setUpAll(() async {
            scripts = await scratchFolder('nightly');
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  'echo started >> $scripts/started; '
                  'while [ ! -e $scripts/go ]; do sleep 0.1; done; '
                  '$_passingAB',
              rerun: 'exit 0',
              at: DateTime(2026, 12, 15, 1, 59),
            );
          });

          group(
            'when 02:00 comes, the server restarts at 02:30 while the night\'s tests run, and they end at 03:00,',
            () {
              late List<String> started;
              late List<NightlyRun> nights;
              late List<String> wakes;

              setUpAll(() async {
                team.clock = DateTime(2026, 12, 15, 2);
                team.fireNightly();
                await until(
                  File('$scripts/started').existsSync,
                  what: 'the night\'s tests started',
                );
                await team.world.restart(
                  whileDown: () async =>
                      team.clock = DateTime(2026, 12, 15, 2, 30),
                );
                team.clock = DateTime(2026, 12, 15, 3);
                await File('$scripts/go').create();
                await team.nightlyWake();
                started = await File('$scripts/started').readAsLines();
                nights = await team.world.nightsOf('app');
                wakes = [
                  for (final wake in await team.world.wakesOf(team.coordinator))
                    if (wake.startsWith('the nightly of app')) wake,
                ];
              });

              test(
                'then the restart took up the night under way: its tests ran once, its one night ended clean, and you were woken once (S473; S473\'s answer, 6).',
                () {
                  expect(
                    [
                      started.length,
                      nights.length,
                      nights.single.clean,
                      wakes.length,
                    ],
                    [1, 1, true, 1],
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

/// A team in project app, landing on main, whose nightly at 02:00 lists
/// [files], runs [tests], and [rerun] for a failing file, each a shell's
/// script that can call `pass` ([_pass]), and whose lands run [after] when
/// given; its clock at [at], its timers held (mechanics only).
Future<_Team> _teamOf(
  TestSessionBuilder sessionBuilder, {
  required List<String> files,
  required String tests,
  required String rerun,
  required DateTime at,
  String? after,
  bool guarded = false,
}) async {
  final scripts = await scratchFolder('nightly-scripts');
  File('$scripts/tests.sh').writeAsStringSync('$_pass\n$tests');
  File('$scripts/rerun.sh').writeAsStringSync('$_pass\n$rerun');
  if (after != null) File('$scripts/after.sh').writeAsStringSync(after);
  // A guard that notes the name each run is given, then runs it.
  if (guarded) {
    File('$scripts/guard.sh').writeAsStringSync(
      'shift; printf "%s\\n" "\$GUARD_KEY" >> $scripts/guarded.txt; "\$@"\n',
    );
  }
  final timers = HeldTimers();
  final clock = _Clock(at);
  final world = await UnitWorld.start(
    sessionBuilder,
    team:
        '''
$quietTeam
projects:
  app:
    branch: main${after == null ? '' : '\n    after: bash $scripts/after.sh'}
    nightly:
      at: '02:00'
      files: 'printf "%s\\n" ${files.join(' ')}'
      tests: 'bash $scripts/tests.sh'
      rerun: 'bash $scripts/rerun.sh "\$@"'${guarded ? '\n      guard: sh $scripts/guard.sh' : ''}
''',
    now: () => clock.now,
    timers: timers,
    nightly: true,
  );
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
  final team = _Team(
    world: world,
    coordinator: coordinator,
    repository: world.repositoryOf(coordinator),
    timers: timers,
    time: clock,
    scripts: scripts,
  );
  await world.passedWith(
    coordinator,
    implementer,
    reviewer,
    'S80',
    await world.patchWriting(coordinator, {'notes.txt': 'S80\n'}),
  );
  team.before = await team.tip();
  return team;
}

/// A team [_teamOf] made (mechanics only).
final class _Team {
  _Team({
    required this.world,
    required this.coordinator,
    required this.repository,
    required this.timers,
    required this.time,
    required this.scripts,
  });

  final UnitWorld world;
  final Teammate coordinator;
  final String repository;
  final HeldTimers timers;
  final _Clock time;

  /// The folder of its scripts, its guard's notes among them.
  final String scripts;

  /// The units' clock, which a test moves.
  DateTime get clock => time.now;
  set clock(DateTime now) => time.now = now;

  /// Main's tip before S80 landed.
  late String before;

  /// Main's tip now.
  Future<String> tip() => world.git(repository, ['rev-parse', 'main']);

  /// The subjects main holds since [before], oldest first.
  Future<String> landed() => world.git(repository, [
    'log',
    '--reverse',
    '--format=%s',
    '$before..main',
  ]);

  /// Lands S80, as `feat: Add S80`, and waits for its land to end.
  Future<void> landS80() async {
    await world.units.land(coordinator.token, [
      'S80',
    ], message: 'feat: Add S80');
    await world.units.lands;
  }

  /// A clean night of app's at [tip], its [night], ended an hour before the
  /// clock.
  Future<void> cleanNightAt(String tip, {required String night}) async {
    final at = clock.subtract(const Duration(hours: 1)).toUtc();
    await world.nightWas(
      NightlyRun(
        project: 'app',
        night: night,
        key: '0000000000000000',
        folder: repository,
        worktree: '$repository/.ruddr/nightly-0000000000000000',
        tip: tip,
        startedAt: at,
        endedAt: at,
        clean: true,
      ),
    );
  }

  /// Fires the nightly's look, set for the minute to 02:00.
  void fireNightly() => timers.fireFor(const Duration(minutes: 1));

  /// The lines of the nightly's last wake, once its look and its night
  /// ended.
  Future<List<String>> nightlyWake() async {
    await untilDone(world.nightlies.settled, 'the night to end');
    return [
      for (final wake in await world.wakesOf(coordinator))
        if (wake.startsWith('the nightly of app')) wake,
    ].last.split('\n');
  }
}

/// A clock a test moves (mechanics only).
final class _Clock {
  _Clock(this.now);

  DateTime now;
}

/// The files the nightly lists, as its files line prints them.
const _ab = ['test/a_test.dart', 'test/b_test.dart'];

/// A shell function, `pass`, that writes each file it's given into the
/// json report at `RUDDR_TESTS_REPORT` as passing whole, its one test
/// done, as dart test writes it (mechanics only).
const _pass = r'''
pass() {
  local id=0
  echo '{"protocolVersion":"0.1.2","type":"start","time":0}' >> "$RUDDR_TESTS_REPORT"
  for file in "$@"; do
    {
      echo "{\"suite\":{\"id\":$id,\"platform\":\"vm\",\"path\":\"$file\"},\"type\":\"suite\",\"time\":0}"
      echo "{\"group\":{\"id\":$((id + 1)),\"suiteID\":$id,\"parentID\":null,\"name\":\"\",\"testCount\":1},\"type\":\"group\",\"time\":0}"
      echo "{\"test\":{\"id\":$((id + 2)),\"name\":\"a test\",\"suiteID\":$id,\"groupIDs\":[$((id + 1))]},\"type\":\"testStart\",\"time\":0}"
      echo "{\"testID\":$((id + 2)),\"result\":\"success\",\"skipped\":false,\"hidden\":false,\"type\":\"testDone\",\"time\":0}"
    } >> "$RUDDR_TESTS_REPORT"
    id=$((id + 3))
  done
}
''';

/// Tests that pass test/a_test.dart and test/b_test.dart whole.
const _passingAB = 'pass test/a_test.dart test/b_test.dart';

/// Tests that print a failing test in test/a_test.dart and one in
/// test/b_test.dart, as dart test does, and fail with exit 1.
const _failingAB = '''
echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"
echo "00:01 +0 -2: test/b_test.dart: Given b, then it holds. [E]"
echo "00:02 +0 -2: Some tests failed."
exit 1
''';

/// Tests that print a failing test in test/a_test.dart, pass
/// test/b_test.dart whole, and fail.
const _failingA = '''
echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"
pass test/b_test.dart
echo "00:02 +1 -1: Some tests failed."
exit 1
''';

/// Tests that print a failing test in test/b_test.dart, pass
/// test/a_test.dart whole, and fail.
const _failingB = '''
echo "00:01 +0 -1: test/b_test.dart: Given b, then it holds. [E]"
pass test/a_test.dart
echo "00:02 +1 -1: Some tests failed."
exit 1
''';

/// A rerun of one file: test/a_test.dart fails again, any other passes
/// whole.
const _failsAPassesB = r'''
case "$1" in
  test/a_test.dart)
    echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"
    exit 1 ;;
  *) pass "$1" ;;
esac
''';
