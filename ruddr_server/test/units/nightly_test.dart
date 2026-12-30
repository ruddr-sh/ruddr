import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/nightly.dart';
import 'package:ruddr_server/src/units/team_runs.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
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
/// lands since it last passed, those that touch what it reads first, twenty
/// at most (S807), the clean tip kept. One whose files couldn't start, as
/// GitHub refused them, didn't run, which it says once (S807). A night the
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
              'then you are woken with its line: it failed at main\'s tip, in 0 s, 1 of its 2 files not passing whole, each test that failed twice by its file, the file that passed alone, and S80 since that file last passed, by its commit (S473; lands-speed/p5 C; S807).',
              () {
                final night = nights.last;
                expect(wake, [
                  'the nightly of app at ${tip.substring(0, 9)} failed, in '
                      '0 s: 1 of 2 files didn\'t pass whole · its log '
                      '${night.worktree}.log',
                  '- test/a_test.dart: Given a, then it holds.',
                  'passed alone, each a flake: test/b_test.dart',
                  'since test/a_test.dart last passed, at '
                      '${clean.substring(0, 9)}: '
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
        'Given a team on Linux whose project app lands on main, its nightly at 02:00 passing every file, at 01:30 on the 15th,',
        () {
          late SleepingClock clock;
          late _Team team;

          setUpAll(() async {
            clock = SleepingClock.linux(DateTime(2026, 12, 15, 1, 30))
              ..isTheServers();
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: 'pass test/a_test.dart; pass test/b_test.dart',
              rerun: 'exit 1',
              at: clock.now(),
              sleeping: clock,
            );
          });

          group(
            'when the computer sleeps from 01:40 on the 15th to 08:02, and runs a minute,',
            () {
              late List<String> nights;
              late List<String> wake;

              setUpAll(() async {
                await clock.runsFor(const Duration(minutes: 10));
                await clock.sleepsFor(const Duration(hours: 6, minutes: 22));
                await clock.runsFor(const Duration(minutes: 1));
                wake = await team.nightlyWake();
                nights = [
                  for (final night in await team.world.nightsOf('app'))
                    night.night,
                ];
              });

              test('then the 15th\'s night runs, once (S866).', () {
                expect(nights, ['2026-12-15']);
              });

              test(
                'then its line says it was due at 02:00 and run at 08:03 (S866).',
                () {
                  expect(
                    wake.first,
                    endsWith(' · due at 02:00, run at 08:03'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 saying its first test runs, then nothing more, '
        'and its night of the 15th under way, that line said at 02:00,',
        () {
          late _Team team;
          late String log;
          late String tip;

          setUp(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: 'echo "test/a_test.dart runs"; sleep 600',
              rerun: 'exit 1',
              at: DateTime(2026, 12, 15, 1, 59),
            );
            tip = await team.tip();
            team.clock = DateTime(2026, 12, 15, 2);
            team.fireNightly();
            await until(
              () async => (await team.world.nightsOf('app')).isNotEmpty,
              what: 'its night',
            );
            log = '${(await team.world.nightsOf('app')).single.worktree}.log';
            await until(
              () =>
                  File(log).existsSync() &&
                  File(log).readAsStringSync().contains('a_test.dart runs') &&
                  team.timers.running.contains(TeamRuns.quietAfter),
              what: 'its tests to run',
            );
            await File(log).setLastModified(team.clock);
          });

          test(
            'when an hour passes, '
            'then you are told it says nothing new since 02:00, and what stops it (S905).',
            () async {
              addTearDown(
                () => team.world.units.stopLand(
                  team.coordinator.token,
                  'nightly',
                ),
              );
              team.clock = DateTime(2026, 12, 15, 3);
              team.timers.fireFor(TeamRuns.quietAfter);
              await until(
                () => team.timers.running.contains(TeamRuns.lookEvery),
                what: 'its log looked at',
              );

              expect(await team.nightlyWakes(), [
                'the nightly of app at ${tip.substring(0, 9)} says nothing new '
                    'since 02:00 · its log $log · if it hangs, ruddr unit '
                    'land --stop nightly ends it',
              ]);
            },
          );

          test(
            'when you stop it, '
            'then you are woken with it stopped, never red, and the last clean tip stays (S905).',
            () async {
              final line = await team.world.units.stopLand(
                team.coordinator.token,
                'nightly',
              );

              expect(line, 'the nightly of app · stopped');
              expect(await team.nightlyWake(), [
                'the nightly of app at ${tip.substring(0, 9)} was stopped: '
                    'the last clean tip stays · its log $log',
              ]);
              expect((await team.world.nightsOf('app')).single.clean, isFalse);
            },
          );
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
        'Given a team whose project app lands on main, its nightly at 02:00 whose tests pass, a file\'s report saying what an agent\'s new version changed on the first night alone, at 01:59 on the 15th,',
        () {
          late _Team team;

          setUpAll(() async {
            final met = File('${await scratchFolder('nightly')}/met');
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  '$_passingAB; '
                  '[ -e ${met.path} ] || changed test/a_test.dart "Claude 2.1.999: tide. CHANGED: ebb on 2.1.358"; '
                  'touch ${met.path}',
              rerun: 'exit 1',
              at: DateTime(2026, 12, 15, 1, 59),
            );
          });

          group('when 02:00 comes on the 15th and on the 16th,', () {
            late List<List<String>> told;
            late List<NightlyRun> nights;

            setUpAll(() async {
              await team.nightOf(15);
              await team.nightOf(16);
              told = [
                for (final wake in await team.nightlyWakes()) wake.split('\n'),
              ];
              nights = await team.world.nightsOf('app');
            });

            test(
              'then the 15th\'s wakes you with its line, clean, and what changed below it (S917).',
              () {
                expect(told[0], [
                  'the nightly of app at ${team.before.substring(0, 9)} is '
                      'clean, in 0s · its log ${nights[0].worktree}.log',
                  'Claude 2.1.999: tide. CHANGED: ebb on 2.1.358',
                ]);
              },
            );

            test(
              'then the 16th\'s wakes you with its line alone, as nothing changed (S917).',
              () {
                expect(told[1], [
                  'the nightly of app at ${team.before.substring(0, 9)} is '
                      'clean, in 0s · its log ${nights[1].worktree}.log',
                ]);
              },
            );
          });
        },
      );

      test(
        'Given a team whose project app lands on main, its nightly at 02:00 failing in test/a_test.dart, whose report says two things an agent\'s new version changed, and again as it fails alone, at 01:59, '
        'when 02:00 comes, '
        'then you are woken with what failed, and below it each change once (S917).',
        () async {
          const changes =
              'changed test/a_test.dart "Codex 0.999.0: tide. CHANGED: ebb on 0.180.0"; '
              'changed test/a_test.dart "Codex 0.999.0: ferry. CHANGED: none on 0.180.0"';
          final team = await _teamOf(
            sessionBuilder,
            files: _ab,
            tests: '$changes; $_failingA',
            rerun: '$changes; $_failsAPassesB',
            at: DateTime(2026, 12, 15, 1, 59),
          );

          await team.nightOf(15);

          final night = (await team.world.nightsOf('app')).single;
          expect((await team.nightlyWakes()).single.split('\n'), [
            'the nightly of app at ${team.before.substring(0, 9)} failed, in '
                '0s: 1 of 2 files didn\'t pass whole · its log '
                '${night.worktree}.log',
            '- test/a_test.dart: Given a, then it holds.',
            'no night before it saw test/a_test.dart pass',
            'Codex 0.999.0: tide. CHANGED: ebb on 0.180.0',
            'Codex 0.999.0: ferry. CHANGED: none on 0.180.0',
          ]);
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
            'then its line names S80 by its unit since the file last passed, as its land committed it (S473; S473\'s answer, 5).',
            () async {
              team.clock = DateTime(2026, 12, 15, 2);
              team.fireNightly();
              final wake = await team.nightlyWake();

              expect(
                wake.last,
                'since test/a_test.dart last passed, at '
                '${clean.substring(0, 9)}: '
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

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 passing test/a_test.dart, GitHub refusing the machines of test/b_test.dart, as Actions has been disabled for the repository, at 01:59 on the 15th,',
        () {
          late _Team team;
          late File allowed;

          setUpAll(() async {
            allowed = File('${await scratchFolder('nightly')}/allowed');
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  'pass test/a_test.dart; '
                  '[ ! -e ${allowed.path} ] || { pass test/b_test.dart; exit 0; }; '
                  'unstarted test/b_test.dart "GitHub refused it (Actions has been disabled for this repository)"; '
                  'exit 1',
              rerun: 'exit 1',
              at: DateTime(2026, 12, 15, 1, 59),
            );
          });

          group(
            'when 02:00 comes on the 15th and on the 16th, GitHub allows them for the 17th\'s, and refuses them again for the 18th\'s,',
            () {
              late List<List<String>> told;
              late List<NightlyRun> nights;

              setUpAll(() async {
                told = [];
                for (final day in [15, 16, 17, 18]) {
                  if (day == 17) allowed.createSync();
                  if (day == 18) allowed.deleteSync();
                  await team.nightOf(day);
                  told.add(await team.nightlyWakes());
                }
                nights = await team.world.nightsOf('app');
              });

              test(
                'then the 15th\'s wakes you with one line: it didn\'t run, as GitHub refused it, in GitHub\'s words, its other file passed (S807).',
                () {
                  expect(told[0], [
                    'the nightly of app didn\'t run: GitHub refused it '
                        '(Actions has been disabled for this repository) · '
                        'its other file passed · said once, till that changes '
                        '· its log ${nights[0].worktree}.log',
                  ]);
                },
              );

              test(
                'then the 16th\'s, refused for the same reason, wakes nobody (S807).',
                () {
                  expect(told[1], told[0]);
                },
              );

              test('then the 17th\'s, which ran, says it\'s clean (S807).', () {
                expect(told[2].skip(told[1].length), [
                  'the nightly of app at ${team.before.substring(0, 9)} is '
                      'clean, in 0 s · its log ${nights[2].worktree}.log',
                ]);
              });

              test(
                'then the 18th\'s says again that GitHub refused it, as a night ran since (S807).',
                () {
                  expect(told[3].skip(told[2].length), [
                    startsWith(
                      'the nightly of app didn\'t run: GitHub refused it ',
                    ),
                  ]);
                },
              );

              test(
                'then each of them ended, and the 17th\'s alone is clean, the last clean tip (S807).',
                () {
                  expect(
                    [
                      for (final night in nights)
                        (night.night, night.endedAt != null, night.clean),
                    ],
                    [
                      ('2026-12-15', true, false),
                      ('2026-12-16', true, false),
                      ('2026-12-17', true, true),
                      ('2026-12-18', true, false),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, and its nightly of the 15th, which GitHub refused, as Actions has been disabled for the repository,',
        () {
          late _Team team;
          late File why;

          setUp(() async {
            why = File('${await scratchFolder('nightly')}/why')
              ..writeAsStringSync(
                'GitHub refused it (Actions has been disabled for this repository)',
              );
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  'for file in test/a_test.dart test/b_test.dart; do '
                  'unstarted "\$file" "\$(cat ${why.path})"; done; '
                  // What an agent's new version changed, on a night that met it.
                  '[ ! -e ${why.path}.changed ] || '
                  'changed test/a_test.dart "Claude 2.1.999: tide. CHANGED: ebb on 2.1.358"; '
                  // A flake here, on a night that has one.
                  '[ ! -e ${why.path}.flake ] || '
                  'echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; '
                  'exit 1',
              // It fails again alone, on a night that says so.
              rerun:
                  '[ ! -e ${why.path}.broken ] || { '
                  'echo "00:01 +0 -1: \$1: Given a, then it holds. [E]"; exit 1; }; '
                  'pass "\$1"',
              at: DateTime(2026, 12, 15, 1, 59),
            );
            await team.nightOf(15);
          });

          test(
            'when GitHub refuses the 16th\'s as the repository is locked, '
            'then you are woken again, with that (S807).',
            () async {
              why.writeAsStringSync(
                'GitHub refused it (This repository is locked)',
              );
              await team.nightOf(16);

              expect(
                (await team.nightlyWakes()).skip(1),
                [
                  startsWith(
                    'the nightly of app didn\'t run: GitHub refused it (This '
                    'repository is locked) · said once, till that changes · ',
                  ),
                ],
              );
            },
          );

          test(
            'when GitHub refuses the 16th\'s for the same reason, and test/a_test.dart, run here, fails and then passes alone, '
            'then you are woken with that flake alone (S807).',
            () async {
              File('${why.path}.flake').createSync();
              await team.nightOf(16);

              final night = (await team.world.nightsOf('app')).last;
              expect(
                (await team.nightlyWakes()).skip(1),
                [
                  'the nightly of app at ${team.before.substring(0, 9)}: '
                      '1 file failed, then passed alone · '
                      'its log ${night.worktree}.log\n'
                      'passed alone, each a flake: test/a_test.dart',
                ],
              );
            },
          );

          test(
            'when GitHub refuses the 16th\'s for the same reason, and test/a_test.dart\'s report says what an agent\'s new version changed, '
            'then you are woken with that, the reason not said again (S917).',
            () async {
              File('${why.path}.changed').createSync();
              await team.nightOf(16);

              final night = (await team.world.nightsOf('app')).last;
              expect(
                (await team.nightlyWakes()).skip(1),
                [
                  'the nightly of app at ${team.before.substring(0, 9)} didn\'t '
                      'run, for the reason said · its log '
                      '${night.worktree}.log\n'
                      'Claude 2.1.999: tide. CHANGED: ebb on 2.1.358',
                ],
              );
            },
          );

          test(
            'when GitHub refuses the 16th\'s and the 17th\'s for the same reason, and test/a_test.dart, run here, fails on the 16th, alone too, '
            'then the 16th\'s alone wakes you, and says the other file didn\'t run, for the reason said (S807).',
            () async {
              final here = [
                for (final how in ['flake', 'broken'])
                  File('${why.path}.$how')..createSync(),
              ];
              await team.nightOf(16);
              for (final file in here) {
                file.deleteSync();
              }
              await team.nightOf(17);

              final night = (await team.world.nightsOf('app'))[1];
              expect(
                (await team.nightlyWakes()).skip(1),
                [
                  'the nightly of app at ${team.before.substring(0, 9)} '
                      'failed, in 0 s: 1 of 2 files didn\'t pass whole; '
                      '1 didn\'t run, for the reason said · '
                      'its log ${night.worktree}.log\n'
                      '- test/a_test.dart: Given a, then it holds.\n'
                      'no night before it saw test/a_test.dart pass',
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 failing in test/a_test.dart, which fails again alone, GitHub refusing the machines of test/b_test.dart, and no night before it, at 01:59,',
        () {
          late _Team team;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  'unstarted test/b_test.dart "GitHub refused it (Actions has been disabled for this repository)"; '
                  'echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; '
                  'exit 1',
              rerun: _failsAPassesB,
              at: DateTime(2026, 12, 15, 1, 59),
            );
          });

          test(
            'when 02:00 comes, '
            'then you are woken with a red night that names test/a_test.dart alone as failing, and says that the other didn\'t run, and why (S807).',
            () async {
              await team.nightOf(15);

              final night = (await team.world.nightsOf('app')).single;
              expect(await team.nightlyWake(), [
                'the nightly of app at ${team.before.substring(0, 9)} failed, '
                    'in 0 s: 1 of 2 files didn\'t pass whole; 1 didn\'t run: '
                    'GitHub refused it (Actions has been disabled for this '
                    'repository) · its log ${night.worktree}.log',
                '- test/a_test.dart: Given a, then it holds.',
                'no night before it saw test/a_test.dart pass',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 listing github/server_test.dart, a run that stands for the server\'s test files, '
        'and its last clean night before "Adds a buoy", '
        'and its night of the 14th failing in that run\'s test/b_test.dart alone, '
        'and "Adds a tide", "Names the tide" and "Drops a buoy" on main since,',
        () {
          late _Team team;
          late File broken;
          late String clean;
          late List<String> commits;

          setUpAll(() async {
            broken = File('${await scratchFolder('nightly')}/broken');
            final tests =
                'echo "+9 -1: github/server_test.dart: test/b_test.dart: Given b, then it holds. [E]"; '
                '[ ! -e ${broken.path} ] || '
                'echo "+9 -2: github/server_test.dart: test/a_test.dart: Given a, then it holds. [E]"; '
                'exit 1';
            team = await _teamOf(
              sessionBuilder,
              files: ['github/server_test.dart'],
              tests: tests,
              rerun: tests,
              at: DateTime(2026, 12, 14, 1, 59),
            );
            clean = await team.tip();
            await team.cleanNightAt(clean, night: '2026-12-13');
            final before = await team.commits(['Adds a buoy']);
            await team.nightOf(14);
            commits = [
              ...before,
              ...await team.commits([
                'Adds a tide',
                'Names the tide',
                'Drops a buoy',
              ]),
            ];
          });

          test(
            'when test/a_test.dart fails there too on the 15th, '
            'then its line names both files, and what came in since each last passed: the three for test/a_test.dart, and all four for test/b_test.dart (S807).',
            () async {
              broken.createSync();
              await team.nightOf(15);

              final [buoy, tide, named, dropped] = [
                for (final commit in commits) commit.substring(0, 9),
              ];
              expect((await team.nightlyWake()).skip(1), [
                '- test/b_test.dart, in github/server_test.dart: Given b, then it holds.',
                '- test/a_test.dart, in github/server_test.dart: Given a, then it holds.',
                'since test/a_test.dart last passed, at $buoy: '
                    '$tide Adds a tide; $named Names the tide; '
                    '$dropped Drops a buoy',
                'since test/b_test.dart last passed, at '
                    '${clean.substring(0, 9)}: '
                    '$buoy Adds a buoy; $tide Adds a tide; '
                    '$named Names the tide; $dropped Drops a buoy',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00 running each test file it holds, and its last clean night of the 13th, which held test/b_test.dart alone,',
        () {
          late _Team team;
          late File broken;
          late String clean;

          setUp(() async {
            broken = File('${await scratchFolder('nightly')}/broken');
            team = await _teamOf(
              sessionBuilder,
              files: ['test/*_test.dart'],
              tests:
                  'if [ -e ${broken.path} ]; then '
                  'echo "00:01 +0 -1: test/b_test.dart: Given b, then it holds. [E]"; '
                  'else pass test/b_test.dart; fi; '
                  '[ ! -e test/c_test.dart ] || '
                  'echo "00:01 +0 -2: test/c_test.dart: Given c, then it holds. [E]"; '
                  'exit 1',
              rerun:
                  'echo "00:01 +0 -1: \$1: Given it, then it holds. [E]"; exit 1',
              at: DateTime(2026, 12, 14, 1, 59),
            );
            [clean] = await team.commits(
              ['Starts the notes'],
              writing: {
                1: {'test/b_test.dart': '\n'},
              },
            );
            await team.cleanNightAt(clean, night: '2026-12-13');
          });

          test(
            'when "Adds a tide" brings test/c_test.dart, "Names the tide" lands, and test/c_test.dart fails on its first night, '
            'then its line says it came in after the clean night, and names both (S807).',
            () async {
              final [adds, names] = await team.commits(
                ['Adds a tide', 'Names the tide'],
                writing: {
                  1: {'test/c_test.dart': '\n'},
                },
              );
              await team.nightOf(14);

              expect((await team.nightlyWake()).skip(1), [
                '- test/c_test.dart: Given it, then it holds.',
                'test/c_test.dart came in after the night at '
                    '${clean.substring(0, 9)}: '
                    '${adds.substring(0, 9)} Adds a tide; '
                    '${names.substring(0, 9)} Names the tide',
              ]);
            },
          );

          test(
            'when "Adds a buoy" lands, the 14th\'s night fails in test/b_test.dart, "Adds a tide" brings test/c_test.dart, and it fails on its first night, '
            'then its line says it came in after the 14th\'s, and names "Adds a tide" alone (S807).',
            () async {
              final [buoy] = await team.commits(['Adds a buoy']);
              broken.createSync();
              await team.nightOf(14);
              broken.deleteSync();
              final [tide] = await team.commits(
                ['Adds a tide'],
                writing: {
                  1: {'test/c_test.dart': '\n'},
                },
              );
              await team.nightOf(15);

              expect((await team.nightlyWake()).skip(1), [
                '- test/c_test.dart: Given it, then it holds.',
                'test/c_test.dart came in after the night at '
                    '${buoy.substring(0, 9)}: '
                    '${tide.substring(0, 9)} Adds a tide',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its nightly at 02:00, its last clean night of the 13th, "Breaks the buoy" since, which changes test/b_test.dart, '
        'and its night of the 14th failing in that file alone, '
        'and 25 lands on main since that change neither of its files,',
        () {
          late _Team team;
          late File broken;
          late String clean;
          late String breaks;
          late List<String> commits;

          setUpAll(() async {
            broken = File('${await scratchFolder('nightly')}/broken');
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests:
                  'if [ -e ${broken.path} ]; then '
                  'echo "00:01 +0 -1: test/a_test.dart: Given a, then it holds. [E]"; '
                  'else pass test/a_test.dart; fi; '
                  'echo "00:01 +0 -2: test/b_test.dart: Given b, then it holds. [E]"; '
                  'exit 1',
              rerun:
                  'echo "00:01 +0 -1: \$1: Given it, then it holds. [E]"; exit 1',
              at: DateTime(2026, 12, 14, 1, 59),
            );
            [clean] = await team.commits(
              ['Starts the notes'],
              writing: {
                1: {'test/a_test.dart': '\n', 'test/b_test.dart': '\n'},
              },
            );
            await team.cleanNightAt(clean, night: '2026-12-13');
            [breaks] = await team.commits(
              ['Breaks the buoy'],
              writing: {
                1: {'test/b_test.dart': '//\n'},
              },
            );
            await team.nightOf(14);
            commits = await team.commits([
              for (var land = 1; land <= 25; land++) 'Land $land',
            ]);
          });

          test(
            'when test/a_test.dart fails too on the 15th, '
            'then its line names twenty lands, "Breaks the buoy" first of those since test/b_test.dart last passed, and counts the rest of each (S807).',
            () async {
              broken.createSync();
              await team.nightOf(15);

              String sinceAt(String tip, List<String> named, int more) =>
                  '${tip.substring(0, 9)}: ${named.join('; ')}; '
                  'and $more more: git -C \'${team.repository}\' log '
                  '--oneline ${tip.substring(0, 9)}..'
                  '${commits.last.substring(0, 9)}';
              List<String> first(int lands) => [
                for (final (index, commit) in commits.take(lands).indexed)
                  '${commit.substring(0, 9)} Land ${index + 1}',
              ];
              expect((await team.nightlyWake()).skip(3), [
                'since test/a_test.dart last passed, at '
                    '${sinceAt(breaks, first(10), 15)}',
                'since test/b_test.dart last passed, at '
                    '${sinceAt(clean, ['${breaks.substring(0, 9)} Breaks the buoy', ...first(9)], 16)}',
              ]);
            },
          );
        },
      );

      group(
        'Given a team whose project app, in a folder with a space in its name, lands on main, its nightly at 02:00 failing in test/a_test.dart, which takes lib/notes.dart through its support, and opens test/notes.json, '
        'and 400 lands since its last clean night, of which the 380th changes test/notes.json, the 390th lib/notes.dart and the 395th test/a_test.dart itself, at 01:59,',
        () {
          late _Team team;
          late String clean;
          late List<String> commits;

          setUpAll(() async {
            team = await _teamOf(
              sessionBuilder,
              files: _ab,
              tests: _failingA,
              rerun: _failsAPassesB,
              at: DateTime(2026, 12, 15, 1, 59),
              folder: 'My projects',
            );
            [clean] = await team.commits(
              ['Starts the notes'],
              writing: {
                1: {
                  'pubspec.yaml': 'name: app\n',
                  'lib/notes.dart': 'const notes = 0;\n',
                  'test/support/notes.dart':
                      "import 'package:app/notes.dart';\n",
                  'test/notes.json': '[]\n',
                  'test/a_test.dart': _opensNotes,
                },
              },
            );
            await team.cleanNightAt(clean, night: '2026-12-14');
            commits = await team.commits(
              [for (var land = 1; land <= 400; land++) 'Land $land'],
              writing: {
                380: {'test/notes.json': '[1]\n'},
                390: {'lib/notes.dart': 'const notes = 1;\n'},
                395: {'test/a_test.dart': '$_opensNotes//\n'},
              },
            );
          });

          test(
            'when 02:00 comes, '
            'then its line names twenty of them, the 395th, the 380th and the 390th first, and counts the other 380, with the command that lists all 400 (S807).',
            () async {
              await team.nightOf(15);

              final line = (await team.nightlyWake()).last;
              final named = [
                for (final land in [
                  395,
                  380,
                  390,
                  for (var land = 1; land <= 17; land++) land,
                ])
                  '${commits[land - 1].substring(0, 9)} Land $land',
              ];
              final from = clean.substring(0, 9);
              final to = commits.last.substring(0, 9);
              final lists =
                  "git -C '${team.repository}' log --oneline $from..$to";
              final all = await Process.run('bash', ['-c', lists]);
              expect(
                [line, const LineSplitter().convert('${all.stdout}').length],
                [
                  'since test/a_test.dart last passed, at $from: '
                      '${named.join('; ')}; and 380 more: $lists',
                  400,
                ],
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
/// given; its clock at [at], its timers held, its repository in a [folder]
/// of its own when given (mechanics only).
Future<_Team> _teamOf(
  TestSessionBuilder sessionBuilder, {
  required List<String> files,
  required String tests,
  required String rerun,
  required DateTime at,
  String? after,
  bool guarded = false,
  String folder = '',
  SleepingClock? sleeping,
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
    now: sleeping?.now ?? () => clock.now,
    timers: sleeping == null ? timers : null,
    nightly: true,
  );
  final coordinator = await world.coordinator(folder: folder);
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

  /// The night of December [day]: its 02:00 comes, its look runs, as the
  /// server looks again, and it ends.
  Future<void> nightOf(int day) async {
    clock = DateTime(2026, 12, day, 2);
    timers.fireWithin(Nightlies.lookEvery);
    await untilDone(world.nightlies.settled, 'the night to end');
  }

  /// The nightly's wakes so far, each whole.
  Future<List<String>> nightlyWakes() async => [
    for (final wake in await world.wakesOf(coordinator))
      if (wake.startsWith('the nightly of app')) wake,
  ];

  /// The lines of the nightly's last wake, once its look and its night
  /// ended.
  Future<List<String>> nightlyWake() async {
    await untilDone(world.nightlies.settled, 'the night to end');
    return (await nightlyWakes()).last.split('\n');
  }

  /// Commits on main, one after another, each with its subject of
  /// [subjects], the first numbered 1: one [writing] gives files for
  /// changes those, each other nothing. Returns them, oldest first.
  Future<List<String>> commits(
    List<String> subjects, {
    Map<int, Map<String, String>> writing = const {},
  }) async {
    final from = await tip();
    String data(String text) => 'data ${utf8.encode(text).length}\n$text\n';
    final git = await Process.start('git', [
      '-C',
      repository,
      'fast-import',
      '--quiet',
    ]);
    git.stdin.write(
      [
        for (final (index, subject) in subjects.indexed) ...[
          'commit refs/heads/main\n',
          'committer You <you@example.com> ${1797300000 + index} +0000\n',
          data(subject),
          if (index == 0) 'from $from\n',
          for (final MapEntry(key: path, value: text)
              in (writing[index + 1] ?? const <String, String>{}).entries)
            'M 100644 inline $path\n${data(text)}',
        ],
      ].join(),
    );
    unawaited(git.stdin.close());
    if (await untilDone(git.exitCode, 'git fast-import') != 0) {
      throw StateError('git fast-import failed');
    }
    return (await world.git(repository, [
      'log',
      '--reverse',
      '--format=%H',
      '$from..main',
    ])).split('\n');
  }
}

/// A clock a test moves (mechanics only).
final class _Clock {
  _Clock(this.now);

  DateTime now;
}

/// The files the nightly lists, as its files line prints them.
const _ab = ['test/a_test.dart', 'test/b_test.dart'];

/// The text of a test that takes its support, and opens test/notes.json by
/// its path, as a test reads its fixture.
const _opensNotes = '''
import 'dart:io';
import 'support/notes.dart';
final notes = File('test/notes.json').readAsStringSync();
''';

/// Three shell functions: `pass`, that writes each file it's given into the
/// json report at `RUDDR_TESTS_REPORT` as passing whole, its one test
/// done, as dart test writes it; and `unstarted`, that writes there that
/// the file it's given couldn't start, and why, as tool/github_night.dart
/// does; and `changed`, that writes there what the file it's given says
/// changed, as tool/ci/nightly.sh does (mechanics only).
const _pass = r'''
changed() {
  echo "{\"type\":\"changed\",\"path\":\"$1\",\"what\":\"$2\"}" >> "$RUDDR_TESTS_REPORT"
}
unstarted() {
  echo "{\"type\":\"unstarted\",\"path\":\"$1\",\"why\":\"$2\"}" >> "$RUDDR_TESTS_REPORT"
}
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
