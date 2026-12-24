import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/job_flakes.dart'
    show jobFlakesPrefix, jobStepsEnvironment;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart';
import 'support/app_suite.dart';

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
      final workflow =
          loadYaml(
                File(
                  inRepository('.github/workflows/ci.yml'),
                ).readAsStringSync(),
              )
              as YamlMap;
      final step = (workflow['jobs']['project']['steps'] as YamlList)
          .singleWhere((step) => (step as YamlMap)['id'] == 'parts');
      final script = File('$folder/step.sh')
        ..writeAsStringSync(step['run'] as String);
      final output = '$folder/github-output';

      final ran = await Process.run(
        'bash',
        ['--noprofile', '--norc', '-eo', 'pipefail', script.path],
        workingDirectory: folder,
        environment: {
          'GITHUB_EVENT_NAME': 'pull_request',
          'GITHUB_OUTPUT': output,
        },
      );

      expect((ran.exitCode != 0, File(output).existsSync()), (true, false));
    },
  );

  group('Given the workflow of the checks,', () {
    late Map<String, List<YamlMap>> steps;

    setUpAll(() {
      final workflow =
          loadYaml(
                File(
                  inRepository('.github/workflows/ci.yml'),
                ).readAsStringSync(),
              )
              as YamlMap;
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
        'then the jobs app, server, client and units each run their part\'s tests through tests.sh, so those that fail run once more (S619).',
        () {
          expect(
            {
              for (final MapEntry(key: job, value: step) in tests.entries)
                job: '${step['run']}'.split(' ')[1],
            },
            {
              'app': 'app',
              'server': 'server',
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
    'Given the app\'s test files test/shell/a_test.dart, which runs till it\'s ended its first run, noting the INT it takes, and test/app_test.dart, test/licences_test.dart and eight of test/model\'s, which pass, and a Flutter that runs each as it says, '
    'when the app\'s job runs them in one process, as two batches, and its process group is sent an INT as test/shell/a_test.dart runs, '
    'then a_test.dart took it, and the job fails with 130, saying batch_000 stopped, and starts no other batch (S538).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/shell/a_test.dart': runsTillEndedItsFirstRun,
        for (var n = 0; n < 8; n++) 'test/model/m${n}_test.dart': passes,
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
      late String checkout;
      late String server;
      late String reports;

      setUpAll(() async {
        checkout = await scratchFolder('checkout');
        copyExecutable(
          inRepository('tool/ci/server.sh'),
          '$checkout/tool/ci/server.sh',
        );
        copyExecutable(
          inRepository('tool/ci/fetch.sh'),
          '$checkout/tool/ci/fetch.sh',
        );
        server = '$checkout/ruddr_server';
        await Directory('$checkout/ruddr_client').create();
        await Directory('$server/tool').create(recursive: true);
        await File(
          '${Directory.current.path}/tool/test_batches.dart',
        ).copy('$server/tool/test_batches.dart');
        await File(
          '$server/tool/grok_sdk.dart',
        ).writeAsString('void main() {}\n');
        await File('$server/dart_test.yaml').writeAsString('''
tags:
  hc:
    skip: 'starts a scratch hc core'
  here: {}
''');
        for (final path in [
          'test/transcripts/a_test.dart',
          'test/chats/b_test.dart',
          'test/chats/c_test.dart',
          'test/agents/d_test.dart',
          'test/machine/e_test.dart',
        ]) {
          await File('$server/$path').create(recursive: true);
          await File('$server/$path').writeAsString('''
import 'package:test/test.dart';

void main() {
  test('passes', () {});
}
''');
        }
        await File('$server/test/machine/core_test.dart').writeAsString('''
@Tags(['hc'])
library;

import 'package:test/test.dart';

void main() {
  test('starts a core', () {});
}
''');
        // A dart whose pub does nothing, whose run runs the tool with this
        // package's packages, and whose test runs the files from this
        // package's folder, each call's suites reported in a file of its
        // own.
        reports = (await Directory('$checkout/reports').create()).path;
        writeExecutable('$checkout/bin/dart', r'''#!/usr/bin/env bash
set -euo pipefail
case $1 in
  pub) exit 0 ;;
  run) shift; exec "$REAL_DART" --packages="$PACKAGES" "$@" ;;
  test)
    shift
    args=()
    for arg in "$@"; do
      case $arg in
        *.dart) args+=("$PWD/$arg") ;;
        *) args+=("$arg") ;;
      esac
    done
    cd "$SERVER"
    exec "$REAL_DART" test --file-reporter "json:$REPORTS/$$.json" "${args[@]}"
    ;;
esac
exit 2
''');
      });

      group('when the server\'s CI jobs 1 to 4 of 4 run, one after another,', () {
        final exits = <int>[];
        late List<String> suites;

        setUpAll(() async {
          for (final job in ['1', '2', '3', '4']) {
            final ran = await Process.run(
              '$checkout/tool/ci/server.sh',
              [job, '4'],
              workingDirectory: checkout,
              environment: {
                'PATH': '$checkout/bin:${Platform.environment['PATH']}',
                'REAL_DART': Platform.resolvedExecutable,
                'PACKAGES':
                    '${Directory.current.path}/.dart_tool/package_config.json',
                'SERVER': Directory.current.path,
                'REPORTS': reports,
              },
            );
            exits.add(ran.exitCode);
          }
          suites = [
            for (final report in Directory(reports).listSync())
              for (final line in LineSplitter.split(
                File(report.path).readAsStringSync(),
              ))
                if (jsonDecode(line) case {
                  'type': 'suite',
                  'suite': {'path': final String path},
                })
                  path.substring(server.length + 1),
          ]..sort();
        });

        test('then each job passes (S457).', () {
          expect(exits, [0, 0, 0, 0]);
        });

        test(
          'then together they run each of the five batches the tool writes, and test/machine/core_test.dart, once (S457).',
          () {
            expect(suites, [
              '.dart_tool/test_batches/batch_000_test.dart',
              '.dart_tool/test_batches/batch_001_test.dart',
              '.dart_tool/test_batches/batch_002_test.dart',
              '.dart_tool/test_batches/batch_003_test.dart',
              '.dart_tool/test_batches/batch_004_test.dart',
              'test/machine/core_test.dart',
            ]);
          },
        );
      });
    },
  );
}
