import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../tool/ci_flakes.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart';

/// The hunt for flaky tests on GitHub's machines (L525;
/// .github/workflows/flakes.yml): what each machine runs, how it runs it,
/// the table of what they found, and how the hunt gives way to a check.
void main() {
  /// The repository's file at [path], from its root.
  String inRepository(String path) => '${Directory.current.parent.path}/$path';

  /// A repository whose checks have a server part, which runs
  /// ruddr_server/test/chats, and an app part, which runs
  /// ruddr_flutter/test/shell, each set up with what [serverNeeds] and
  /// [appNeeds] say, and which holds [files].
  Future<String> repositoryOfTwoParts({
    required String serverNeeds,
    required String appNeeds,
    required List<String> files,
  }) async {
    final repository = await scratchFolder('atlas');
    for (final tests in [
      'ruddr_server/test/chats',
      'ruddr_flutter/test/shell',
    ]) {
      await Directory('$repository/$tests').create(recursive: true);
    }
    for (final MapEntry(key: path, value: text) in {
      'tool/ci/parts.txt': 'server ruddr_server/\napp ruddr_flutter/\n',
      'tool/ci/server.sh': 'package=ruddr_server\ntests="test/chats"\n',
      'tool/ci/app.sh': 'package=ruddr_flutter\ntests="test/shell"\n',
      '.github/workflows/ci.yml':
          '''
name: Checks
jobs:
  server:
    steps:
      - uses: ./.github/actions/setup
        with: { needs: $serverNeeds, packages: ruddr_server }
  app:
    steps:
      - uses: ./.github/actions/setup
        with: { needs: $appNeeds, packages: ruddr_flutter }
''',
      for (final file in files) file: '',
    }.entries) {
      await File('$repository/$path').create(recursive: true);
      await File('$repository/$path').writeAsString(text);
    }
    return repository;
  }

  group(
    'Given a repository whose checks have a server part, set up with hc, and an app part, set up with chromium, '
    'when a hunt of every test is dealt, 3 times over,',
    () {
      late List<FlakeJob> jobs;

      setUpAll(() async {
        final repository = await repositoryOfTwoParts(
          serverNeeds: 'hc',
          appNeeds: 'chromium',
          files: [
            'ruddr_server/test/chats/a_test.dart',
            'ruddr_flutter/test/shell/b_test.dart',
          ],
        );
        jobs = flakeJobs(repository, times: 3);
      });

      /// The runs of [part]'s machines, sorted.
      List<String> runsOf(String part) => [
        for (final job in jobs)
          if (job.part == part) ...job.runs,
      ]..sort();

      test(
        'then it takes the 40 machines a check does, the server\'s 8 and the app\'s 32 that leaves, each with its part\'s setup.',
        () {
          expect(
            [for (final job in jobs) '${job.part} ${job.needs}'],
            [
              for (var app = 0; app < 32; app++) 'app chromium',
              for (var server = 0; server < 8; server++) 'server hc',
            ],
          );
        },
      );

      test(
        'then the server\'s machines run its tests as the checks deal them, in 8 jobs, then in 9, then in 10, so other files run beside each.',
        () {
          expect(runsOf('server'), [
            '1/10', '1/8', '1/9', //
            '10/10',
            '2/10', '2/8', '2/9',
            '3/10', '3/8', '3/9',
            '4/10', '4/8', '4/9',
            '5/10', '5/8', '5/9',
            '6/10', '6/8', '6/9',
            '7/10', '7/8', '7/9',
            '8/10', '8/8', '8/9',
            '9/10', '9/9',
          ]);
        },
      );

      test('then each machine has runs to make.', () {
        expect([
          for (final job in jobs)
            if (job.runs.isEmpty) flakeFolder(job),
        ], isEmpty);
      });
    },
  );

  test(
    'Given a server part\'s test file, '
    'when a hunt of it alone is dealt, 200 times over, '
    'then each of 40 of the server\'s machines runs it alone 5 times.',
    () async {
      final repository = await repositoryOfTwoParts(
        serverNeeds: 'hc',
        appNeeds: 'chromium',
        files: ['ruddr_server/test/chats/a_test.dart'],
      );

      final jobs = flakeJobs(
        repository,
        times: 200,
        files: ['ruddr_server/test/chats/a_test.dart'],
      );

      const alone = 'alone:test/chats/a_test.dart';
      expect(
        [
          for (final job in jobs)
            '${job.part} ${job.needs}: ${job.runs.join(' ')}',
        ],
        [
          for (var machine = 0; machine < 40; machine++)
            'server hc: $alone $alone $alone $alone $alone',
        ],
      );
    },
  );

  test(
    'Given two of the server part\'s test files and one of the app part\'s, '
    'when a hunt of the three in a batch is dealt, twice over, '
    'then two of each part\'s machines run its own files together once.',
    () async {
      final repository = await repositoryOfTwoParts(
        serverNeeds: 'hc',
        appNeeds: 'chromium',
        files: [
          'ruddr_server/test/chats/a_test.dart',
          'ruddr_server/test/chats/b_test.dart',
          'ruddr_flutter/test/shell/c_test.dart',
        ],
      );

      final jobs = flakeJobs(
        repository,
        times: 2,
        files: [
          'ruddr_server/test/chats/a_test.dart',
          'ruddr_flutter/test/shell/c_test.dart',
          'ruddr_server/test/chats/b_test.dart',
        ],
        company: FlakeCompany.batch,
      );

      expect(
        [for (final job in jobs) '${flakeFolder(job)} ${job.runs.join(' ')}'],
        [
          'server-1 batch:test/chats/a_test.dart,test/chats/b_test.dart',
          'server-2 batch:test/chats/a_test.dart,test/chats/b_test.dart',
          'app-1 batch:test/shell/c_test.dart',
          'app-2 batch:test/shell/c_test.dart',
        ],
      );
    },
  );

  test(
    'Given a test file in ruddr_server/test/reviews, which no part runs, '
    'when a hunt of it is dealt, '
    'then the deal is refused, naming it.',
    () async {
      final repository = await repositoryOfTwoParts(
        serverNeeds: 'hc',
        appNeeds: 'chromium',
        files: ['ruddr_server/test/reviews/a_test.dart'],
      );

      Object? refused;
      try {
        flakeJobs(
          repository,
          times: 1,
          files: ['ruddr_server/test/reviews/a_test.dart'],
        );
      } on FlakesException catch (error) {
        refused = error.message;
      }

      expect(
        refused,
        startsWith('no part runs ruddr_server/test/reviews/a_test.dart'),
      );
    },
  );

  test(
    'Given this repository, whose app, client, server and units parts run tests, '
    'when a hunt of every test is dealt and read back as the table\'s job reads it, '
    'then it\'s the same 40 machines, with each of the four parts among them.',
    () {
      final jobs = flakeJobs(Directory.current.parent.path, times: 2);

      final read = flakeJobsOf(flakeMatrix(jobs));

      expect(
        [
          [for (final job in read) '$job'],
          {for (final job in read) job.part},
        ],
        [
          [for (final job in jobs) '$job'],
          {'app', 'client', 'server', 'units'},
        ],
      );
      expect(read, hasLength(40));
    },
  );

  /// A machine of [part]'s, its first, with [runs].
  FlakeJob machine(String part, List<String> runs) => (
    part: part,
    place: 1,
    from: part == 'app' ? 'ruddr_flutter' : 'ruddr_server',
    needs: '',
    packages: '',
    runs: runs,
  );

  /// The hunt's reports of [part]'s first machine: each run's json events,
  /// a line each, with how it ended, `<exit> <seconds>`, null for one that
  /// didn't.
  Future<Directory> reportsOf(
    String part,
    List<({List<String> events, String? ended})> runs,
  ) async {
    final reports = Directory(await scratchFolder('reports'));
    for (final (index, run) in runs.indexed) {
      final at = '${reports.path}/$part-1/${index + 1}';
      await File('$at.json').create(recursive: true);
      await File('$at.json').writeAsString('${run.events.join('\n')}\n');
      if (run.ended case final ended?) {
        await File('$at.ended').writeAsString('$ended\n');
      }
    }
    return reports;
  }

  /// A report's start, and its suite at [path], its number 0.
  List<String> suite(String path) => [
    '{"type":"start","time":0}',
    jsonEncode({
      'type': 'suite',
      'suite': {'id': 0, 'path': path},
    }),
  ];

  /// Test [id], [name], starting in suite 0.
  String starts(int id, String name) => jsonEncode({
    'type': 'testStart',
    'test': {'id': id, 'name': name, 'suiteID': 0},
  });

  /// Test [id] failing with [words].
  String fails(int id, String words) =>
      jsonEncode({'type': 'error', 'testID': id, 'error': words});

  /// Test [id] printing [words].
  String prints(int id, String words) =>
      jsonEncode({'type': 'print', 'testID': id, 'message': words});

  /// Test [id]'s end, with [result].
  String ends(
    int id,
    String result, {
    bool hidden = false,
    bool skipped = false,
  }) => jsonEncode({
    'type': 'testDone',
    'testID': id,
    'result': result,
    'hidden': hidden,
    'skipped': skipped,
  });

  test(
    'Given three runs of a batch, in which test/chats/a_test.dart\'s "a rest" fails in the second alone, '
    'and in which its "a wait" fails each time, its "a start" passes each time and its "a core" is skipped, '
    'when the hunt\'s table is written, '
    'then "a rest" is flaky, 1 of 3, with the second run\'s words, "a wait" stands apart as broken, 3 of 3, and 3 tests ran.',
    () async {
      List<String> run({required bool restFails}) => [
        ...suite('.dart_tool/test_batches/batch_026_test.dart'),
        starts(1, 'loading .dart_tool/test_batches/batch_026_test.dart'),
        ends(1, 'success', hidden: true),
        starts(2, 'test/chats/a_test.dart a rest'),
        if (restFails) fails(2, 'waited for chat 1 | t1 ended\n\n  at `end`'),
        ends(2, restFails ? 'error' : 'success'),
        starts(3, 'test/chats/a_test.dart a wait'),
        fails(3, 'Expected: <2>\n  Actual: <1>\n'),
        ends(3, 'failure'),
        starts(4, 'test/chats/a_test.dart a start'),
        ends(4, 'success'),
        starts(5, 'test/chats/a_test.dart a core'),
        ends(5, 'success', skipped: true),
      ];
      final reports = await reportsOf('server', [
        (events: run(restFails: false), ended: '1 60'),
        (events: run(restFails: true), ended: '1 61'),
        (events: run(restFails: false), ended: '1 62'),
      ]);

      final table = flakesTable([
        machine('server', ['3/4', '2/5', '1/6']),
      ], reports);

      expect(table, r'''
# 1 flaky test

3 tests ran, in 3 of 3 runs.

| Test | Failed | Its first failure |
|---|---|---|
| `ruddr_server/test/chats/a_test.dart`<br>`a rest` | 1 of 3 | server 1, run 2: `server 2/5`<br>`waited for chat 1 \| t1 ended`<br>`  at 'end'` |

## 1 broken test

Failed every time they ran, so they aren't flaky.

| Test | Failed | Its first failure |
|---|---|---|
| `ruddr_server/test/chats/a_test.dart`<br>`a wait` | 3 of 3 | server 1, run 1: `server 3/4`<br>`Expected: <2>`<br>`  Actual: <1>` |
''');
    },
  );

  test(
    'Given a test that passes in its first run, hangs in its second, which is stopped at 1200 s, and is under way in its third as a check cuts the hunt short, before a fourth, '
    'when the hunt\'s table is written, '
    'then it\'s flaky, 1 of 2, as it never ended in the second, and 2 of the 4 runs didn\'t end.',
    () async {
      const file = 'test/chats/a_test.dart';
      final reports = await reportsOf('server', [
        (
          events: [
            ...suite(file),
            starts(1, 'a rest'),
            ends(1, 'success'),
          ],
          ended: '0 9',
        ),
        (events: [...suite(file), starts(1, 'a rest')], ended: '124 1200'),
        (
          events: [...suite(file), starts(1, 'a rest'), '{"type":"testD'],
          ended: null,
        ),
      ]);

      final table = flakesTable([
        machine('server', [
          for (var run = 0; run < 4; run++) 'alone:$file',
        ]),
      ], reports);

      expect(table, r'''
# 1 flaky test

1 test ran, in 2 of 4 runs.

The other 2 runs didn't end: the hunt gave way to a unit's check, or a machine was lost: server 1, 2.

| Test | Failed | Its first failure |
|---|---|---|
| `ruddr_server/test/chats/a_test.dart`<br>`a rest` | 1 of 2 | server 1, run 2: `server alone:test/chats/a_test.dart`<br>`never ended: its run was stopped after 1200 s` |
''');
    },
  );

  test(
    'Given a widget test that passes in one run and fails in the next, its exception printed and its error saying only that it\'s above, '
    'when the hunt\'s table is written, '
    'then its first failure is the exception\'s words, without its stack, and its file is the app\'s.',
    () async {
      const file =
          '/home/runner/work/ruddr/ruddr_flutter/test/shell/a_test.dart';
      final reports = await reportsOf('app', [
        (
          events: [...suite(file), starts(1, 'a rail'), ends(1, 'success')],
          ended: '0 300',
        ),
        (
          events: [
            ...suite(file),
            starts(1, 'a rail'),
            prints(1, 'a line of its own'),
            prints(
              1,
              '══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞═══\n'
              'The following TestFailure was thrown running a test:\n'
              'Expected: exactly one matching candidate\n'
              '\n'
              'When the exception was thrown, this was the stack:\n'
              '#4      main.<anonymous closure>',
            ),
            fails(1, 'Test failed. See exception logs above.\nThe test'),
            ends(1, 'error'),
          ],
          ended: '1 301',
        ),
      ]);

      final table = flakesTable([
        machine('app', ['1/11', '1/12']),
      ], reports);

      expect(
        table,
        endsWith(
          '| `ruddr_flutter/test/shell/a_test.dart`<br>`a rail` | 1 of 2 | app 1, run 2: `app 1/12`<br>`The following TestFailure was thrown running a test:`<br>`Expected: exactly one matching candidate` |\n',
        ),
      );
    },
  );

  test(
    'Given a units run whose report holds two files\' own, one after another, a test of the second failing after it ended, and another run of the two passing, '
    'when the hunt\'s table is written, '
    'then that test, of the second file, is the one flaky test.',
    () async {
      List<String> run({required bool lateError}) => [
        ...suite('test/units/a_test.dart'),
        starts(1, 'a land'),
        ends(1, 'success'),
        ...suite('test/units/b_test.dart'),
        starts(1, 'a queue'),
        ends(1, 'success'),
        if (lateError) fails(1, 'Bad state: closed'),
      ];
      final reports = await reportsOf('units', [
        (events: run(lateError: true), ended: '1 200'),
        (events: run(lateError: false), ended: '0 200'),
      ]);

      final table = flakesTable([
        machine('units', ['1/4', '1/5']),
      ], reports);

      expect(table, r'''
# 1 flaky test

2 tests ran, in 2 of 2 runs.

| Test | Failed | Its first failure |
|---|---|---|
| `ruddr_server/test/units/b_test.dart`<br>`a queue` | 1 of 2 | units 1, run 1: `units 1/4`<br>`Bad state: closed` |
''');
    },
  );

  test(
    'Given a run that failed with exit 70 before any test ran, '
    'when the hunt\'s table is written, '
    'then it names no flaky test, and the run that failed.',
    () async {
      final reports = await reportsOf('units', [
        (events: const [], ended: '70 12'),
      ]);

      final table = flakesTable([
        machine('units', ['1/4']),
      ], reports);

      expect(table, r'''
# No flaky tests

No tests ran, in 1 of 1 run.

## 1 run that failed with no test failing

- units 1, run 1: `units 1/4`: exit 70 after 12 s
''');
    },
  );

  /// A checkout whose tool/ci holds flakes.sh, server.sh and fetch.sh, and
  /// a units.sh that is [units]; with a dart on its PATH that notes each
  /// call in `calls`, from its folder there, gives
  /// `.dart_tool/batch_test.dart` for the batches it's asked for, and, as
  /// it runs tests, does what [tests], a bash's script given its words,
  /// says.
  Future<String> checkoutOf({
    String units = '#!/bin/sh\n',
    String tests = '',
  }) async {
    final checkout = await scratchFolder('checkout');
    for (final script in [
      inRepository('tool/ci/flakes.sh'),
      inRepository('tool/ci/server.sh'),
      inRepository('tool/ci/fetch.sh'),
    ]) {
      copyExecutable(script, '$checkout/tool/ci/${script.split('/').last}');
    }
    writeExecutable('$checkout/tool/ci/units.sh', units);
    await Directory('$checkout/ruddr_client').create();
    await Directory('$checkout/ruddr_server').create();
    writeExecutable('$checkout/bin/dart', '''
#!/bin/bash
case "\$*" in
  *test_batches.dart*) echo .dart_tool/batch_test.dart ;;
  pub* | *ci_hooks.dart*) exit 0 ;;
esac
echo "\${PWD##*/}: \$*" >> "$checkout/calls"
[ "\$1" = test ] || exit 0
cd "$checkout"
$tests
''');
    return checkout;
  }

  /// tool/ci/flakes.sh run in [checkout] on [words], each run ended after
  /// [limit], its test jobs [jobs].
  Future<ProcessResult> hunt(
    String checkout,
    List<String> words, {
    String limit = '1m',
    String jobs = '2',
  }) => Process.run(
    '$checkout/tool/ci/flakes.sh',
    words,
    workingDirectory: checkout,
    environment: {
      'PATH': '$checkout/bin:${Platform.environment['PATH']}',
      'FLAKES_LIMIT': limit,
      'RUDDR_TEST_JOBS': jobs,
    },
  );

  group(
    'Given a checkout whose units.sh fails with exit 3 on job 1 of 4 and passes on job 2 of 5, '
    'when a machine of the hunt runs the two,',
    () {
      late String checkout;
      late int exit;

      setUpAll(() async {
        checkout = await checkoutOf(
          units: r'''
#!/bin/sh
echo "$*" > "$RUDDR_TESTS_REPORT"
[ "$*" != '1 4' ] || exit 3
''',
        );
        final ran = await hunt(checkout, [
          'units',
          '$checkout/units-1',
          '1/4',
          '2/5',
        ]);
        exit = ran.exitCode;
      });

      test('then it passes, whatever they found.', () {
        expect(exit, 0);
      });

      test('then each run wrote its report, and the exit it ended with.', () {
        expect(
          [
            for (final at in [1, 2])
              '${File('$checkout/units-1/$at.json').readAsStringSync().trim()}: '
                  '${File('$checkout/units-1/$at.ended').readAsStringSync().split(' ').first}',
          ],
          ['1 4: 3', '2 5: 0'],
        );
      });
    },
  );

  test(
    'Given a checkout whose units.sh goes on till it\'s ended, '
    'when a machine of the hunt makes two runs of it, each with a second at most, '
    'then each is stopped, with timeout\'s exit, 124, and the machine passes.',
    () async {
      final checkout = await checkoutOf(
        units: '#!/bin/sh\nexec sleep 1000\n',
      );

      final ran = await hunt(checkout, [
        'units',
        '$checkout/units-1',
        '1/4',
        '2/5',
      ], limit: '1s');

      expect(
        [
          ran.exitCode,
          for (final at in [1, 2])
            File(
              '$checkout/units-1/$at.ended',
            ).readAsStringSync().split(' ').first,
        ],
        [0, '124', '124'],
      );
    },
  );

  /// What a stand-in dart does as its tests hang (mechanics only): the
  /// limit of its run comes now, as timeout, which leads its process group,
  /// takes an ALRM for it; and it goes on as dart test does, past a first
  /// TERM, till a second, or for half a minute when none comes.
  const hangs = r'''
asked=0
trap 'asked=$((asked + 1)); if [ "$asked" = 2 ]; then exit 143; fi' TERM
kill -ALRM $(ps -o pgid= -p $$)
for ((tenth = 0; tenth < 300; tenth++)); do sleep 0.1; done
''';

  test(
    'Given a server checkout whose dart test goes on past a first TERM, as it does while a test of its own hangs, '
    'when a machine of the hunt runs its jobs 1 of 4 and 1 of 5, and each is stopped at its limit, '
    'then the second starts once the first\'s dart test is gone.',
    () async {
      final checkout = await checkoutOf(
        tests: '''
before=\$(cat going 2> /dev/null)
if [ -n "\$before" ] && kill -0 "\$before" 2> /dev/null; then
  echo "job 1 of \$7 beside the run before it" >> starts
else
  echo "job 1 of \$7" >> starts
fi
echo "\$\$" > going
$hangs''',
      );

      await hunt(checkout, ['server', '$checkout/server-1', '1/4', '1/5']);

      expect(File('$checkout/starts').readAsLinesSync(), [
        'job 1 of 4',
        'job 1 of 5',
      ]);
    },
  );

  group(
    'Given a units checkout in which test/units/a_test.dart\'s "a start" passes and its "a rest" hangs, and test/units/b_test.dart is loading, '
    'when a machine of the hunt runs the two, and is stopped at its limit, its process group told to end once more as the two\'s reports join its own,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await checkoutOf(
          units: File(
            inRepository('tool/ci/units.sh'),
          ).readAsStringSync(),
          // a_test.dart's report ends in a line cut short, and
          // b_test.dart's before it counts its files.
          tests:
              '''
for word; do
  case \$word in json:*) report=\${word#json:} ;; esac
done
case \$* in
  *b_test.dart)
    echo '{"type":"start","time":0}' > "\$report"
    touch loading
    while :; do sleep 0.1; done ;;
esac
cat > "\$report" << 'REPORT'
${[
                ...suite('test/units/a_test.dart'),
                '{"count":1,"type":"allSuites"}',
                starts(1, 'a start'),
                ends(1, 'success'),
                starts(2, 'a rest'),
              ].join('\n')}
REPORT
printf '{"type":"pri' >> "\$report"
until [ -e loading ]; do sleep 0.1; done
$hangs''',
        );
        for (final name in ['a_test.dart', 'b_test.dart']) {
          await File(
            '$checkout/ruddr_server/test/units/$name',
          ).create(recursive: true);
        }
        // timeout sends the script a TERM, then its whole group one, which
        // can come at any moment of its stop: here, as it copies a report.
        writeExecutable('$checkout/bin/head', r'''
#!/bin/bash
kill -TERM -- "-$(ps -o pgid= -p $$ | tr -d ' ')"
exec /usr/bin/head "$@"
''');
        await hunt(checkout, [
          'units',
          '$checkout/units-1',
          '1/1',
        ], jobs: '2');
      });

      test('then the table names "a rest", which never ended.', () {
        final table = flakesTable([
          machine('units', ['1/1']),
        ], Directory(checkout));

        expect(
          table,
          stringContainsInOrder([
            '2 tests ran, in 1 of 1 run.',
            '| `ruddr_server/test/units/a_test.dart`<br>`a rest` | 1 of 1 |',
            '`never ended: its run was stopped after ',
          ]),
        );
      });

      test(
        'then its report holds whole lines alone, and none of test/units/b_test.dart\'s, which counted no files yet.',
        () {
          final lines = File(
            '$checkout/units-1/1.json',
          ).readAsLinesSync().map(jsonDecode).toList();

          expect(
            [for (final line in lines) (line as Map)['type']],
            [
              // The job's own, which names its files.
              'start', 'allSuites', 'suite', 'suite',
              // test/units/a_test.dart's.
              'start', 'suite', 'allSuites', 'testStart', 'testDone',
              'testStart',
            ],
          );
        },
      );
    },
  );

  const serverFolders = 'test/transcripts test/chats test/agents test/machine';

  test(
    'Given a server checkout, '
    'when a machine of the hunt runs its job 2 of 9, '
    'then the job\'s files go in 45 batches, 5 a job, so others share each file\'s, with a report of their own.',
    () async {
      final checkout = await checkoutOf();

      await hunt(checkout, ['server', '$checkout/server-1', '2/9']);

      expect(File('$checkout/calls').readAsLinesSync(), [
        'ruddr_server: run tool/grok_sdk.dart',
        'ruddr_server: run tool/test_batches.dart --batches 45 $serverFolders',
        'ruddr_server: test -j 2 -x here --total-shards 9 --shard-index 1 --shard-by-suite --file-reporter json:$checkout/server-1/1.json .dart_tool/batch_test.dart',
      ]);
    },
  );

  test(
    'Given a server checkout, '
    'when a machine of the hunt runs test/chats/a_test.dart in its batch, '
    'then it runs the batch of the check\'s 40 that holds it, with a report of its own.',
    () async {
      final checkout = await checkoutOf();

      await hunt(checkout, [
        'server',
        '$checkout/server-1',
        'batch:test/chats/a_test.dart',
      ]);

      expect(File('$checkout/calls').readAsLinesSync(), [
        'ruddr_server: run tool/grok_sdk.dart',
        'ruddr_server: run tool/test_batches.dart --batches 40 $serverFolders -- test/chats/a_test.dart',
        'ruddr_server: test -j 2 -x here --total-shards 1 --shard-index 0 --shard-by-suite --file-reporter json:$checkout/server-1/1.json .dart_tool/batch_test.dart',
      ]);
    },
  );

  test(
    'Given a server checkout, '
    'when a machine of the hunt runs test/chats/a_test.dart alone, '
    'then dart test runs it by its path, with a report of its own.',
    () async {
      final checkout = await checkoutOf();

      await hunt(checkout, [
        'server',
        '$checkout/server-1',
        'alone:test/chats/a_test.dart',
      ]);

      expect(File('$checkout/calls').readAsLinesSync(), [
        'ruddr_server: test -j 1 -x here --file-reporter json:$checkout/server-1/1.json test/chats/a_test.dart',
      ]);
    },
  );

  /// The workflow at [path].
  YamlMap workflow(String path) =>
      loadYaml(File(path).readAsStringSync()) as YamlMap;

  test(
    'Given the hunt\'s workflow and the checks\', '
    'when a check of a unit is requested, '
    'then the hunt\'s workflow runs on it by its name, in the hunt\'s group, ending the hunt under way.',
    () {
      final hunt = workflow(inRepository('.github/workflows/flakes.yml'));
      final checks = workflow(inRepository('.github/workflows/ci.yml'));

      expect(
        [
          hunt['on']['workflow_run'],
          hunt['concurrency'],
          hunt['jobs']['deal']['if'],
        ],
        [
          {
            'workflows': [checks['name']],
            'types': ['requested'],
          },
          {
            'group': 'flakes',
            'cancel-in-progress': r"${{ github.event_name == 'workflow_run' }}",
          },
          "github.event_name == 'workflow_dispatch'",
        ],
      );
    },
  );

  /// The deal job's step [id], run in [folder] as GitHub runs a bash step,
  /// with [bin] first on its PATH and [environment]: its exit, what it gave
  /// as outputs, and what it wrote in the hunt's summary.
  Future<({int exit, String outputs, String summary})> dealStep(
    String id, {
    required String folder,
    required Map<String, String> environment,
  }) async {
    final step =
        (workflow(
                  inRepository('.github/workflows/flakes.yml'),
                )['jobs']['deal']['steps']
                as YamlList)
            .singleWhere((step) => (step as YamlMap)['id'] == id);
    final script = File('$folder/step.sh')
      ..writeAsStringSync(step['run'] as String);
    final outputs = File('$folder/outputs')..createSync();
    final summary = File('$folder/summary')..createSync();
    final ran = await Process.run(
      'bash',
      ['--noprofile', '--norc', '-eo', 'pipefail', script.path],
      workingDirectory: folder,
      environment: {
        'PATH': '$folder/bin:${Platform.environment['PATH']}',
        'GITHUB_REPOSITORY': 'atlas/harbor',
        'GITHUB_OUTPUT': outputs.path,
        'GITHUB_STEP_SUMMARY': summary.path,
        ...environment,
      },
    );
    return (
      exit: ran.exitCode,
      outputs: outputs.readAsStringSync(),
      summary: summary.readAsStringSync(),
    );
  }

  test(
    'Given GitHub\'s runs of the checks, unit/A1\'s ended and unit/S2\'s under way, '
    'when the hunt\'s first step looks at them, '
    'then the hunt ends green with nothing dealt, its summary naming unit/S2\'s check.',
    () async {
      final folder = await scratchFolder('step');
      File('$folder/runs.json').writeAsStringSync(
        jsonEncode({
          'workflow_runs': [
            {'status': 'in_progress', 'head_branch': 'unit/S2'},
            {'status': 'completed', 'head_branch': 'unit/A1'},
          ],
        }),
      );
      // A gh that gives those runs as `gh api` does, by the words asked.
      writeExecutable(
        '$folder/bin/gh',
        '#!/bin/sh\nexec jq -r "\$4" "$folder/runs.json"\n',
      );

      final step = await dealStep('checks', folder: folder, environment: {});

      expect(step, (
        exit: 0,
        outputs: '',
        summary:
            'Nothing ran: the check of unit/S2 is running. Start the hunt once it ends.\n',
      ));
    },
  );

  test(
    'Given a deal that fails with no word of its own, as on a workflow it can\'t read, '
    'when the hunt\'s deal step runs it, '
    'then the hunt ends green with nothing dealt, its summary saying so.',
    () async {
      final folder = await scratchFolder('step');
      await Directory('$folder/ruddr_server').create();
      writeExecutable(
        '$folder/bin/dart',
        '#!/bin/sh\necho "Unhandled exception" >&2\nexit 255\n',
      );

      final step = await dealStep(
        'deal',
        folder: folder,
        environment: {'TIMES': '5', 'FILES': '', 'COMPANY': 'alone'},
      );

      expect(step, (
        exit: 0,
        outputs: '',
        summary: 'Nothing ran: the deal failed, and its log says why.\n',
      ));
    },
  );

  test(
    'Given a deal that refuses a file no part runs, '
    'when the hunt\'s deal step runs it, '
    'then the hunt ends green with nothing dealt, its summary saying why.',
    () async {
      final folder = await scratchFolder('step');
      await Directory('$folder/ruddr_server').create();
      writeExecutable(
        '$folder/bin/dart',
        '#!/bin/sh\necho "Nothing ran: no part runs \$6."\nexit 1\n',
      );

      final step = await dealStep(
        'deal',
        folder: folder,
        environment: {
          'TIMES': '5',
          'FILES': 'ruddr_server/test/reviews/a_test.dart',
          'COMPANY': 'alone',
        },
      );

      expect(step, (
        exit: 0,
        outputs: '',
        summary:
            'Nothing ran: no part runs ruddr_server/test/reviews/a_test.dart.\n',
      ));
    },
  );
}
