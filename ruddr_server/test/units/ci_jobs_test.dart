import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/job_flakes.dart'
    show jobFlakesPrefix, jobStepsEnvironment;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart' show YamlList, YamlMap;

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart';
import 'support/app_suite.dart';
import 'support/server_suite.dart';
import 'support/workflow_steps.dart';

/// The CI's jobs (S399; .github/workflows/ci.yml, tool/ci/): each runs its
/// part's check as team.yaml has it, and fails rather than leave a part or
/// a test out.
void main() {
  /// The repository's file at [path], from its root.
  String inRepository(String path) => '${Directory.current.parent.path}/$path';

  /// The app's own Chromium for its tests, as they start it (L547).
  String appsChromium() => File(
    inRepository('ruddr_flutter/test/support/chromium.dart'),
  ).readAsStringSync();

  /// What [suite]'s scripts run with in a job whose own environment is
  /// this run's, [suite]'s and [job]'s: what ci_tests.dart gives a part's
  /// script under the land's steps, as tool/ci/tests.sh runs it (L547).
  Map<String, String> asTheJobGives(
    AppSuite suite,
    Map<String, String> job,
  ) => jobStepsEnvironment({
    ...Platform.environment,
    ...suite.environment,
    ...job,
  });

  test(
    'Given an app checkout whose test folders are there but test/theme, and Flutter and Dart that note each call, '
    'when the app\'s CI job 3 of 8 runs, '
    'then it fails, and Flutter runs no test (S399).',
    () async {
      final checkout = await scratchFolder('checkout');
      copyExecutable(
        inRepository('tool/ci/app.sh'),
        '$checkout/tool/ci/app.sh',
      );
      copyExecutable(
        inRepository('tool/ci/fetch.sh'),
        '$checkout/tool/ci/fetch.sh',
      );
      await Directory('$checkout/ruddr_client').create();
      for (final folder in [
        'shell',
        'phone',
        'widgets',
        'model',
        'backend',
        'runner',
        'fidelity',
        'support',
      ]) {
        await File(
          '$checkout/ruddr_flutter/test/$folder/a_test.dart',
        ).create(recursive: true);
      }
      for (final file in ['app_test.dart', 'licences_test.dart']) {
        await File('$checkout/ruddr_flutter/test/$file').create();
      }
      final calls = '$checkout/calls';
      for (final tool in ['flutter', 'dart']) {
        writeExecutable(
          '$checkout/bin/$tool',
          '#!/bin/sh\necho "$tool \$*" >> "$calls"\n',
        );
      }

      final ran = await Process.run(
        '$checkout/tool/ci/app.sh',
        ['3', '8'],
        workingDirectory: checkout,
        environment: {'PATH': '$checkout/bin:${Platform.environment['PATH']}'},
      );

      expect(ran.exitCode, isNot(0));
      expect(
        File(calls).readAsLinesSync().where(
          (call) => call.startsWith('flutter test'),
        ),
        isEmpty,
      );
    },
  );

  /// A checkout holding tool/ci/fetch.sh and a server package, with a
  /// Dart on its PATH whose pub does nothing and whose run notes each call
  /// in `calls`, its first [brokenRuns] runs failing as sqlite3's build
  /// hook does on a download that came with another hash. Returns the
  /// checkout.
  Future<String> checkoutWithHooksBroken({required int brokenRuns}) async {
    final checkout = await scratchFolder('checkout');
    copyExecutable(
      inRepository('tool/ci/fetch.sh'),
      '$checkout/tool/ci/fetch.sh',
    );
    await Directory('$checkout/ruddr_server').create();
    writeExecutable('$checkout/bin/dart', '''#!/bin/sh
case \$1 in
  pub) exit 0 ;;
  run)
    echo "\$*" >> "$checkout/calls"
    if [ "\$(wc -l < "$checkout/calls")" -le $brokenRuns ]; then
      echo 'Bad state: Hash of downloaded file libsqlite3.x64.linux.so is 8e8052a0, expected 0a658527.' >&2
      exit 255
    fi
    ;;
esac
''');
    return checkout;
  }

  /// tool/ci/fetch.sh run in [checkout] on [packages], its bin first on
  /// the PATH.
  Future<ProcessResult> fetch(String checkout, List<String> packages) =>
      Process.run(
        '$checkout/tool/ci/fetch.sh',
        packages,
        workingDirectory: checkout,
        environment: {'PATH': '$checkout/bin:${Platform.environment['PATH']}'},
      );

  test(
    'Given a server checkout whose build hooks\' download comes with another hash on their first run, '
    'when tool/ci/fetch.sh fetches its packages, '
    'then it runs the hooks once more and passes (L523).',
    () async {
      final checkout = await checkoutWithHooksBroken(brokenRuns: 1);

      final ran = await fetch(checkout, ['ruddr_server']);

      expect(
        [ran.exitCode, File('$checkout/calls').readAsLinesSync()],
        [
          0,
          ['run .dart_tool/ci_hooks.dart', 'run .dart_tool/ci_hooks.dart'],
        ],
      );
    },
  );

  test(
    'Given a server checkout whose build hooks\' download comes with another hash on their first three runs, '
    'when tool/ci/fetch.sh fetches its packages, '
    'then it fails after the hooks\' second run, saying the hash (L523).',
    () async {
      final checkout = await checkoutWithHooksBroken(brokenRuns: 3);

      final ran = await fetch(checkout, ['ruddr_server']);

      expect(
        [
          ran.exitCode,
          File('$checkout/calls').readAsLinesSync().length,
          ran.stderr,
        ],
        [
          isNot(0),
          2,
          endsWith(
            'Bad state: Hash of downloaded file libsqlite3.x64.linux.so is 8e8052a0, expected 0a658527.\n',
          ),
        ],
      );
    },
  );

  test(
    'Given the project job\'s parts step, and a tool/ci/parts.sh that prints a part, then fails, '
    'when the step runs as GitHub runs a bash step, '
    'then it fails, and gives no output (S399).',
    () async {
      final folder = await scratchFolder('checkout');
      writeExecutable(
        '$folder/tool/ci/parts.sh',
        '#!/bin/sh\necho server=true\nexit 1\n',
      );

      final ran = await stepRun(
        workflowAt(inRepository('.github/workflows/ci.yml')),
        'project',
        'parts',
        folder: folder,
        environment: {'GITHUB_EVENT_NAME': 'pull_request'},
      );

      expect((ran.exit != 0, ran.outputs), (true, ''));
    },
  );

  group('Given the workflow of the checks,', () {
    late Map<String, List<YamlMap>> steps;

    setUpAll(() {
      final workflow = workflowAt(inRepository('.github/workflows/ci.yml'));
      steps = {
        for (final MapEntry(key: job, value: each)
            in (workflow['jobs'] as YamlMap).entries)
          job as String: [
            for (final step in each['steps'] as YamlList) step as YamlMap,
          ],
      };
    });

    group('when GitHub reads its jobs,', () {
      late Map<String, YamlMap> tests;

      setUpAll(() {
        tests = {
          for (final MapEntry(key: job, value: each) in steps.entries)
            for (final step in each)
              if ('${step['run']}'.startsWith('tool/ci/tests.sh ')) job: step,
        };
      });

      test(
        'then the jobs app, server, hc, client and units each run their tests through tests.sh, so those that fail run once more (S619, S639).',
        () {
          expect(
            {
              for (final MapEntry(key: job, value: step) in tests.entries)
                job: '${step['run']}'.split(' ')[1],
            },
            {
              'app': 'app',
              'server': 'server',
              'hc': 'hc',
              'client': 'client',
              'units': 'units',
            },
          );
        },
      );

      test(
        'then each keeps the folder its flakes go in as an artifact the land reads by its name (S619).',
        () {
          expect(
            {
              for (final MapEntry(key: job, value: step) in tests.entries)
                job: [
                  for (final kept in steps[job]!)
                    if (kept['with'] case {
                      'path': final path,
                      'name': final String name,
                    } when path == step['env']['FLAKES_DIR'])
                      name.startsWith('$jobFlakesPrefix$job-'),
                ],
            },
            {
              'app': [true],
              'server': [true],
              'hc': [true],
              'client': [true],
              'units': [true],
            },
          );
        },
      );

      test(
        'then no step that uses an action has a name of its own, as a land tells one that only set its job up by the name GitHub gives it (S619).',
        () {
          expect([
            for (final each in steps.values)
              for (final step in each)
                if (step.containsKey('uses') && step.containsKey('name'))
                  step['name'],
          ], isEmpty);
        },
      );
    });
  });

  test(
    'Given the app\'s test files test/shell/a_test.dart, which runs till it\'s ended its first run, noting the INT it takes, and test/app_test.dart, test/licences_test.dart and twenty-two of test/model\'s, which pass, and a Flutter that runs each as it says, '
    'when the app\'s job runs them in one process, as two batches, and its process group is sent an INT as test/shell/a_test.dart runs, '
    'then a_test.dart took it, and the job fails with 130, saying batch_000 stopped, and starts no other batch (S538).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/shell/a_test.dart': runsTillEndedItsFirstRun,
        for (var n = 0; n < 22; n++) 'test/model/m${n}_test.dart': passes,
      });
      final job = await Process.start(
        'setsid',
        ['${suite.repository}/tool/ci/app.sh', '1', '1'],
        workingDirectory: suite.repository,
        environment: {...suite.environment, 'RUDDR_TEST_JOBS': '1'},
      );
      final said = job.stderr.transform(utf8.decoder).join();
      unawaited(job.stdout.drain<void>());
      await until(
        () => suite.started('test/shell/a_test.dart'),
        what: 'test/shell/a_test.dart\'s run',
      );
      await Process.run('kill', ['-INT', '--', '-${job.pid}']);
      final exit = await untilDone(job.exitCode, 'the job\'s end');
      final stderr = await untilDone(said, 'the job\'s stderr');

      expect(
        [suite.took(), exit, stderr, suite.runs().length],
        [
          ['INT test/shell/a_test.dart'],
          130,
          contains('app.sh: stopped in batch_000'),
          1,
        ],
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart and twenty-three of test/model\'s, which pass, '
    'when the app\'s job runs them in one process, as two batches, and its process group is sent an INT as the process takes the second, batch_001, '
    'then the job fails with 130, saying batch_001 stopped, and never starts it, as its flutter test wouldn\'t get the INT.',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        for (var n = 0; n < 23; n++) 'test/model/m${n}_test.dart': passes,
      });
      // The process takes a batch by moving its list.
      writeExecutable('${suite.bin}/mv', r'''#!/bin/bash
/bin/mv "$@" || exit
case $1 in
  */batch_001)
    trap '' INT
    kill -INT -- "-$(ps -o pgid= -p $$ | tr -d ' ')"
    ;;
esac
''');

      final ran = await Process.run(
        'setsid',
        ['${suite.repository}/tool/ci/app.sh', '1', '1'],
        workingDirectory: suite.repository,
        environment: {...suite.environment, 'RUDDR_TEST_JOBS': '1'},
      );

      expect(
        [ran.exitCode, ran.stderr, suite.runs().length],
        [130, contains('app.sh: stopped in batch_001'), 1],
      );
    },
  );

  group(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart, test/model/m_test.dart and test/shell/a_test.dart, which pass,',
    () {
      late AppSuite suite;

      setUp(() async {
        suite = await appSuite({
          'test/app_test.dart': passes,
          'test/licences_test.dart': passes,
          'test/model/m_test.dart': passes,
          'test/shell/a_test.dart': passes,
        });
      });

      group('when the app\'s job runs them in two processes,', () {
        late ProcessResult ran;

        setUp(() async {
          ran = await Process.run(
            '${suite.repository}/tool/ci/app.sh',
            ['1', '1'],
            workingDirectory: suite.repository,
            environment: {...suite.environment, 'RUDDR_TEST_JOBS': '2'},
          );
        });

        test(
          'then it compiles them once, for both, and passes (A581).',
          () {
            expect(
              [suite.compiles(), suite.runs().length, ran.exitCode],
              [1, 2, 0],
            );
          },
        );

        test(
          'then neither process keeps what started each callback (A581).',
          () {
            expect(suite.keptChains(), [false, false]);
          },
        );
      });

      test(
        'when the app\'s job is given test/shell/a_test.dart, as a land\'s rerun of one that failed, '
        'then its run keeps what started each callback, so its failure says its whole way (A581).',
        () async {
          await Process.run(
            '${suite.repository}/tool/ci/app.sh',
            ['1', '1', 'test/shell/a_test.dart'],
            workingDirectory: suite.repository,
            environment: suite.environment,
          );

          expect(suite.keptChains(), [true]);
        },
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart and test/licences_test.dart, which pass, and a Flutter 3.47.3, which the app\'s tests were never proven on, '
    'when the app\'s job runs them, '
    'then it fails, saying the Flutters it runs them on and which this is, and runs none (A581).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
      }, flutter: '3.47.3');

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        workingDirectory: suite.repository,
        environment: suite.environment,
      );

      expect(
        [ran.exitCode, ran.stderr, suite.runs()],
        [
          1,
          contains(
            'it runs the tests on Flutter 3.44.4 and 3.50.4, and this is 3.47.3',
          ),
          isEmpty,
        ],
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart and test/licences_test.dart, which pass, and test/shell/a_test.dart, which doesn\'t compile, '
    'when the app\'s job runs them, '
    'then it fails, with the compiler\'s word on a_test.dart, and runs none (A581).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/shell/a_test.dart': doesNotCompile,
      });

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        workingDirectory: suite.repository,
        environment: suite.environment,
      );

      expect(
        [ran.exitCode, ran.stderr, suite.runs()],
        [
          1,
          contains(
            '${suite.repository}/ruddr_flutter/test/shell/a_test.dart:1:1: $compilerSays',
          ),
          isEmpty,
        ],
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart and test/shell/a_test.dart, which pass, and a Flutter that runs each as it says, '
    'when the app\'s job, given 5 processes, is given test/shell/a_test.dart alone, as a land\'s run again of one file, '
    'then it runs it in one process, as it has one file, and passes (S538).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/shell/a_test.dart': passes,
      });

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1', 'test/shell/a_test.dart'],
        workingDirectory: suite.repository,
        environment: {...suite.environment, 'RUDDR_TEST_JOBS': '5'},
      );

      expect(
        [
          '${ran.stdout}'
              .split('\n')
              .firstWhere((line) => line.startsWith('app.sh: job ')),
          ran.exitCode,
        ],
        ['app.sh: job 1 of 1, 1 files, in 1 processes', 0],
      );
    },
  );

  group(
    'Given the app\'s test files test/app_test.dart and test/licences_test.dart, which pass, and test/shell/mac_test.dart, which runs on a Mac alone, and a Flutter that ends a run with none of its tests as flutter test does, with 79,',
    () {
      late AppSuite suite;

      setUp(() async {
        suite = await appSuite({
          'test/app_test.dart': passes,
          'test/licences_test.dart': passes,
          'test/shell/mac_test.dart': runsOnAMacAlone,
        });
      });

      test(
        'when the app\'s job runs the three in three processes, mac_test.dart alone in its batch, '
        'then it passes, and says that batch ran none of its tests (L563).',
        () async {
          final ran = await Process.run(
            '${suite.repository}/tool/ci/app.sh',
            ['1', '1'],
            workingDirectory: suite.repository,
            environment: {...suite.environment, 'RUDDR_TEST_JOBS': '3'},
          );

          expect(suite.runs(), contains('test/shell/mac_test.dart'));
          expect(
            [ran.exitCode, '${ran.stdout}'],
            [
              0,
              contains(
                RegExp(
                  r'^app\.sh: batch_002, 1 files, ran none of their tests, in \d+ s$',
                  multiLine: true,
                ),
              ),
            ],
          );
        },
      );

      test(
        'when the app\'s job is given mac_test.dart alone, '
        'then it ends as flutter test does for a run of no test, with 79, saying so (L563).',
        () async {
          final ran = await Process.run(
            '${suite.repository}/tool/ci/app.sh',
            ['1', '1', 'test/shell/mac_test.dart'],
            workingDirectory: suite.repository,
            environment: suite.environment,
          );

          expect(
            [ran.exitCode, '${ran.stderr}'],
            [
              79,
              contains('app.sh: none of its files has a test this system runs'),
            ],
          );
        },
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart and test/model/m_test.dart, which pass, test/shell/page_test.dart, which passes and imports the app\'s own test/support/chromium.dart, which starts chromium, and a chromium that shows a page only once test/model/m_test.dart has started, '
    'when the app\'s job runs them on a GitHub runner, as tool/ci/tests.sh runs it, in two processes, '
    'then it starts chromium once, as its other files run, says last that chromium shows a page, and passes (L547).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/model/m_test.dart': passes,
        'test/shell/page_test.dart':
            "$passes\nimport '../support/chromium.dart';",
        'test/support/chromium.dart': appsChromium(),
      });
      writeExecutable('${suite.bin}/chromium', '''#!/bin/sh
echo "\$*" >> "\$FAKES/chromium"
started="\$FAKES/test_model_m_test.dart.started"
for _ in \$(seq 100); do [ -e "\$started" ] && break; sleep 0.1; done
[ -e "\$started" ] && echo '<html><head></head><body><p id="shown"></p></body></html>'
''');

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        environment: asTheJobGives(suite, {
          'GITHUB_ACTIONS': 'true',
          'HOME': await scratchFolder('home'),
          'RUDDR_TEST_JOBS': '2',
        }),
        includeParentEnvironment: false,
        workingDirectory: suite.repository,
      );

      expect(
        [
          File(
            '${suite.environment['FAKES']}/chromium',
          ).readAsLinesSync().length,
          LineSplitter.split('${ran.stdout}').last,
          ran.exitCode,
        ],
        [1, 'chromium shows a page', 0],
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart and test/model/m_test.dart, which pass and import no file that starts chromium, and a chromium that notes each start, '
    'when the app\'s job runs them on a GitHub runner, as tool/ci/tests.sh runs it, '
    'then it never starts chromium, and passes (L543).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/model/m_test.dart': passes,
      });
      writeExecutable('${suite.bin}/chromium', '''#!/bin/sh
echo "\$*" >> "\$FAKES/chromium"
echo '<html><head></head><body><p id="shown"></p></body></html>'
''');

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        workingDirectory: suite.repository,
        environment: asTheJobGives(suite, {
          'GITHUB_ACTIONS': 'true',
          'HOME': await scratchFolder('home'),
        }),
        includeParentEnvironment: false,
      );

      expect(
        (
          File('${suite.environment['FAKES']}/chromium').existsSync(),
          ran.exitCode,
        ),
        (false, 0),
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart and test/licences_test.dart, which pass, test/model/m_test.dart, which runs till it\'s ended its first run, noting the INT it takes, test/shell/page_test.dart, which passes and imports the app\'s own test/support/chromium.dart, which starts chromium, and a chromium that shows no page once test/model/m_test.dart has started, '
    'when the app\'s job runs them on a GitHub runner, as tool/ci/tests.sh runs it, in two processes, '
    'then it ends test/model/m_test.dart with an INT, never runs page_test.dart, and fails, saying last that chromium showed no page (L547).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/model/m_test.dart': runsTillEndedItsFirstRun,
        'test/shell/page_test.dart':
            "$passes\nimport '../support/chromium.dart';",
        'test/support/chromium.dart': appsChromium(),
      });
      writeExecutable('${suite.bin}/chromium', '''#!/bin/sh
started="\$FAKES/test_model_m_test.dart.started"
for _ in \$(seq 100); do [ -e "\$started" ] && break; sleep 0.1; done
echo 'No usable sandbox!' >&2
''');

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        environment: asTheJobGives(suite, {
          'GITHUB_ACTIONS': 'true',
          'HOME': await scratchFolder('home'),
          'RUDDR_TEST_JOBS': '2',
        }),
        includeParentEnvironment: false,
        workingDirectory: suite.repository,
      );

      expect(
        [
          suite.took(),
          suite.started('test/shell/page_test.dart'),
          ran.exitCode,
          ran.stderr,
        ],
        [
          ['INT test/model/m_test.dart'],
          false,
          1,
          endsWith('page.sh: chromium showed no page\n'),
        ],
      );
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart and test/model/m_test.dart, which pass, test/shell/page_test.dart, which passes and imports the app\'s own test/support/chromium.dart, which starts chromium, and a chromium that shows a page only once it is let, '
    'when the app\'s job runs them on a GitHub runner, as tool/ci/tests.sh runs it, in two processes, and chromium is let once the batch of app_test.dart and m_test.dart has passed, '
    'then page_test.dart hadn\'t started by then, and the job runs it after, says last that chromium shows a page, and passes (L547).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/model/m_test.dart': passes,
        'test/shell/page_test.dart':
            "$passes\nimport '../support/chromium.dart';",
        'test/support/chromium.dart': appsChromium(),
      });
      final let = '${suite.environment['FAKES']}/let';
      writeExecutable('${suite.bin}/chromium', '''#!/bin/sh
for _ in \$(seq 300); do [ -e "$let" ] && break; sleep 0.1; done
[ -e "$let" ] && echo '<html><head></head><body><p id="shown"></p></body></html>'
''');
      final job = await Process.start(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        environment: asTheJobGives(suite, {
          'GITHUB_ACTIONS': 'true',
          'HOME': await scratchFolder('home'),
          'RUDDR_TEST_JOBS': '2',
        }),
        includeParentEnvironment: false,
        workingDirectory: suite.repository,
      );
      final lines = <String>[];
      final said = job.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .forEach(lines.add);
      unawaited(job.stderr.drain<void>());
      await until(
        () => lines.any(
          (line) => line.startsWith('app.sh: batch_000, 2 files, passed'),
        ),
        what: 'the batch of app_test.dart and m_test.dart passing',
      );
      final startedBefore = suite.started('test/shell/page_test.dart');
      await File(let).create();
      final exit = await untilDone(job.exitCode, 'the job\'s end');
      await untilDone(said, 'the job\'s stdout');

      expect(
        [
          startedBefore,
          suite.started('test/shell/page_test.dart'),
          lines.last,
          exit,
        ],
        [false, true, 'chromium shows a page', 0],
      );
    },
  );

  group(
    'Given the app\'s test files test/app_test.dart and test/licences_test.dart, which pass,',
    () {
      late AppSuite suite;

      setUp(() async {
        suite = await appSuite({
          'test/app_test.dart': passes,
          'test/licences_test.dart': passes,
        });
      });

      test(
        'when the app\'s job runs them on a GitHub runner, as tool/ci/tests.sh runs it, with no packages fetched before it, '
        'then it fetches the app\'s alone, with Flutter, once, and passes (L543).',
        () async {
          final ran = await Process.run(
            '${suite.repository}/tool/ci/app.sh',
            ['1', '1'],
            workingDirectory: suite.repository,
            environment: asTheJobGives(suite, {'RUDDR_FETCHED': ''}),
            includeParentEnvironment: false,
          );

          expect(
            [suite.fetches(), ran.exitCode],
            [
              ['ruddr_flutter: flutter pub get --offline'],
              0,
            ],
          );
        },
      );

      test(
        'when the app\'s job runs them on a GitHub runner, as tool/ci/tests.sh runs it, after its setup fetched the packages of ruddr_client and ruddr_flutter, as RUDDR_FETCHED says, '
        'then it fetches none, and passes (L543).',
        () async {
          final ran = await Process.run(
            '${suite.repository}/tool/ci/app.sh',
            ['1', '1'],
            workingDirectory: suite.repository,
            environment: asTheJobGives(suite, {
              'RUDDR_FETCHED': 'ruddr_client ruddr_flutter',
            }),
            includeParentEnvironment: false,
          );

          expect([suite.fetches(), ran.exitCode], [isEmpty, 0]);
        },
      );
    },
  );

  group(
    'Given a server checkout whose folders test/transcripts, test/chats, test/agents and test/machine hold five test files, and test/machine/core_test.dart, tagged hc, which its dart_test.yaml skips,',
    () {
      late ServerSuite suite;

      setUpAll(() async {
        suite = await serverSuite({
          'test/transcripts/a_test.dart': _passes,
          'test/chats/b_test.dart': _passes,
          'test/chats/c_test.dart': _passes,
          'test/agents/d_test.dart': _passes,
          'test/machine/e_test.dart': _passes,
          'test/machine/core_test.dart': _startsACore,
        });
      });

      group('when the server\'s CI jobs 1 to 4 of 4 run, one after another,', () {
        final exits = <int>[];
        late List<String> files;

        setUpAll(() async {
          for (final job in [1, 2, 3, 4]) {
            final ran = await suite.job('server.sh', shard: job, total: 4);
            exits.add(ran.exitCode);
          }
          files = suite.files();
        });

        test('then each job passes (S457).', () {
          expect(exits, [0, 0, 0, 0]);
        });

        test(
          'then together they run each of the five batches the tool writes once (S457), and leave test/machine/core_test.dart to the job with hc (S721).',
          () {
            expect(files, [
              '.dart_tool/test_batches/batch_000_test.dart',
              '.dart_tool/test_batches/batch_001_test.dart',
              '.dart_tool/test_batches/batch_002_test.dart',
              '.dart_tool/test_batches/batch_003_test.dart',
              '.dart_tool/test_batches/batch_004_test.dart',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a server checkout whose test/agents/a_test.dart, test/chats/b_test.dart, test/machine/c_test.dart and test/transcripts/d_test.dart each go in a batch of their own, and a table where b_test.dart took 60 s and the others 10,',
    () {
      late ServerSuite suite;
      late String table;

      setUpAll(() async {
        suite = await serverSuite({
          'test/agents/a_test.dart': _passes,
          'test/chats/b_test.dart': _passes,
          'test/machine/c_test.dart': _passes,
          'test/transcripts/d_test.dart': _passes,
        });
        table = '${await scratchFolder('table')}/server.txt';
        await File(table).writeAsString(
          '60 test/chats/b_test.dart\n'
          '10 test/agents/a_test.dart\n'
          '10 test/machine/c_test.dart\n'
          '10 test/transcripts/d_test.dart\n',
        );
      });

      group(
        'when the server\'s CI jobs 1 and 2 of 2 run, one after another, each given the table and a file for its files\' seconds,',
        () {
          late List<String> byFirst;
          late List<String> byBoth;
          late List<String> logs;
          late List<String> took;

          setUpAll(() async {
            final folder = await scratchFolder('took');
            Future<String> job(int shard) async =>
                '${(await suite.job(
                  'server.sh',
                  shard: shard,
                  total: 2,
                  given: {'RUDDR_TEST_JOBS': '2', 'RUDDR_TESTS_SECONDS': table, 'RUDDR_TESTS_TOOK': '$folder/$shard.txt'},
                )).stdout}';
            final first = await job(1);
            byFirst = suite.files();
            final second = await job(2);
            byBoth = suite.files();
            logs = [first, second];
            took = [
              for (final shard in [1, 2])
                for (final line in File('$folder/$shard.txt').readAsLinesSync())
                  '$shard: ${line.split(' ').last}',
            ]..sort();
          });

          test(
            'then the first runs b_test.dart\'s batch alone, as it took longer than the others together (S796).',
            () {
              expect(byFirst, ['.dart_tool/test_batches/batch_001_test.dart']);
            },
          );

          test('then together they run each batch once (S796).', () {
            expect(byBoth, [
              '.dart_tool/test_batches/batch_000_test.dart',
              '.dart_tool/test_batches/batch_001_test.dart',
              '.dart_tool/test_batches/batch_002_test.dart',
              '.dart_tool/test_batches/batch_003_test.dart',
            ]);
          });

          test(
            'then each leaves the seconds of the files it ran, for the next table (S796).',
            () {
              expect(took, [
                '1: test/chats/b_test.dart',
                '2: test/agents/a_test.dart',
                '2: test/machine/c_test.dart',
                '2: test/transcripts/d_test.dart',
              ]);
            },
          );

          test(
            'then each says how its two slots were spent, and how long they had nothing to run (S796).',
            () {
              expect(logs, [
                for (final shard in [1, 2])
                  matches(
                    RegExp(
                      '^spent: server $shard of 2, '
                      r'\d+ s, 2 at once: \d+ s of tests, \d+ s loading, '
                      r'\d+ s with nothing to run \(\d+%\)$',
                      multiLine: true,
                    ),
                  ),
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a server checkout whose test/chats/b_test.dart has no tag, whose test/machine/core_test.dart is tagged hc, and whose test/contract/live_test.dart, in a folder the server\'s jobs don\'t run, holds one test tagged hc, one tagged hc and suite, which runs the contract suite again, and one with no tag,',
    () {
      late ServerSuite suite;

      setUp(() async {
        suite = await serverSuite({
          'test/chats/b_test.dart': _passes,
          'test/machine/core_test.dart': _startsACore,
          'test/contract/live_test.dart': '''
import 'package:test/test.dart';

void main() {
  test('starts no core', () {});

  test('starts a core, live', () {}, tags: 'hc');

  test('runs the suite again', () {}, tags: ['hc', 'suite']);
}
''',
        });
      });

      test(
        'when the CI\'s job of the tests tagged hc runs, '
        'then it passes, having run the two tests tagged hc alone, neither skipped, and no other (S639).',
        () async {
          final ran = await suite.job('hc.sh', shard: 1, total: 1);

          expect(
            [ran.exitCode, suite.tests()],
            [
              0,
              [
                'test/contract/live_test.dart starts a core, live: success',
                'test/machine/core_test.dart starts a core: success',
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a server checkout whose test/machine/core_start_bounds_test.dart holds a test with no tag and one tagged hc whose own `skip:` is false, beside a file in each other folder of the server\'s job,',
    () {
      late ServerSuite suite;

      setUp(() async {
        suite = await serverSuite({
          'test/transcripts/a_test.dart': _passes,
          'test/chats/b_test.dart': _passes,
          'test/agents/d_test.dart': _passes,
          'test/machine/core_start_bounds_test.dart': '''
import 'package:test/test.dart';

void main() {
  test('starts no core', () {});

  test('starts a core', () {}, tags: ['hc'], skip: false);
}
''',
        });
      });

      test(
        'when a land\'s job of the server\'s tests and its job of those tagged hc run, '
        'then each of the two tests ran once, the one tagged hc in hc\'s job (S721).',
        () async {
          const bounds = 'core_start_bounds_test.dart';
          List<String> ofBounds() => [
            for (final test in suite.tests())
              if (test.contains(bounds)) test.substring(test.indexOf(bounds)),
          ];

          final server = await suite.job('server.sh', shard: 1, total: 1);
          final byServer = ofBounds();
          final hc = await suite.job('hc.sh', shard: 1, total: 1);

          expect(
            [server.exitCode, byServer, hc.exitCode, ofBounds()],
            [
              0,
              ['$bounds starts no core: success'],
              0,
              [
                '$bounds starts no core: success',
                '$bounds starts a core: success',
              ],
            ],
          );
        },
      );
    },
  );
}

/// A test file whose one test passes.
const _passes = '''
import 'package:test/test.dart';

void main() {
  test('passes', () {});
}
''';

/// A test file, tagged hc, whose one test passes.
const _startsACore = '''
@Tags(['hc'])
library;

import 'package:test/test.dart';

void main() {
  test('starts a core', () {});
}
''';
