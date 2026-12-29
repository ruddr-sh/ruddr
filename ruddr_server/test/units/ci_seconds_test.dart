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
    'Given a json report of the server\'s batch_004, loading at 1000 ms, then test/chats/a_test.dart\'s two tests from 3000 to 4500, and test/agents/b_test.dart\'s from 4500 to 9000, '
    'when seconds.py reads each file\'s seconds in it, '
    'then a_test.dart took 1.5 s and b_test.dart 4.5, and the batch\'s loading is no file\'s (S796).',
    () async {
      final folder = await scratchFolder('server');
      final report = File('$folder/report.json');
      const batch = '.dart_tool/test_batches/batch_004_test.dart';
      await report.writeAsString(
        [
          '{"suite":{"id":0,"platform":"vm","path":"$folder/$batch"},"type":"suite","time":900}',
          '{"test":{"id":1,"name":"loading $batch","suiteID":0,"groupIDs":[]},"type":"testStart","time":1000}',
          '{"testID":1,"result":"success","hidden":true,"type":"testDone","time":3000}',
          '{"test":{"id":2,"name":"test/chats/a_test.dart Given a chat, then it rests.","suiteID":0,"groupIDs":[]},"type":"testStart","time":3000}',
          '{"testID":2,"result":"success","hidden":false,"type":"testDone","time":4000}',
          '{"test":{"id":3,"name":"test/chats/a_test.dart Given two chats, then both rest.","suiteID":0,"groupIDs":[]},"type":"testStart","time":4000}',
          '{"testID":3,"result":"success","hidden":false,"type":"testDone","time":4500}',
          '{"test":{"id":4,"name":"test/agents/b_test.dart (setUpAll)","suiteID":0,"groupIDs":[]},"type":"testStart","time":4500}',
          '{"testID":4,"result":"success","hidden":true,"type":"testDone","time":9000}',
        ].join('\n'),
      );

      final took = await seconds(['took', report.path, folder]);

      expect(took, [
        '1.500 test/chats/a_test.dart',
        '4.500 test/agents/b_test.dart',
      ]);
    },
  );

  group(
    'Given a table where test/chats/a_test.dart took 50 s, b_test.dart 30, c_test.dart 20 and d_test.dart 5, and three batches: the first of d_test.dart and b_test.dart, the second of c_test.dart, the third of a_test.dart and test/chats/n_test.dart, which the table hasn\'t,',
    () {
      const batches = [
        'batch_000 test/chats/d_test.dart test/chats/b_test.dart',
        'batch_001 test/chats/c_test.dart',
        'batch_002 test/chats/a_test.dart test/chats/n_test.dart',
      ];
      late String table;

      setUp(() async {
        table = '${await scratchFolder('table')}/seconds.txt';
        await File(table).writeAsString(
          '50 test/chats/a_test.dart\n'
          '30 test/chats/b_test.dart\n'
          '20 test/chats/c_test.dart\n'
          '5 test/chats/d_test.dart\n',
        );
      });

      test(
        'when job 1 of 2 takes its share, '
        'then it has the third alone, which costs 75 s, n_test.dart its folder\'s median (S796).',
        () async {
          final share = await seconds(
            ['share', '1', '2', table],
            files: batches,
          );

          expect(share, ['batch_002']);
        },
      );

      test(
        'when job 2 of 2 takes its share, '
        'then it has the other two, the longest first (S796).',
        () async {
          final share = await seconds(
            ['share', '2', '2', table],
            files: batches,
          );

          expect(share, ['batch_000', 'batch_001']);
        },
      );
    },
  );

  test(
    'Given no table, and five batches of two files each, '
    'when job 2 of 3 takes its share, '
    'then it has the second and the fifth, in turn by path (S796).',
    () async {
      final share = await seconds(
        ['share', '2', '3', '${await scratchFolder('table')}/seconds.txt'],
        files: [
          'batch_000 test/a_test.dart test/f_test.dart',
          'batch_001 test/b_test.dart test/g_test.dart',
          'batch_002 test/c_test.dart test/h_test.dart',
          'batch_003 test/d_test.dart test/i_test.dart',
          'batch_004 test/e_test.dart test/j_test.dart',
        ],
      );

      expect(share, ['batch_001', 'batch_004']);
    },
  );

  test(
    'Given a dart test of a_test.dart and b_test.dart that passed and left no report, '
    'when seconds.py says how each file went, '
    'then a_test.dart failed and b_test.dart has no end yet, as nothing says they ran (S796).',
    () async {
      final went = await seconds([
        'ended',
        '0',
        '${await scratchFolder('units')}/report.json',
        '/srv/ruddr_server',
        'test/units/a_test.dart',
        'test/units/b_test.dart',
      ]);

      expect(went, [
        '1 0 test/units/a_test.dart',
        '- 0 test/units/b_test.dart',
      ]);
    },
  );

  test(
    'Given the report of a run of 20 s, whose batch_000 loaded in 4 s and ran its tests for 16, and whose batch_001 loaded in 5 and ran its for 3, '
    'when seconds.py says how its two slots were spent, '
    'then of their 40 s, 19 went to tests, 9 to loading, and 12 had nothing to run (S796).',
    () async {
      final report = File('${await scratchFolder('server')}/report.json');
      await report.writeAsString(
        [
          '{"test":{"id":1,"name":"loading batch_000_test.dart","suiteID":0},"type":"testStart","time":0}',
          '{"test":{"id":2,"name":"loading batch_001_test.dart","suiteID":1},"type":"testStart","time":0}',
          '{"testID":1,"result":"success","hidden":true,"type":"testDone","time":4000}',
          '{"test":{"id":3,"name":"a","suiteID":2},"type":"testStart","time":4000}',
          '{"testID":2,"result":"success","hidden":true,"type":"testDone","time":5000}',
          '{"test":{"id":4,"name":"b","suiteID":3},"type":"testStart","time":5000}',
          '{"testID":4,"result":"success","hidden":false,"type":"testDone","time":8000}',
          '{"testID":3,"result":"success","hidden":false,"type":"testDone","time":20000}',
          '{"success":true,"type":"done","time":20000}',
        ].join('\n'),
      );

      final spent = await seconds(['spent', report.path, '2']);

      expect(spent, [
        '20 s, 2 at once: 19 s of tests, 9 s loading, 12 s with nothing to run (30%)',
      ]);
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
  /// that run, each into <folder>/took-<its name>, those `--pattern` takes
  /// alone, as GitHub keeps them. Returns the checkout.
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
    while [ \$# -gt 0 ]; do
      case \$1 in --dir) dir=\$2 ;; --pattern) pattern=\$2 ;; esac
      shift
    done
    found=0
    for file in "${runs.path}/\$run"/*; do
      artifact=took-\$(basename "\$file" .txt)
      # shellcheck disable=SC2254 # the pattern as GitHub reads it
      case \$artifact in
        \$pattern)
          mkdir -p "\$dir/\$artifact"
          cp "\$file" "\$dir/\$artifact/"
          found=1
          ;;
      esac
    done
    [ "\$found" = 1 ] || { echo "no artifact matches" >&2; exit 1; }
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
    late List<YamlMap> units;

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
      units = stepsOf(checks, 'units');
    });

    group('when GitHub reads their steps,', () {
      late YamlMap kept;
      late YamlMap last;
      late YamlMap found;
      late List<YamlMap> restored;

      setUpAll(() {
        kept = using(after, 'actions/cache/save').single;
        last = using(after, 'actions/cache/restore').single;
        found = using(project, 'actions/cache/restore').single;
        restored = [
          using(app, 'actions/cache/restore').single,
          using(units, 'actions/cache/restore').single,
        ];
      });

      test(
        'then the run after a land starts from the newest tables one kept, by their key\'s start and their folder (L548).',
        () {
          expect(
            [
              '${kept['with']['key']}'.startsWith(
                '${last['with']['restore-keys']}',
              ),
              last['with']['path'],
              last['with']['lookup-only'],
            ],
            [true, kept['with']['path'], null],
          );
        },
      );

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
        'then each job of the app\'s and of the units\' restores the one the project job found and no other, and fails where it can\'t, so no two jobs deal by different tables (A469, L548).',
        () {
          expect(
            [
              for (final step in restored)
                [
                  step['with']['key'],
                  step['with']['restore-keys'],
                  step['with']['path'],
                  step['with']['fail-on-cache-miss'],
                  step['if'],
                ],
            ],
            everyElement([
              r'${{ needs.project.outputs.seconds }}',
              null,
              kept['with']['path'],
              true,
              "needs.project.outputs.seconds != ''",
            ]),
          );
        },
      );
    });
  });

  test(
    'Given the checks\' workflow, '
    'when GitHub reads the units job, '
    'then its tests are dealt by the units\' own table, and its files\' seconds are kept under the name the next table is made of (L548).',
    () {
      final units = stepsOf(
        File(inRepository('.github/workflows/ci.yml')).readAsStringSync(),
        'units',
      );

      expect(
        [
          units.singleWhere((step) => step['name'] == 'Its tests')['env'],
          [
            for (final step in using(units, 'actions/upload-artifact'))
              if ('${step['with']['name']}'.startsWith('took-'))
                (step['with']['name'], step['with']['path']),
          ],
        ],
        [
          {
            'FLAKES_DIR': r'${{ runner.temp }}/flakes',
            'RUDDR_TESTS_SECONDS': r'${{ runner.temp }}/seconds/units.txt',
            'RUDDR_TESTS_TOOK':
                r'${{ runner.temp }}/took/units-${{ matrix.shard }}.txt',
          },
          [
            (
              r'took-units-${{ matrix.shard }}',
              r'${{ runner.temp }}/took',
            ),
          ],
        ],
      );
    },
  );

  /// Runs after.yml's step that makes the table, as GitHub runs a bash
  /// step, in [checkout] ([checkoutWithRuns]): its exit, what it gives the
  /// steps after it, and the tables it leaves them, by their names.
  Future<(int, String, Map<String, String>)> madeAfterALand(
    String checkout,
  ) async {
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
    final tables = Directory('$checkout/temp/seconds');
    return (
      ran.exitCode,
      output.readAsStringSync(),
      {
        if (tables.existsSync())
          for (final file in tables.listSync().cast<File>())
            file.path.split('/').last: file.readAsStringSync(),
      },
    );
  }

  group(
    'Given a last check that kept 2 s for the app\'s test/a_test.dart and 9 for the units\' test/units/b_test.dart,',
    () {
      late String checkout;

      setUp(() async {
        checkout = await checkoutWithRuns(
          listed: '10\n',
          kept: {
            '10': {
              'app-1.txt': '2 test/a_test.dart\n',
              'units-1.txt': '9 test/units/b_test.dart\n',
            },
          },
        );
      });

      test(
        'when the run after a land makes the tables, '
        'then it passes, and says there are some to keep, the app\'s and the units\' apart (A469, L548).',
        () async {
          final (exit, said, tables) = await madeAfterALand(checkout);

          expect((exit, said), (0, 'made=true\n'));
          expect(tables, {
            'app.txt': '2.000 test/a_test.dart\n',
            'units.txt': '9.000 test/units/b_test.dart\n',
          });
        },
      );
    },
  );

  test(
    'Given a last check that kept the units\' seconds alone, as one that touched no file of the app\'s, '
    'when the run after a land makes the tables, '
    'then it passes, and says there\'s one to keep, the units\' (L548).',
    () async {
      final checkout = await checkoutWithRuns(
        listed: '10\n',
        kept: {
          '10': {'units-1.txt': '9 test/units/b_test.dart\n'},
        },
      );

      final (exit, said, tables) = await madeAfterALand(checkout);

      expect((exit, said), (0, 'made=true\n'));
      expect(tables, {'units.txt': '9.000 test/units/b_test.dart\n'});
    },
  );

  test(
    'Given the last land\'s tables, 3 s for the app\'s test/a_test.dart and 7 for the units\' test/units/b_test.dart, and a last check that kept 9 s for b_test.dart alone, '
    'when the run after a land makes the tables, '
    'then it keeps the app\'s as it was beside the units\' new one, so neither\'s jobs deal by path (L548).',
    () async {
      final checkout = await checkoutWithRuns(
        listed: '10\n',
        kept: {
          '10': {'units-1.txt': '9 test/units/b_test.dart\n'},
        },
      );
      final last = Directory('$checkout/temp/seconds')
        ..createSync(recursive: true);
      File(
        '${last.path}/app.txt',
      ).writeAsStringSync('3.000 test/a_test.dart\n');
      File(
        '${last.path}/units.txt',
      ).writeAsStringSync('7.000 test/units/b_test.dart\n');

      final (exit, said, tables) = await madeAfterALand(checkout);

      expect((exit, said), (0, 'made=true\n'));
      expect(tables, {
        'app.txt': '3.000 test/a_test.dart\n',
        'units.txt': '9.000 test/units/b_test.dart\n',
      });
    },
  );

  test(
    'Given a last check that kept no seconds, '
    'when the run after a land makes the tables, '
    'then it passes with none to keep, so the checks go on by the last ones kept (A469).',
    () async {
      final checkout = await checkoutWithRuns(listed: '10\n', kept: {});

      final (exit, said, tables) = await madeAfterALand(checkout);

      expect((exit, said), (0, ''));
      expect(tables, isEmpty);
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
