import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../projects/support/folders.dart';
import '../support/executables.dart';
import 'support/app_suite.dart';

/// The deal of a part's test files by the seconds each took in the check's
/// recent runs (A469; tool/ci/seconds.py, tool/ci/seconds.sh), so its jobs,
/// and a job's processes, end together.
void main() {
  /// The repository's file at [path], from its root.
  String inRepository(String path) => '${Directory.current.parent.path}/$path';

  /// tool/ci/seconds.py run with [arguments], [files] on its stdin, a path
  /// a line: its stdout's lines.
  Future<List<String>> seconds(
    List<String> arguments, {
    List<String> files = const [],
  }) async {
    final run = await Process.start('python3', [
      inRepository('tool/ci/seconds.py'),
      ...arguments,
    ]);
    run.stdin.write(files.map((file) => '$file\n').join());
    await run.stdin.close();
    final (out, err, exit) = await (
      run.stdout.transform(const SystemEncoding().decoder).join(),
      run.stderr.transform(const SystemEncoding().decoder).join(),
      run.exitCode,
    ).wait;
    if (exit != 0) {
      throw StateError('seconds.py ${arguments.join(' ')}: $err');
    }
    return out.split('\n').where((line) => line.isNotEmpty).toList();
  }

  group(
    'Given a table where test/shell/a_test.dart took 50 s, test/shell/b_test.dart 40, and test/model/c_test.dart, d_test.dart and e_test.dart 3, 2 and 1,',
    () {
      late String table;

      setUp(() async {
        table = '${await scratchFolder('table')}/seconds.txt';
        await File(table).writeAsString(
          '50 test/shell/a_test.dart\n'
          '40 test/shell/b_test.dart\n'
          '3 test/model/c_test.dart\n'
          '2 test/model/d_test.dart\n'
          '1 test/model/e_test.dart\n',
        );
      });

      test(
        'when job 2 of 2, of 2 processes, deals those five and test/shell/n_test.dart, which the table hasn\'t, '
        'then n_test.dart costs its folder\'s median, 45 s, and goes first, in a batch of its own, then b_test.dart and e_test.dart (A469).',
        () async {
          final job = await seconds(
            ['deal', '2', '2', '2', '10', table],
            files: [
              'test/shell/a_test.dart',
              'test/shell/b_test.dart',
              'test/model/c_test.dart',
              'test/model/d_test.dart',
              'test/model/e_test.dart',
              'test/shell/n_test.dart',
            ],
          );

          expect(job, [
            '0 test/shell/n_test.dart',
            '1 test/shell/b_test.dart',
            '1 test/model/e_test.dart',
          ]);
        },
      );

      test(
        'when job 1 of 2, of 2 processes, deals the same six, '
        'then a_test.dart goes first, in a batch of its own, then c_test.dart and d_test.dart (A469).',
        () async {
          final job = await seconds(
            ['deal', '1', '2', '2', '10', table],
            files: [
              'test/shell/a_test.dart',
              'test/shell/b_test.dart',
              'test/model/c_test.dart',
              'test/model/d_test.dart',
              'test/model/e_test.dart',
              'test/shell/n_test.dart',
            ],
          );

          expect(job, [
            '0 test/shell/a_test.dart',
            '1 test/model/c_test.dart',
            '1 test/model/d_test.dart',
          ]);
        },
      );
    },
  );

  group(
    'Given no table, and the files test/a_test.dart to test/g_test.dart,',
    () {
      late String missing;

      setUp(() async {
        missing = '${await scratchFolder('table')}/seconds.txt';
      });

      test(
        'when job 1 of 3, of 4 processes, deals them, '
        'then it takes the first and every third after it by path, a batch each, as the deal by path did (A469).',
        () async {
          final job = await seconds(
            ['deal', '1', '3', '4', '10', missing],
            files: [
              'test/g_test.dart',
              'test/a_test.dart',
              'test/b_test.dart',
              'test/c_test.dart',
              'test/d_test.dart',
              'test/e_test.dart',
              'test/f_test.dart',
            ],
          );

          expect(job, [
            '0 test/a_test.dart',
            '1 test/d_test.dart',
            '2 test/g_test.dart',
          ]);
        },
      );

      test(
        'when job 2 of 3, of 4 processes, deals them, '
        'then it takes the second and every third after it by path (A469).',
        () async {
          final job = await seconds(
            ['deal', '2', '3', '4', '10', missing],
            files: [
              'test/g_test.dart',
              'test/a_test.dart',
              'test/b_test.dart',
              'test/c_test.dart',
              'test/d_test.dart',
              'test/e_test.dart',
              'test/f_test.dart',
            ],
          );

          expect(job, ['0 test/b_test.dart', '1 test/e_test.dart']);
        },
      );
    },
  );

  group(
    'Given a table of 90 files of test/shell, test/phone and test/model, the nth taking n seconds, and 7 files of test/fidelity it hasn\'t,',
    () {
      late String table;
      late List<String> files;

      setUp(() async {
        table = '${await scratchFolder('table')}/seconds.txt';
        final known = [
          for (var n = 1; n <= 90; n++)
            'test/${['shell', 'phone', 'model'][n % 3]}/f${n}_test.dart',
        ];
        await File(table).writeAsString(
          [for (var n = 1; n <= 90; n++) '$n ${known[n - 1]}\n'].join(),
        );
        files = [
          ...known,
          for (var n = 1; n <= 7; n++) 'test/fidelity/g${n}_test.dart',
        ];
      });

      test(
        'when each of 4 jobs, of 2 processes, deals the 97, '
        'then together they deal each file once, at most 10 to a batch (A469).',
        () async {
          final jobs = [
            for (final shard in ['1', '2', '3', '4'])
              await seconds([
                'deal',
                shard,
                '4',
                '2',
                '10',
                table,
              ], files: files),
          ];
          final batches = <String, int>{};
          for (final (shard, job) in jobs.indexed) {
            for (final line in job) {
              final batch = '$shard ${line.split(' ').first}';
              batches[batch] = (batches[batch] ?? 0) + 1;
            }
          }

          expect(
            [
              [
                for (final job in jobs)
                  for (final line in job) line.split(' ').last,
              ]..sort(),
              batches.values.every((count) => count <= 10),
            ],
            [
              [...files]..sort(),
              true,
            ],
          );
        },
      );
    },
  );

  test(
    'Given a json report of test/a_test.dart, loading at 1000 ms and its tests ending at 4500, and test/b_test.dart, cut short after its loading at 5000, '
    'when seconds.py reads each file\'s seconds in it, '
    'then a_test.dart took 3.5 s, and b_test.dart 0, as far as it came (A469).',
    () async {
      final folder = await scratchFolder('app');
      final report = File('$folder/report.json');
      await report.writeAsString(
        [
          '{"suite":{"id":0,"platform":"vm","path":"$folder/test/a_test.dart"},"type":"suite","time":900}',
          '{"suite":{"id":1,"platform":"vm","path":"$folder/test/b_test.dart"},"type":"suite","time":900}',
          '{"test":{"id":2,"name":"loading a","suiteID":0,"groupIDs":[]},"type":"testStart","time":1000}',
          '{"testID":2,"result":"success","hidden":true,"type":"testDone","time":1200}',
          '{"test":{"id":3,"name":"a test","suiteID":0,"groupIDs":[]},"type":"testStart","time":1200}',
          '{"testID":3,"result":"success","hidden":false,"type":"testDone","time":4500}',
          '{"test":{"id":4,"name":"loading b","suiteID":1,"groupIDs":[]},"type":"testStart","time":5000}',
          '{"testID":4,"result":"suc',
        ].join('\n'),
      );

      final took = await seconds(['took', report.path, folder]);

      expect(took, ['3.500 test/a_test.dart', '0.000 test/b_test.dart']);
    },
  );

  test(
    'Given three jobs\' seconds, where test/a_test.dart took 3, 9 and 4 s and test/b_test.dart 20 and 30, '
    'when seconds.py makes their table, '
    'then each file has its median, the longest first (A469).',
    () async {
      final folder = await scratchFolder('took');
      await File(
        '$folder/1.txt',
      ).writeAsString('3 test/a_test.dart\n20 test/b_test.dart\n');
      await File('$folder/2.txt').writeAsString('9 test/a_test.dart\n');
      await File(
        '$folder/3.txt',
      ).writeAsString('4 test/a_test.dart\n30 test/b_test.dart\n');

      await seconds([
        'table',
        '$folder/table.txt',
        '$folder/1.txt',
        '$folder/2.txt',
        '$folder/3.txt',
      ]);

      expect(File('$folder/table.txt').readAsLinesSync(), [
        '25.000 test/b_test.dart',
        '4.000 test/a_test.dart',
      ]);
    },
  );

  /// A checkout holding tool/ci/seconds.sh and seconds.py, with a gh on its
  /// PATH whose `run list` prints [listed] and exits [listExit], and whose
  /// `run download <run> … --dir <folder>` writes the files [kept] gives
  /// that run into <folder>/took-app-1. Returns the checkout.
  Future<String> checkoutWithRuns({
    required String listed,
    int listExit = 0,
    required Map<String, Map<String, String>> kept,
  }) async {
    final checkout = await scratchFolder('checkout');
    copyExecutable(
      inRepository('tool/ci/seconds.sh'),
      '$checkout/tool/ci/seconds.sh',
    );
    copyExecutable(
      inRepository('tool/ci/seconds.py'),
      '$checkout/tool/ci/seconds.py',
    );
    final runs = await Directory('$checkout/runs').create();
    for (final MapEntry(key: run, value: files) in kept.entries) {
      for (final MapEntry(key: name, value: text) in files.entries) {
        await File(
          '${runs.path}/$run/$name',
        ).create(recursive: true).then((file) => file.writeAsString(text));
      }
    }
    writeExecutable('$checkout/bin/gh', '''#!/usr/bin/env bash
case "\$1 \$2" in
  "run list") printf '%s' '$listed'; exit $listExit ;;
  "run download")
    run=\$3
    while [ \$# -gt 0 ]; do [ "\$1" = --dir ] && dir=\$2; shift; done
    [ -d "${runs.path}/\$run" ] || { echo "no artifact matches" >&2; exit 1; }
    mkdir -p "\$dir/took-app-1"
    cp "${runs.path}/\$run"/* "\$dir/took-app-1/"
    ;;
esac
''');
    return checkout;
  }

  test(
    'Given the last checks 10, 9, 8 and 7, of which 9 kept no seconds, and 10, 8 and 7 kept test/a_test.dart\'s as 2, 8 and 5 s, '
    'when tool/ci/seconds.sh makes the app\'s table, '
    'then it holds a_test.dart\'s median of 10\'s, 8\'s and 7\'s, 5 s, and passes (A469).',
    () async {
      final checkout = await checkoutWithRuns(
        listed: '10\n9\n8\n7\n',
        kept: {
          '10': {'app-1.txt': '2 test/a_test.dart\n'},
          '8': {'app-1.txt': '8 test/a_test.dart\n'},
          '7': {'app-1.txt': '5 test/a_test.dart\n'},
        },
      );

      final ran = await Process.run(
        '$checkout/tool/ci/seconds.sh',
        ['app', '$checkout/out/seconds-app.txt'],
        environment: {'PATH': '$checkout/bin:${Platform.environment['PATH']}'},
      );

      expect(
        [ran.exitCode, File('$checkout/out/seconds-app.txt').readAsLinesSync()],
        [
          0,
          ['5.000 test/a_test.dart'],
        ],
      );
    },
  );

  test(
    'Given a gh that can\'t list the checks\' runs, '
    'when tool/ci/seconds.sh makes the app\'s table, '
    'then it writes none, says so, and passes, as a table only deals better (A469).',
    () async {
      final checkout = await checkoutWithRuns(
        listed: '',
        listExit: 1,
        kept: {},
      );

      final ran = await Process.run(
        '$checkout/tool/ci/seconds.sh',
        ['app', '$checkout/out/seconds-app.txt'],
        environment: {'PATH': '$checkout/bin:${Platform.environment['PATH']}'},
      );

      expect(
        [
          ran.exitCode,
          File('$checkout/out/seconds-app.txt').existsSync(),
          ran.stdout,
        ],
        [0, false, contains('no table of app\'s')],
      );
    },
  );

  /// The steps of [job] in the workflow [text].
  List<YamlMap> stepsOf(String text, String job) => [
    for (final step
        in (loadYaml(text) as YamlMap)['jobs'][job]['steps'] as YamlList)
      step as YamlMap,
  ];

  /// Those of [steps] that use the action [action].
  List<YamlMap> using(List<YamlMap> steps, String action) => [
    for (final step in steps)
      if ('${step['uses']}'.startsWith('$action@')) step,
  ];

  group('Given the workflow that runs after a land and the checks\',', () {
    late List<YamlMap> after;
    late List<YamlMap> project;
    late List<YamlMap> app;

    setUpAll(() {
      final checks = File(
        inRepository('.github/workflows/ci.yml'),
      ).readAsStringSync();
      after = stepsOf(
        File(inRepository('.github/workflows/after.yml')).readAsStringSync(),
        'seconds',
      );
      project = stepsOf(checks, 'project');
      app = stepsOf(checks, 'app');
    });

    group('when GitHub reads their steps,', () {
      late YamlMap kept;
      late YamlMap found;
      late YamlMap restored;

      setUpAll(() {
        kept = using(after, 'actions/cache/save').single;
        found = using(project, 'actions/cache/restore').single;
        restored = using(app, 'actions/cache/restore').single;
      });

      test(
        'then the project job looks up the newest table a land kept, by its key\'s start and its folder (A469).',
        () {
          expect(
            [
              '${kept['with']['key']}'.startsWith(
                '${found['with']['restore-keys']}',
              ),
              found['with']['path'],
              found['with']['lookup-only'],
            ],
            [true, kept['with']['path'], true],
          );
        },
      );

      test(
        'then each app job restores the one the project job found and no other, and fails where it can\'t, so no two jobs deal by different tables (A469).',
        () {
          expect(
            [
              restored['with']['key'],
              restored['with']['restore-keys'],
              restored['with']['path'],
              restored['with']['fail-on-cache-miss'],
              restored['if'],
            ],
            [
              r'${{ needs.project.outputs.seconds }}',
              null,
              kept['with']['path'],
              true,
              "needs.project.outputs.seconds != ''",
            ],
          );
        },
      );
    });
  });

  /// Runs after.yml's step that makes the table, as GitHub runs a bash
  /// step, in [checkout] ([checkoutWithRuns]): its exit, and what it gives
  /// the steps after it.
  Future<(int, String)> madeAfterALand(String checkout) async {
    final step = stepsOf(
      File(inRepository('.github/workflows/after.yml')).readAsStringSync(),
      'seconds',
    ).singleWhere((step) => step['id'] == 'table');
    final script = File('$checkout/step.sh')
      ..writeAsStringSync(step['run'] as String);
    final output = File('$checkout/github-output')..createSync();
    final ran = await Process.run(
      'bash',
      ['--noprofile', '--norc', '-eo', 'pipefail', script.path],
      workingDirectory: checkout,
      environment: {
        'PATH': '$checkout/bin:${Platform.environment['PATH']}',
        'RUNNER_TEMP': '$checkout/temp',
        'GITHUB_OUTPUT': output.path,
      },
    );
    return (ran.exitCode, output.readAsStringSync());
  }

  test(
    'Given a last check that kept test/a_test.dart\'s seconds, '
    'when the run after a land makes the table, '
    'then it passes, and says there\'s one to keep (A469).',
    () async {
      final checkout = await checkoutWithRuns(
        listed: '10\n',
        kept: {
          '10': {'app-1.txt': '2 test/a_test.dart\n'},
        },
      );

      final made = await madeAfterALand(checkout);

      expect(made, (0, 'made=true\n'));
    },
  );

  test(
    'Given a last check that kept no seconds, '
    'when the run after a land makes the table, '
    'then it passes with none to keep, so the checks go on by the last one kept (A469).',
    () async {
      final checkout = await checkoutWithRuns(listed: '10\n', kept: {});

      final made = await madeAfterALand(checkout);

      expect(made, (0, ''));
    },
  );

  test(
    'Given the app\'s test files test/app_test.dart, test/licences_test.dart and test/model/m_test.dart, which pass, and a table where m_test.dart took 60 s and the others 1, '
    'when the app\'s job runs them in two processes, the table named in RUDDR_TESTS_SECONDS and RUDDR_TESTS_TOOK naming where their seconds go, '
    'then m_test.dart has the first batch to itself, and each file\'s seconds are written there (A469).',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/model/m_test.dart': passes,
      });
      final folder = await scratchFolder('seconds');
      await File('$folder/seconds-app.txt').writeAsString(
        '60 test/model/m_test.dart\n'
        '1 test/app_test.dart\n'
        '1 test/licences_test.dart\n',
      );

      final ran = await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1'],
        workingDirectory: suite.repository,
        environment: {
          ...suite.environment,
          'RUDDR_TEST_JOBS': '2',
          'RUDDR_TESTS_SECONDS': '$folder/seconds-app.txt',
          'RUDDR_TESTS_TOOK': '$folder/took/app-1.txt',
        },
      );

      expect(
        [
          ran.exitCode,
          [
            for (final line in '${ran.stdout}'.split('\n'))
              if (line.startsWith('[batch_000] ') && line.contains('loading'))
                line.substring(line.indexOf('ruddr_flutter/') + 14),
          ],
          [
            for (final line in File('$folder/took/app-1.txt').readAsLinesSync())
              line.split(' ').last,
          ]..sort(),
        ],
        [
          0,
          ['test/model/m_test.dart'],
          [
            'test/app_test.dart',
            'test/licences_test.dart',
            'test/model/m_test.dart',
          ],
        ],
      );
    },
  );
}
