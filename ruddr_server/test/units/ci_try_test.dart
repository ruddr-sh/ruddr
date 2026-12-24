import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/ci_flakes.dart';
import '../../tool/ci_try.dart';
import '../projects/support/folders.dart';
import 'support/app_suite.dart';
import 'support/ci_repository.dart';
import 'support/job_checkout.dart';

/// A member's tests on GitHub's machines (S675; .github/workflows/try.yml):
/// what each machine runs, for what the branch's commit asks, and what they
/// came to, as Ruddr tells the member.
void main() {
  /// The files each of [jobs]' machines runs, by its folder's name.
  Map<String, List<String>> filesOf(List<FlakeJob> jobs) => {
    for (final job in jobs)
      flakeFolder(job): job.runs.single.substring('files:'.length).split(','),
  };

  group(
    'Given a repository whose server part runs ruddr_server/test/chats\' 16 test files, on 8 machines in a check, and whose app part runs ruddr_flutter/test/shell\'s 39, on 39,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await repositoryOfTwoParts(
          serverNeeds: 'hc',
          appNeeds: 'chromium',
          files: [
            for (var n = 10; n < 26; n++)
              'ruddr_server/test/chats/s${n}_test.dart',
            for (var n = 10; n < 49; n++)
              'ruddr_flutter/test/shell/a${n}_test.dart',
          ],
        );
      });

      test(
        'when a try of three server files and one app file is dealt, 20 machines at most, '
        'then the server\'s take 2 machines, 2 files a machine as in a check, and the app\'s 1, each with its part\'s setup.',
        () {
          final jobs = tryJobs(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/chats/s10_test.dart',
              'ruddr_server/test/chats/s11_test.dart',
              'ruddr_server/test/chats/s12_test.dart',
              'ruddr_flutter/test/shell/a10_test.dart',
            ],
          ));

          expect(filesOf(jobs), {
            'server-1': [
              'test/chats/s10_test.dart',
              'test/chats/s12_test.dart',
            ],
            'server-2': ['test/chats/s11_test.dart'],
            'app-1': ['test/shell/a10_test.dart'],
          });
          expect(
            [for (final job in jobs) job.needs],
            ['hc', 'hc', 'chromium'],
          );
        },
      );

      test(
        'when a try of the app\'s whole folder and one server file is dealt, 5 machines at most, '
        'then it takes 5, the app\'s 39 files over 4 of them, each file once.',
        () {
          final jobs = tryJobs(repository, (
            machines: 5,
            paths: [
              'ruddr_flutter/test/shell/',
              'ruddr_server/test/chats/s10_test.dart',
            ],
          ));

          final files = filesOf(jobs);
          expect(
            [
              for (final MapEntry(:key, :value) in files.entries)
                '$key ${value.length}',
            ],
            ['app-1 10', 'app-2 10', 'app-3 10', 'app-4 9', 'server-1 1'],
          );
          expect(
            {for (final each in files.values) ...each},
            hasLength(40),
          );
        },
      );
    },
  );

  test(
    'Given a repository with a test file in ruddr_server/test/reviews, which no part runs, '
    'when a try of that folder is dealt, '
    'then the deal is refused, naming it.',
    () async {
      final repository = await repositoryOfTwoParts(
        serverNeeds: 'hc',
        appNeeds: 'chromium',
        files: ['ruddr_server/test/reviews/a_test.dart'],
      );

      Object? refused;
      try {
        tryJobs(repository, (
          machines: 20,
          paths: ['ruddr_server/test/reviews'],
        ));
      } on FlakesException catch (error) {
        refused = error.message;
      }

      expect(refused, 'no part runs a test in ruddr_server/test/reviews');
    },
  );

  test(
    'Given a commit whose message is a title, a blank line, 12 machines, a test file and a folder, '
    'when what it asks is read, '
    'then it asks for that file and that folder on 12 machines at most.',
    () {
      final asked = tryAskedIn('''
try: app-implementer 3

machines 12
ruddr_server/test/chats/a_test.dart
ruddr_flutter/test/shell
''');

      expect(
        [asked.machines, asked.paths],
        [
          12,
          ['ruddr_server/test/chats/a_test.dart', 'ruddr_flutter/test/shell'],
        ],
      );
    },
  );

  test(
    'Given a commit whose message is a title alone, '
    'when what it asks is read, '
    'then it is refused, saying what its message holds.',
    () {
      Object? refused;
      try {
        tryAskedIn('try: app-implementer 3\n');
      } on FlakesException catch (error) {
        refused = error.message;
      }

      expect(
        refused,
        'its commit\'s message asks for no tests: after its title, `machines '
        '<n>`, then a test file or folder a line',
      );
    },
  );

  test(
    'Given the app\'s test files test/shell/a_test.dart, which draws a capture, and test/app_test.dart and test/licences_test.dart, which pass, '
    'when the app\'s job is given a_test.dart alone and a folder for its captures, '
    'then the capture is in that folder.',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/shell/a_test.dart': drawsACapture,
      });
      final captures = '${await scratchFolder('try')}/captures';

      await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1', 'test/shell/a_test.dart'],
        workingDirectory: suite.repository,
        environment: {...suite.environment, 'RUDDR_CAPTURES_DIR': captures},
      );

      expect(File('$captures/drawn.png').existsSync(), isTrue);
    },
  );

  group(
    'Given a try of a passing and a failing test file of tool/test\'s, run on one machine, '
    'when what it came to is told,',
    () {
      late Map<String, Object?> result;

      setUpAll(() async {
        final checkout = await JobCheckout.make(
          tests: {
            'tool/test/a_test.dart': testPasses,
            'tool/test/b_test.dart': testFails('the buoy is out'),
          },
          changes: const {},
        );
        const job = (
          part: 'tool',
          place: 1,
          from: 'tool',
          needs: '',
          packages: '',
          runs: ['files:test/a_test.dart,test/b_test.dart'],
        );
        final reports = await checkout.machineRuns(
          job.part,
          flakeFolder(job),
          job.runs,
        );
        result = tryResult([job], reports);
      });

      test('then it didn\'t pass, of 2 tests.', () {
        expect([result['passed'], result['tests']], [false, 2]);
      });

      test('then it names the failing test, with its own words.', () {
        expect(result['failed'], [
          {
            'file': 'tool/test/b_test.dart',
            'name': 'counts',
            'words': 'the buoy is out',
          },
        ]);
      });
    },
  );

  test(
    'Given the server\'s test files test/chats/a_test.dart and test/chats/b_test.dart, which share a batch in a check, '
    'when a try\'s machine runs a_test.dart, '
    'then it runs that file and no other.',
    () async {
      final checkout = await JobCheckout.make(
        tests: {
          for (final folder in ['transcripts', 'chats', 'agents', 'machine'])
            'ruddr_server/test/$folder/a_test.dart': testPasses,
          'ruddr_server/test/chats/b_test.dart': testPasses,
        },
        changes: const {},
      );

      await checkout.machineRuns('server', 'server-1', [
        'files:test/chats/a_test.dart',
      ]);

      expect(checkout.testCalls, [
        ['test/chats/a_test.dart'],
      ]);
    },
  );

  test(
    'Given a try on two machines, the first passing its one test, the second lost with no word, '
    'when what it came to is told, '
    'then it didn\'t pass, and names the second, which didn\'t end.',
    () async {
      final reports = Directory(await scratchFolder('reports'));
      await File('${reports.path}/server-1/1.json').create(recursive: true);
      await File('${reports.path}/server-1/1.json').writeAsString(
        [
          {'type': 'start'},
          {
            'type': 'suite',
            'suite': {'id': 0, 'path': 'test/chats/a_test.dart'},
          },
          {
            'type': 'testStart',
            'test': {'id': 1, 'name': 'counts', 'suiteID': 0},
          },
          {
            'type': 'testDone',
            'testID': 1,
            'result': 'success',
            'hidden': false,
          },
        ].map(jsonEncode).join('\n'),
      );
      await File('${reports.path}/server-1/1.ended').writeAsString('0 20\n');
      FlakeJob machine(int place) => (
        part: 'server',
        place: place,
        from: 'ruddr_server',
        needs: '',
        packages: '',
        runs: ['files:test/chats/a_test.dart'],
      );

      final result = tryResult([machine(1), machine(2)], reports);

      expect(
        [result['passed'], result['failed'], result['unfinished']],
        [
          false,
          <Object?>[],
          ['server-2'],
        ],
      );
    },
  );
}
