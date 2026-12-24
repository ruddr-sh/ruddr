import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/job_flakes.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_pulls.dart';
import 'support/setup_logs.dart';
import 'support/stand_in_gh.dart' show StandInGh;

/// What a land by pull request makes of a job on GitHub that says nothing of
/// its unit (S619; SPEC §19, *A check that fails on tests alone*): a test
/// that failed there, then passed as its job ran it once more, never sends
/// the unit back, and you hear of it as its run is read; and a job that
/// failed with none of its checks run, as on a download or a machine GitHub
/// lost, runs once more before its failure counts.
void main() {
  withServerpod(
    'A land by pull request whose CI met a flake or a lost job',
    (sessionBuilder, _) {
      /// S80 of a team whose project app lands on main, passed, landed by
      /// pull request, its pull request open.
      Future<PullLands> landing() async {
        final lands = await PullLands.start(
          sessionBuilder,
          projects: (_) => _onMain,
          passed: {
            'S80': {'server/s80.txt': 'S80\n'},
          },
        );
        await lands.land('S80');
        return lands;
      }

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 61 passed, its job app 8 of 19 keeping the flake of test/shell/a_test.dart\'s "a note", which said "no note yet", and its first run\'s output,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
              'app 8 of 19': 'pass',
              'checks': 'pass',
            }, run: '61');
            await lands.gh.artifactOf('61', 'flakes-app-8', {
              jobFlakesFile: jobFlakesText([
                (
                  part: 'app',
                  file: 'ruddr_flutter/test/shell/a_test.dart',
                  name: 'a note',
                  lines: '00:01 +0 -1: a note [E]\n  no note yet',
                ),
              ]),
              jobFirstRunFile: 'the first run\n',
            });
          });

          group('when a minute passes,', () {
            late String? landed;
            late UnitLand land;
            late List<String> wakes;

            setUpAll(() async {
              await lands.aMinutePasses();
              landed = await lands.landedAs('S80');
              land = await lands.pool.landOf('S80');
              wakes = [
                for (final wake in await lands.pool.world.wakesOf(
                  lands.pool.coordinator,
                ))
                  if (wake.startsWith('flake in the land of S80')) wake,
              ];
            });

            test('then S80 landed (S619; lands-speed/p3 A).', () async {
              expect(landed, isNotNull);
            });

            test(
              'then you were woken once with the flake: its test, its first failure and where its first run\'s log is (S619).',
              () {
                expect(wakes, [
                  'flake in the land of S80: the app part\'s '
                      'ruddr_flutter/test/shell/a_test.dart, "a note", failed, '
                      'then passed as its tests ran once more in their '
                      'company, so the land went on · its first run\'s log '
                      '${land.flakes!.single.log}\n'
                      '00:01 +0 -1: a note [E]\n'
                      '  no note yet',
                ]);
              },
            );

            test('then that log holds its first run\'s output (S619).', () {
              expect(
                File(land.flakes!.single.log).readAsStringSync(),
                'the first run\n',
              );
            });
          });
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 62 passed, its job app 8 of 19 keeping a flake, '
        'and GitHub unreachable for the next read of its artifacts,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'app 8 of 19': 'pass',
            }, run: '62');
            await lands.gh.artifactOf('62', 'flakes-app-8', _aFlake);
            await lands.gh.artifactsFailOnce();
          });

          group('when two minutes pass, one after the other,', () {
            late String? afterOne;
            late String? afterTwo;
            late List<String> wakes;

            setUpAll(() async {
              await lands.aMinutePasses();
              afterOne = await lands.landedAs('S80');
              await lands.aMinutePasses();
              afterTwo = await lands.landedAs('S80');
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
            });

            test(
              'then S80 lands once they\'re read, never before, so no flake goes untold (S619).',
              () {
                expect((afterOne, afterTwo != null), (null, true));
              },
            );

            test('then you were woken with the flake (S619).', () {
              expect(
                wakes.where((wake) => wake.startsWith('flake in the land of')),
                hasLength(1),
              );
            });
          });
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 64 passed, its job app 8 of 19 keeping a flake of 100 MB, on a slow connection,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'app 8 of 19': 'pass',
            }, run: '64');
            await lands.gh.artifactOf('64', 'flakes-app-8', _aFlake);
            await lands.gh.sizeOf('64', 'flakes-app-8', 100 * 1024 * 1024);
            await lands.gh.downloadsWait();
          });

          group('when its flake comes after more than two minutes,', () {
            late String? landed;
            late List<String> wakes;

            setUpAll(() async {
              lands.aMinuteTicks();
              await lands.gh.downloadsStarted(1);
              lands.timers.fireFor(const Duration(minutes: 2));
              await lands.gh.downloadsCome();
              await lands.pool.world.units.lands;
              await lands.pool.world.units.steps;
              landed = await lands.landedAs('S80');
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
            });

            test('then S80 lands, its flake asked for once (L590).', () {
              expect(
                (landed != null, lands.gh.callsOf('run download').length),
                (true, 1),
              );
            });

            test('then you were woken with the flake (L590).', () {
              expect(
                wakes.where((wake) => wake.startsWith('flake in the land of')),
                hasLength(1),
              );
            });
          });
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 63 failed in its job server 1 of 4\'s tests, its job app 8 of 19 keeping a flake,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'app 8 of 19': 'pass',
              'server 1 of 4': 'fail',
            }, run: '63');
            await lands.gh.artifactOf('63', 'flakes-app-8', _aFlake);
            await lands.gh.failedLogOf('63', _failedTests('server 1 of 4'));
          });

          group('when a minute passes,', () {
            late TeamUnit unit;
            late List<String> wakes;

            setUpAll(() async {
              await lands.aMinutePasses();
              unit = await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              );
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
            });

            test('then S80 went back to its member (S619).', () {
              expect(unit.status, UnitStatus.fixing);
            });

            test('then you were woken with the flake all the same (S619).', () {
              expect(
                wakes.where((wake) => wake.startsWith('flake in the land of')),
                hasLength(1),
              );
            });

            test('then GitHub was asked to run nothing again (S619).', () {
              expect(lands.gh.callsOf('run rerun'), isEmpty);
            });
          });
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 64 failed in its job app 3 of 19\'s setup, its other jobs passed,',
        () {
          late PullLands lands;
          late String head;

          setUpAll(() async {
            lands = await landing();
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(
              head,
              {'app 3 of 19': 'fail', 'app 4 of 19': 'pass', 'checks': 'fail'},
              run: '64',
              failedSteps: {'app 3 of 19': 'Run ./.github/actions/setup'},
            );
            await lands.gh.failedLogOf('64', _failedSetup('app 3 of 19'));
          });

          group(
            'when a minute passes, and, its second attempt passed, another,',
            () {
              late List<List<String>> asked;
              late LandPhase meanwhile;
              late String? landed;

              setUpAll(() async {
                await lands.aMinutePasses();
                asked = lands.gh.callsOf('run rerun');
                meanwhile = (await lands.pool.landOf('S80')).phase;
                await lands.gh.checksOn(
                  head,
                  {
                    'app 3 of 19': 'pass',
                    'app 4 of 19': 'pass',
                    'checks': 'pass',
                  },
                  run: '64',
                  attempt: 2,
                );
                await lands.aMinutePasses();
                landed = await lands.landedAs('S80');
              });

              test(
                'then GitHub was asked to run the run\'s failed jobs once more, S80\'s land waiting (S619).',
                () {
                  expect(
                    [asked, meanwhile],
                    [
                      [
                        ['run', 'rerun', '64', '--failed'],
                      ],
                      LandPhase.queued,
                    ],
                  );
                },
              );

              test('then S80 landed (S619).', () {
                expect(landed, isNotNull);
              });
            },
          );
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 65 failed in its job app 3 of 19\'s setup on its second attempt,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(
              await lands.headOf('unit/S80'),
              {'app 3 of 19': 'fail'},
              run: '65',
              attempt: 2,
              failedSteps: {'app 3 of 19': 'Run ./.github/actions/setup'},
            );
            await lands.gh.failedLogOf('65', setupFailedLog('app 3 of 19'));
          });

          group('when a minute passes,', () {
            late TeamUnit unit;
            late String findings;

            setUpAll(() async {
              await lands.aMinutePasses();
              final world = lands.pool.world;
              unit = await world.unitOf(lands.pool.coordinator, 'S80');
              findings = (await world.units.findingsOf(unit)).last.text!;
            });

            test(
              'then S80 went back to its member, nothing asked to run again (S619).',
              () {
                expect(
                  [unit.status, lands.gh.callsOf('run rerun')],
                  [UnitStatus.fixing, isEmpty],
                );
              },
            );

            test(
              'then its findings give the step of its setup that failed, with that step\'s lines, after their first line (S721).',
              () {
                expect(findings.split('\n').skip(1).toList(), [
                  'app 3 of 19: its setup failed at Flutter fetched once more '
                      '· Set action inputs',
                  'curl: (7) Failed to connect the second time',
                  'Process completed with exit code 7.',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 66 failed as GitHub lost its job app 3 of 19, none of its steps failed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(
              await lands.headOf('unit/S80'),
              {'app 3 of 19': 'fail'},
              run: '66',
              failedSteps: {'app 3 of 19': null},
            );
          });

          group('when a minute passes,', () {
            late List<List<String>> asked;

            setUpAll(() async {
              await lands.aMinutePasses();
              asked = lands.gh.callsOf('run rerun');
            });

            test(
              'then GitHub was asked to run the lost job once more (S619).',
              () {
                expect(asked, [
                  ['run', 'rerun', '66', '--failed'],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given S80, passed, landed by pull request, '
        'and whose CI\'s run 67 failed in its job app 3 of 19\'s setup and in its job server 1 of 4\'s tests,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await landing();
            await lands.gh.checksOn(
              await lands.headOf('unit/S80'),
              {'app 3 of 19': 'fail', 'server 1 of 4': 'fail'},
              run: '67',
              failedSteps: {'app 3 of 19': 'Run ./.github/actions/setup'},
            );
            await lands.gh.failedLogOf(
              '67',
              '${_failedSetup('app 3 of 19')}\n${_failedTests('server 1 of 4')}',
            );
          });

          group('when a minute passes,', () {
            late TeamUnit unit;

            setUpAll(() async {
              await lands.aMinutePasses();
              unit = await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              );
            });

            test(
              'then S80 went back to its member at once, as its tests failed, nothing asked to run again (S619).',
              () {
                expect(
                  [unit.status, lands.gh.callsOf('run rerun')],
                  [UnitStatus.fixing, isEmpty],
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

/// The settings' `projects:` of a team whose project app lands on main,
/// pushed to its remote as main.
const _onMain = '''
projects:
  app:
    branch: main
    push: [main]
''';

/// The files of a job's artifact that keeps one flake.
final _aFlake = {
  jobFlakesFile: jobFlakesText([
    (
      part: 'app',
      file: 'ruddr_flutter/test/shell/a_test.dart',
      name: 'a note',
      lines: '00:01 +0 -1: a note [E]\n  no note yet',
    ),
  ]),
  jobFirstRunFile: 'the first run\n',
};

/// The log of job [job], whose tests failed.
String _failedTests(String job) => StandInGh.logLine(
  job,
  'Its tests',
  '##[error]Process completed with exit code 1.',
  first: true,
);

/// The log of job [job], whose setup's download failed.
String _failedSetup(String job) => StandInGh.logLine(
  job,
  'Run ./.github/actions/setup',
  'curl: (56) Recv failure: Connection reset by peer',
  first: true,
);
