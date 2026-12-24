@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';

import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/try_team.dart';

/// A try whose machine never got to its tests (S694), as its setup's
/// download failed or GitHub lost it: GitHub runs that machine once more, by
/// the rule a land's jobs have, and the member hears of it only when it
/// fails again, with the step that did. One GitHub cancelled, as past its
/// time, or whose tests failed, runs once.
void main() {
  withServerpod(
    'A try\'s machine that never got to its tests',
    (sessionBuilder, _) {
      group(
        'Given a try of server-implementer\'s on GitHub, its machine units 1 failed in its setup, as Flutter\'s download did twice, and its machine app 1 passed its 12 tests,',
        () {
          late TryTeam team;
          late int number;

          setUp(() async {
            team = await _team(sessionBuilder);
            number = await _asked(team);
            await team.runs(
              'try/server-implementer-$number',
              run: '73',
              jobs: {
                'deal': 'pass',
                'app 1': 'pass',
                'units 1': 'fail',
                'result': 'pass',
              },
              conclusion: 'success',
              failedSteps: {'units 1': 'Run ./.github/actions/setup'},
            );
            await team.gh.failedLogOf('73', _setupFailed);
            await team.gh.artifactOf('73', 'try-result', {
              'result.json': _without('units-1', tests: 12),
            });
          });

          test(
            'when a minute passes, '
            'then GitHub is asked to run its failed job again, and server-implementer is told nothing yet.',
            () async {
              await team.aMinutePasses();

              expect(team.gh.callsOf('run rerun'), [
                ['run', 'rerun', '73', '--failed'],
              ]);
              expect(
                await team.world.wakes.list(team.implementer.token),
                endsWith(' · wakes you once try $number ends'),
              );
            },
          );

          test(
            'when a minute passes, that machine passes its 30 tests as it runs again, and another minute passes, '
            'then server-implementer is told the try passed, and nothing of the first.',
            () async {
              await team.aMinutePasses();
              await team.gh.jobsOf('73', {
                'deal': 'pass',
                'app 1': 'pass',
                'units 1': 'pass',
                'result': 'pass',
              }, attempt: 2);
              await team.gh.artifactOf('73', 'try-result', {
                'result.json': passedWith(tests: 42),
              });
              await team.aMinutePasses();

              expect(await team.told(team.implementer), [
                matches(
                  '^wake w\\d+ · try $number passed · 42 tests · its report is '
                  'in .ruddr/scratch/tries/$number\$',
                ),
              ]);
            },
          );

          test(
            'when a minute passes, its setup fails so again, and another minute passes, '
            'then server-implementer is told the step that failed, with its last lines, and GitHub was asked once.',
            () async {
              await team.aMinutePasses();
              await team.gh.jobsOf(
                '73',
                {
                  'deal': 'pass',
                  'app 1': 'pass',
                  'units 1': 'fail',
                  'result': 'pass',
                },
                conclusion: 'success',
                attempt: 2,
                failedSteps: {'units 1': 'Run ./.github/actions/setup'},
              );
              await team.aMinutePasses();

              expect(await team.told(team.implementer), [
                matches(
                  '^wake w\\d+ · try $number failed · 12 tests ran, none '
                  'failing · its report is in .ruddr/scratch/tries/$number\n'
                  'units-1: its setup failed at Flutter fetched once more · '
                  'Set action inputs\n'
                  '  curl: \\(7\\) Failed to connect the second time\n'
                  '  Process completed with exit code 7.\$',
                ),
              ]);
              expect(team.gh.callsOf('run rerun'), hasLength(1));
            },
          );

          test(
            'when GitHub refuses to run it again as a minute passes, '
            'then server-implementer is told the step that failed at once.',
            () async {
              await team.gh.refusesReruns();
              await team.aMinutePasses();

              expect(
                (await team.told(team.implementer)).single,
                contains('\nunits-1: its setup failed at Flutter fetched once'),
              );
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub whose first job, its deal, failed in its setup, so that it ran nothing,',
        () {
          late TryTeam team;
          late int number;

          setUp(() async {
            team = await _team(sessionBuilder);
            number = await _asked(team);
            await team.runs(
              'try/server-implementer-$number',
              run: '77',
              jobs: {'deal': 'fail', 'result': 'pass'},
              conclusion: 'success',
              failedSteps: {'deal': 'Run ./.github/actions/dart'},
            );
            await team.gh.failedLogOf('77', _dealFailed);
            await team.gh.artifactOf('77', 'try-result', {
              'refused.txt': 'its deal ended before it said anything\n',
            });
          });

          test(
            'when a minute passes, its deal fails so again, and another minute passes, '
            'then server-implementer is told it ran nothing, and the step its deal failed at, with its last lines.',
            () async {
              await team.aMinutePasses();
              await team.gh.jobsOf(
                '77',
                {'deal': 'fail', 'result': 'pass'},
                conclusion: 'success',
                attempt: 2,
                failedSteps: {'deal': 'Run ./.github/actions/dart'},
              );
              await team.aMinutePasses();

              expect(await team.told(team.implementer), [
                matches(
                  '^wake w\\d+ · try $number ran nothing: its deal ended '
                  'before it said anything\n'
                  'deal: its setup failed at The server\'s packages\n'
                  '  Got socket error trying to find package serverpod at '
                  'https://pub.dev.\n'
                  '  Process completed with exit code 69.\$',
                ),
              ]);
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, its machine units 1 lost by GitHub, none of its steps failed,',
        () {
          late TryTeam team;
          late int number;

          setUp(() async {
            team = await _team(sessionBuilder);
            number = await _asked(team);
            await team.runs(
              'try/server-implementer-$number',
              run: '74',
              jobs: {'deal': 'pass', 'units 1': 'fail', 'result': 'pass'},
              conclusion: 'success',
              failedSteps: {'units 1': null},
            );
            await team.gh.artifactOf('74', 'try-result', {
              'result.json': _without('units-1', tests: 0),
            });
          });

          test(
            'when a minute passes, GitHub loses it again as it runs once more, and another minute passes, '
            'then server-implementer is told GitHub lost it, or it ran past its time.',
            () async {
              await team.aMinutePasses();
              await team.gh.jobsOf(
                '74',
                {'deal': 'pass', 'units 1': 'fail', 'result': 'pass'},
                conclusion: 'success',
                attempt: 2,
                failedSteps: {'units 1': null},
              );
              await team.aMinutePasses();

              expect(
                (await team.told(team.implementer)).single,
                endsWith(
                  '\nunits-1 didn\'t end: GitHub lost it, or it ran past its '
                  'time',
                ),
              );
              expect(team.gh.callsOf('run rerun'), hasLength(1));
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, its machine units 1 cancelled by GitHub, as past its time,',
        () {
          late TryTeam team;
          late int number;

          setUp(() async {
            team = await _team(sessionBuilder);
            number = await _asked(team);
            await team.runs(
              'try/server-implementer-$number',
              run: '75',
              jobs: {'deal': 'pass', 'units 1': 'cancel', 'result': 'pass'},
              conclusion: 'success',
            );
            await team.gh.artifactOf('75', 'try-result', {
              'result.json': _without('units-1', tests: 0),
            });
          });

          test(
            'when a minute passes, '
            'then it doesn\'t run again, and server-implementer is told GitHub lost it, or it ran past its time.',
            () async {
              await team.aMinutePasses();

              expect(team.gh.callsOf('run rerun'), isEmpty);
              expect(
                (await team.told(team.implementer)).single,
                endsWith(
                  '\nunits-1 didn\'t end: GitHub lost it, or it ran past its '
                  'time',
                ),
              );
            },
          );
        },
      );

      group(
        'Given a try of server-implementer\'s on GitHub, 1 of the 30 tests of its machine units 1 failed,',
        () {
          late TryTeam team;
          late int number;

          setUp(() async {
            team = await _team(sessionBuilder);
            number = await _asked(team);
            await team.runs(
              'try/server-implementer-$number',
              run: '76',
              jobs: {'deal': 'pass', 'units 1': 'pass', 'result': 'pass'},
            );
            await team.gh.artifactOf('76', 'try-result', {
              'result.json': jsonEncode({
                'passed': false,
                'tests': 30,
                'failed': [
                  {
                    'file': 'test/a_test.dart',
                    'name': 'Given a rail, then it shows.',
                    'words': 'Expected: exactly one rail',
                  },
                ],
                'unfinished': const <Object?>[],
                'outside': const <Object?>[],
              }),
            });
          });

          test(
            'when a minute passes, '
            'then it doesn\'t run again, and server-implementer is told of that test.',
            () async {
              await team.aMinutePasses();

              expect(team.gh.callsOf('run rerun'), isEmpty);
              expect(
                (await team.told(team.implementer)).single,
                contains('\ntest/a_test.dart · Given a rail, then it shows.'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A team whose project's tries run by `try.yml`, main holding it and one
/// test.
Future<TryTeam> _team(TestSessionBuilder sessionBuilder) => TryTeam.start(
  sessionBuilder,
  tries: 'tries: { workflow: try.yml, machines: 20 }',
  committed: const {
    '.github/workflows/try.yml': 'name: Try\n',
    'test/a_test.dart': 'a\n',
  },
);

/// Has server-implementer ask for a try of that test; returns its number.
Future<int> _asked(TryTeam team) async => numberIn(
  await team.world.tries.ask(
    team.implementer.token,
    await team.folder('lands'),
    ['test/a_test.dart'],
  ),
);

/// What a try leaves as its `result.json` when [machine] left no report and
/// the [tests] of the others passed.
String _without(String machine, {required int tests}) => jsonEncode({
  'passed': false,
  'tests': tests,
  'failed': const <Object?>[],
  'unfinished': [machine],
  'outside': const <Object?>[],
});

/// The log of units 1's setup as GitHub writes one: Flutter's download failed
/// in a step let to fail, then in the one that fetches it again, whose
/// failure ended the job; then its steps skipped, and each action's own
/// clean-up, which passes.
final _setupFailed = _log('units 1', [
  '##[group]Run ./.github/actions/setup',
  '##[endgroup]',
  '##[start-action display=Run subosito/flutter-action@65e5822;id=__self.flutter]',
  '##[start-action display=Set action inputs;id=__self.flutter.flutter-action]',
  r'##[group]Run $GITHUB_ACTION_PATH/setup.sh -p \',
  '##[endgroup]',
  'curl: (7) Failed to connect the first time',
  '##[error]Process completed with exit code 7.',
  '##[end-action id=__self.flutter.flutter-action;outcome=failure;conclusion=failure;duration_ms=3128]',
  '##[end-action id=__self.flutter;outcome=failure;conclusion=success;duration_ms=3471]',
  '##[start-action display=Flutter fetched once more;id=__self.again]',
  '##[start-action display=Set action inputs;id=__self.again.flutter-action]',
  r'##[group]Run $GITHUB_ACTION_PATH/setup.sh -p \',
  '\x1B[36;1m  -n \'3.44.4\' \\\x1B[0m',
  '##[endgroup]',
  'curl: (7) Failed to connect the second time',
  '##[error]Process completed with exit code 7.',
  '##[end-action id=__self.again.flutter-action;outcome=failure;conclusion=failure;duration_ms=3128]',
  '##[start-action display=Cache Flutter;id=__self.again.cache-flutter]',
  '##[end-action id=__self.again.cache-flutter;outcome=skipped;conclusion=skipped;duration_ms=0]',
  '##[end-action id=__self.again;outcome=failure;conclusion=failure;duration_ms=3471]',
  '##[start-action display=The packages;id=__self.__run_3]',
  '##[end-action id=__self.__run_3;outcome=skipped;conclusion=skipped;duration_ms=0]',
  'Post job cleanup.',
  '##[start-action display=Flutter fetched once more;id=__39867923-6ac4.again]',
  'Post job cleanup.',
  '##[end-action id=__39867923-6ac4.again;outcome=success;conclusion=success;duration_ms=9]',
  '##[start-action display=Run subosito/flutter-action@65e5822;id=__39867923-6ac4.flutter]',
  'Post job cleanup.',
  '##[end-action id=__39867923-6ac4.flutter;outcome=success;conclusion=success;duration_ms=13]',
  'Post job cleanup.',
  'Cleaning up orphan processes',
]);

/// The log of a try's deal, as GitHub writes one: the server's packages
/// couldn't be fetched, so its own step never ran.
final _dealFailed = _log('deal', [
  '##[group]Run ./.github/actions/dart',
  '##[endgroup]',
  '##[start-action display=Run dart-lang/setup-dart@cee4e44;id=__self.__dart-lang_setup-dart]',
  '##[group]Run dart-lang/setup-dart@cee4e44',
  '##[endgroup]',
  '##[end-action id=__self.__dart-lang_setup-dart;outcome=success;conclusion=success;duration_ms=11166]',
  '##[start-action display=The server\'s packages;id=__self.__run]',
  '##[group]Run dart pub get > /dev/null',
  '##[endgroup]',
  'Got socket error trying to find package serverpod at https://pub.dev.',
  '##[error]Process completed with exit code 69.',
  '##[end-action id=__self.__run;outcome=failure;conclusion=failure;duration_ms=5078]',
  'Post job cleanup.',
  'Cleaning up orphan processes',
]);

/// [lines] as gh gives those of [job]'s log.
String _log(String job, List<String> lines) => [
  for (final line in lines)
    '$job\tUNKNOWN STEP\t2026-12-24T10:22:44.9156564Z $line',
].join('\n');
