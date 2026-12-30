import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/team_runs.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/unit_world.dart';

/// A team's check that hangs is told, and can be stopped (S905): Ruddr ends
/// none by itself, as how long one takes is its project's. After an hour with
/// nothing new in its log its coordinator is woken, once, with which part it's
/// at, since when, and what stops it, and the land's row says so; a new line
/// takes that back. `ruddr unit land --stop` ends what a unit's land runs,
/// its check or its after-land script, and the land ends as one stopped, its
/// units passed still where nothing landed.
void main() {
  withServerpod(
    'A land\'s check that hangs',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, its part app\'s check waiting at a gate, '
        'and S80, writing app/s80.txt, landing, its check\'s last line said at 14:05,',
        () {
          late LandPool pool;
          late HeldTimers timers;
          late DateTime clock;
          late String log;

          setUp(() async {
            clock = DateTime(2026, 12, 7, 14, 5);
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: _appPart,
              timers: timers,
              now: () => clock,
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
              },
            );
            await pool.land('S80');
            await untilGated(pool.scripts, 1);
            log = '${(await pool.landOf('S80')).worktree}.log';
            await _untilTimed(timers, TeamRuns.quietAfter);
            await File(log).setLastModified(clock);
          });

          group('when it says nothing new till 15:05,', () {
            setUp(() async {
              clock = DateTime(2026, 12, 7, 15, 5);
              timers.fireFor(TeamRuns.quietAfter);
              await _untilTimed(timers, TeamRuns.lookEvery);
            });

            test(
              'then you are woken once, with its part, since when, its log and what stops it (S905).',
              () async {
                expect(await _quietWakes(pool), [
                  'unit S80 waits on its check, which says nothing new since '
                      '14:05, in the app part\'s check · its log $log · if it '
                      'hangs, ruddr unit land --stop S80 ends it',
                ]);
              },
            );

            test(
              'then its row in your land queue says so, since 14:05 (S905).',
              () {
                expect(_quietSince(pool), DateTime(2026, 12, 7, 14, 5).toUtc());
              },
            );
          });

          group(
            'when it says nothing new till 15:05, then a line at 15:06,',
            () {
              setUp(() async {
                clock = DateTime(2026, 12, 7, 15, 5);
                timers.fireFor(TeamRuns.quietAfter);
                await _untilTimed(timers, TeamRuns.lookEvery);
                clock = DateTime(2026, 12, 7, 15, 6);
                await File(log).setLastModified(clock);
                timers.fireFor(TeamRuns.lookEvery);
                await _untilTimed(timers, TeamRuns.quietAfter);
              });

              test(
                'then your wake, not told yet, is taken back (S905).',
                () async {
                  expect(await _quietWakes(pool), isEmpty);
                },
              );

              test('then its row says so no more (S905).', () {
                expect(_quietSince(pool), null);
              });
            },
          );

          group('when you stop it,', () {
            late String line;
            late List<String> wakes;

            setUp(() async {
              line = await pool.world.units.stopLand(
                pool.coordinator.token,
                'S80',
              );
              await pool.world.units.lands;
              wakes = await pool.world.wakesButRestsOf(pool.coordinator);
            });

            test('then its call says its check stopped (S905).', () {
              expect(line, 'S80 · its check stopped');
            });

            test(
              'then you are woken with a land whose check was stopped, never one that failed (S905).',
              () {
                expect(
                  wakes.last,
                  'unit S80 not landed: its check was stopped, so nothing was '
                  'committed · its log $log · its worktree '
                  '${log.substring(0, log.length - '.log'.length)} · '
                  'ruddr unit findings S80 gives it back',
                );
              },
            );

            test(
              'then main holds nothing of it, and S80 is passed still (S905).',
              () async {
                final unit = await pool.world.unitOf(pool.coordinator, 'S80');

                expect(await pool.landed(), isEmpty);
                expect(unit.status, UnitStatus.passed);
              },
            );

            test(
              'then S80, landed again, lands as its next check passes (S905).',
              () async {
                await pool.land('S80');
                await pool.passUntilLanded(['S80'], said: 1);

                expect(await pool.landed(), ['feat: Add S80']);
              },
            );
          });

          test(
            'when the server stops and starts again, and you stop it, '
            'then it isn\'t landed, as its check was stopped (S905).',
            () async {
              await pool.world.restart();
              await _untilTimed(timers, TeamRuns.quietAfter);
              final line = await _stops(pool, 'S80');
              await pool.world.units.lands;

              expect(line, 'S80 · its check stopped');
              expect(
                (await pool.world.wakesButRestsOf(pool.coordinator)).last,
                startsWith('unit S80 not landed: its check was stopped'),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its check passing, its after-land script starting a program in a session of its own, then waiting at a gate, '
        'and S80, landed as a commit of its own, its after-land script waiting there,',
        () {
          late LandPool pool;
          late String commit;
          late String program;

          setUp(() async {
            final timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    check: 'true'
    after: bash $scripts/after.sh
''',
              timers: timers,
              now: () => DateTime(2026, 12, 7, 14, 5),
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
              },
            );
            await Directory(pool.afters).create();
            await File('${pool.scripts}/after.sh').writeAsString(
              'setsid sleep 600 &\n'
              'echo \$! > ${pool.afters}/program\n'
              '${ownGateCheck(pool.afters, 'after')}\n',
            );
            await pool.land('S80');
            await untilGated(pool.afters, 1);
            // Its gate may come before the server waits for the script, and only
            // then does a stop reach it.
            await _untilTimed(timers, TeamRuns.quietAfter);
            program = File(
              '${pool.afters}/program',
            ).readAsStringSync().trim();
            addTearDown(
              () => Process.killPid(int.parse(program), ProcessSignal.sigkill),
            );
            commit = await pool.world.git(pool.repository, [
              'rev-parse',
              'main',
            ]);
          });

          test(
            'when you stop it, '
            'then S80 stays landed, nothing the script started runs, and you are woken with it stopped (S905).',
            () async {
              final line = await pool.world.units.stopLand(
                pool.coordinator.token,
                'S80',
              );
              await pool.world.units.lands;

              expect(line, 'S80 · its after-land script stopped');
              expect(runs(program), isFalse);
              expect(await pool.landed(), ['feat: Add S80']);
              expect(
                (await pool.world.wakesButRestsOf(pool.coordinator)).last,
                startsWith(
                  'unit S80 landed as ${commit.substring(0, 7)} · its '
                  'after-land script was stopped · its log ',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, its part app\'s check waiting at a gate, '
        'and S80 landing, its check waiting there, S81 queued behind it, and S82 passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            pool = await LandPool.start(
              sessionBuilder,
              projects: _appPart,
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'app/s82.txt': 'S82\n'},
              },
            );
            await pool.land('S80');
            await untilGated(pool.scripts, 1);
            await pool.land('S81');
          });

          test(
            'when you stop S81\'s land, '
            'then it\'s refused, as it waits its turn, with what takes it out (S905).',
            () async {
              expect(
                await _stops(pool, 'S81'),
                'refused: S81 waits its turn, and nothing of its land runs: '
                'ruddr unit move S81 --out takes it out of the land queue',
              );
            },
          );

          test(
            'when you stop S82\'s land, '
            'then it\'s refused, as no land of it runs (S905).',
            () async {
              expect(
                await _stops(pool, 'S82'),
                'refused: S82 is passed, round 1, and no land of it runs',
              );
            },
          );

          test(
            'when you stop the nightly, which the project hasn\'t, '
            'then it\'s refused, as none runs (S905).',
            () async {
              expect(
                await _stops(pool, 'nightly'),
                'refused: no nightly of app runs now',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A project app that lands on main, a part app of it, of app/, whose check
/// waits at a gate of its own in [scripts] (mechanics only).
String _appPart(String scripts) =>
    '''
projects:
  app:
    branch: main
    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
''';

/// Waits until a look at a run's log is timed for [after] (mechanics only).
Future<void> _untilTimed(HeldTimers timers, Duration after) => until(
  () => timers.running.contains(after),
  what: 'the next look at its log, after $after',
);

/// The wakes of [pool]'s coordinator that say a check says nothing new
/// (mechanics only).
Future<List<String>> _quietWakes(LandPool pool) async => [
  for (final wake in await pool.world.wakesOf(pool.coordinator))
    if (wake.contains('nothing new')) wake,
];

/// Since when the one land of [pool]'s queue says its check says nothing new
/// (mechanics only).
DateTime? _quietSince(LandPool pool) =>
    pool.world.units.stateLandsOf(pool.coordinator.chatId).single.quietSince;

/// The line `ruddr unit land --stop [named]` prints, or its refusal
/// (mechanics only).
Future<String> _stops(LandPool pool, String named) => pool.world.units
    .stopLand(pool.coordinator.token, named)
    .onError<AgentException>((error, _) => 'refused: ${error.message}');
