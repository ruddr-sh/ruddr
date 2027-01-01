import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../projects/support/folders.dart';
import '../support/executables.dart';
import '../team/support/team_support.dart' show gitInit;

/// The units part's script (S460; tool/ci/units.sh): its runners side by
/// side, each a dart test of one file at a time in a copy of the server's
/// folder of its own, take the files the longest first, each the next as
/// it ends one; each file's output comes whole; a file that fails fails
/// the job and is named; the jobs together run each file once; and the
/// folder's compiled tests come back as the largest copy's.
void main() {
  /// The repository's file at [path], from its root.
  String inRepository(String path) => '${Directory.current.parent.path}/$path';

  /// A checkout of the part's script whose ruddr_server/test/units holds
  /// [files], each its name and what it holds, and whose `dart` does
  /// nothing for `pub` and for the packages' build hooks
  /// (tool/ci/fetch.sh); builds a program its folder's `dart run` starts,
  /// .dart_tool/dartdev/bin/<name>; and notes each `dart test` call's words, a
  /// line each, in the file `$CALLS`, what the call is given of the table
  /// and of the seconds' file in `$CALLS.given`, the programs its folder
  /// has built in `$CALLS.programs`, when its folder's pubspec.lock was
  /// written, when it has one, in `$CALLS.times`,
  /// and in `$CALLS.folders` the file, its folder and the kernel it found
  /// there, dart test's .dart_tool/test/incremental_kernel.test; prints
  /// `<file> starts`, then `<file> ends`; and does as its file says:
  /// `// waits for <name>` until that file's run started, `// prints
  /// <line>` as it ends, `// leaves the kernel <text>` then, `// dies of
  /// SIGTERM`, as a kill ends a run, `// dies of SIGTERM as <name>
  /// prints`, once the script prints that file's output, `// exits
  /// <code>`, and `// reports <line>`, the line its json report holds,
  /// given `--file-reporter json:<path>` (S487). Given several files, it only
  /// writes that report, as dart test does of files whose one test takes a
  /// second each, one after another (S796): a file that exits with a code has
  /// its test fail, which ends the run given `--fail-fast`, and one that dies of
  /// SIGTERM ends it there, or, dying `as it loads`, before the report names it.
  /// Its `awk`, as the script prints a file's output, holds it until the run
  /// that dies as it prints is gone. Its folder is named [named].
  Future<String> unitsCheckout(
    Map<String, String> files, {
    String named = 'checkout',
  }) async {
    final checkout = await scratchFolder(named);
    copyExecutable(
      inRepository('tool/ci/units.sh'),
      '$checkout/tool/ci/units.sh',
    );
    copyExecutable(
      inRepository('tool/ci/seconds.py'),
      '$checkout/tool/ci/seconds.py',
    );
    copyExecutable(
      inRepository('tool/ci/fetch.sh'),
      '$checkout/tool/ci/fetch.sh',
    );
    await Directory('$checkout/ruddr_client').create();
    for (final MapEntry(key: name, value: text) in files.entries) {
      await File(
        '$checkout/ruddr_server/test/units/$name',
      ).create(recursive: true);
      await File('$checkout/ruddr_server/test/units/$name').writeAsString(text);
    }
    writeExecutable('$checkout/bin/dart', r'''#!/usr/bin/env bash
set -euo pipefail
# Tests started with no switch (S754; tool/ci/server.sh) fail.
[[ $1 != test ]] || { echo "dart test, with no switch" >&2; exit 2; }
[[ $1 != --max-polymorphic-checks=1 ]] || shift
case $1 in
  pub) exit 0 ;;
  run)
    [[ $2 == *.dart ]] || mkdir -p ".dart_tool/dartdev/bin/$2"
    exit 0
    ;;
  test) shift ;;
  *) exit 2 ;;
esac
echo "$*" >> "$CALLS"
echo "table ${RUDDR_TESTS_SECONDS-none}, took ${RUDDR_TESTS_TOOK-none}" >> "$CALLS.given"
files=()
for arg in "$@"; do
  case $arg in
    json:*) report=${arg#json:} ;;
    *_test.dart) files+=("$arg") ;;
  esac
done
if [ "${#files[@]}" -gt 1 ]; then
  code=0
  echo '{"type":"start","time":0}' > "$report"
  for at in "${!files[@]}"; do
    if grep -qx '// dies of SIGTERM as it loads' "${files[at]}"; then
      kill -TERM "$$"
    fi
    result=success
    if grep -q '^// exits ' "${files[at]}"; then
      result=failure
      code=1
    fi
    cat >> "$report" << EVENTS
{"suite":{"id":$at,"platform":"vm","path":"${files[at]}"},"type":"suite","time":$((at * 1000))}
{"group":{"id":1$at,"suiteID":$at,"parentID":null,"name":"","testCount":1},"type":"group","time":$((at * 1000))}
{"test":{"id":2$at,"name":"a note","suiteID":$at,"groupIDs":[1$at]},"type":"testStart","time":$((at * 1000))}
EVENTS
    if grep -qx '// dies of SIGTERM' "${files[at]}"; then
      kill -TERM "$$"
    fi
    echo "{\"testID\":2$at,\"result\":\"$result\",\"hidden\":false,\"skipped\":false,\"type\":\"testDone\",\"time\":$(((at + 1) * 1000))}" >> "$report"
    if [ "$code" != 0 ] && [[ " $* " == *" --fail-fast "* ]]; then
      break
    fi
  done
  exit "$code"
fi
file=${!#}
echo "$file $(ls .dart_tool/dartdev/bin 2> /dev/null | paste -sd ' ')" >> "$CALLS.programs"
[ ! -e pubspec.lock ] || date -u -r pubspec.lock +%H:%M:%S.%3N >> "$CALLS.times"
kernel=.dart_tool/test/incremental_kernel.test
echo "$file $PWD $(cat "$kernel" 2> /dev/null || echo none)" >> "$CALLS.folders"
touch "$CALLS.${file##*/}"
echo "$file starts"
other=$(sed -n 's|^// waits for ||p' "$file")
if [ -n "$other" ]; then
  tries=0
  until [ -e "$CALLS.$other" ]; do
    tries=$((tries + 1))
    if [ "$tries" -gt 600 ]; then
      echo "$file: $other never started"
      exit 1
    fi
    sleep 0.1
  done
fi
echo "$file ends"
sed -n 's|^// prints ||p' "$file"
for arg in "$@"; do
  case $arg in
    json:*) sed -n 's|^// reports ||p' "$file" > "${arg#json:}" ;;
  esac
done
left=$(sed -n 's|^// leaves the kernel ||p' "$file")
if [ -n "$left" ]; then
  mkdir -p .dart_tool/test
  echo "$left" > "$kernel"
fi
if grep -qx '// dies of SIGTERM' "$file"; then
  kill -TERM "$$"
fi
printing=$(sed -n 's|^// dies of SIGTERM as \(.*\) prints$|\1|p' "$file")
if [ -n "$printing" ]; then
  until [ -e "$CALLS.printing.$printing" ]; do
    if [ "$SECONDS" -ge 60 ]; then
      echo "$file: $printing never printed"
      exit 1
    fi
  done
  echo "$$" > "$CALLS.dying.new"
  mv "$CALLS.dying.new" "$CALLS.dying"
  kill -TERM "$$"
fi
code=$(sed -n 's|^// exits ||p' "$file")
exit "${code:-0}"
''');
    final awk = [
      for (final folder in Platform.environment['PATH']!.split(':'))
        '$folder/awk',
    ].firstWhere((path) => File(path).existsSync());
    writeExecutable('$checkout/bin/awk', '''#!/usr/bin/env bash
set -euo pipefail
if [ "\${1:-}" = -v ] && [[ \${2:-} == file=* ]]; then
  name=\${2##*/}
  touch "\$CALLS.printing.\$name"
  if grep -qsx "// dies of SIGTERM as \$name prints" test/units/*_test.dart; then
    until [ -e "\$CALLS.dying" ]; do
      if [ "\$SECONDS" -ge 60 ]; then
        echo "no run died as \$name printed" >&2
        exit 1
      fi
    done
    read -r dying < "\$CALLS.dying"
    while kill -0 "\$dying" 2> /dev/null; do
      if [ "\$SECONDS" -ge 60 ]; then
        echo "\$dying never went" >&2
        exit 1
      fi
    done
  fi
fi
exec $awk "\$@"
''');
    return checkout;
  }

  /// Runs [checkout]'s tool/ci/units.sh with [arguments], in [runners]
  /// runners, its `dart test` calls noted in [calls], its temporary files
  /// in [temporary] when given, and its tests' report in [report] when
  /// given, as a land's check gives it (S487), else none, whatever the
  /// environment these tests run in holds (S503). Its files are dealt by
  /// [seconds], each file's of test/units by its name, the table a job on
  /// GitHub restores, and their own go to [took], each when given (L548).
  Future<ProcessResult> runUnits(
    String checkout,
    List<String> arguments, {
    required String runners,
    required String calls,
    String? temporary,
    String? report,
    Map<String, int>? seconds,
    String? took,
  }) async {
    final table = seconds == null ? '' : '$calls.table';
    if (seconds != null) {
      await File(table).writeAsString(
        [
          for (final MapEntry(key: name, value: took) in seconds.entries)
            '$took test/units/$name\n',
        ].join(),
      );
    }
    return Process.run(
      '$checkout/tool/ci/units.sh',
      arguments,
      workingDirectory: checkout,
      environment: {
        'PATH': '$checkout/bin:${Platform.environment['PATH']}',
        'RUDDR_TEST_JOBS': runners,
        'CALLS': calls,
        'TMPDIR': ?temporary,
        // Its own, empty with no [report], which units.sh reads as none: a
        // land's check that runs these tests exports its own (S487), which
        // Process.run would pass on (S503).
        'RUDDR_TESTS_REPORT': report ?? '',
        'RUDDR_TESTS_SECONDS': table,
        'RUDDR_TESTS_TOOK': took ?? '',
      },
    );
  }

  /// The files each `dart test` noted in [calls] was given, by their names, in
  /// the order they started.
  List<List<String>> runsOf(String calls) => [
    for (final call in File(calls).readAsLinesSync())
      [
        for (final word in call.split(' '))
          if (word.endsWith('_test.dart')) word.split('/').last,
      ],
  ];

  group(
    'Given a units checkout whose land_pool_test.dart\'s json report holds {"file":"pool"}, and unit_show_test.dart\'s {"file":"show"},',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart': '// reports {"file":"pool"}\n',
          'unit_show_test.dart': '// reports {"file":"show"}\n',
        });
      });

      group(
        'when its check runs as a land\'s, in two runners, given a report to write and a table of 60 s for unit_show_test.dart and 5 for land_pool_test.dart,',
        () {
          late ProcessResult ran;
          late List<String> report;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '2',
              calls: '$checkout/calls',
              report: '$checkout/report',
              seconds: {'unit_show_test.dart': 60, 'land_pool_test.dart': 5},
            );
            report = File('$checkout/report').readAsLinesSync();
          });

          test(
            'then the report starts with a run that counts the two files and names them, the longest first, as dart test\'s report does as it starts (S487).',
            () {
              expect(report.take(4), [
                '{"type":"start","time":0}',
                '{"count":2,"type":"allSuites","time":0}',
                '{"suite":{"id":0,"platform":"vm","path":"test/units/unit_show_test.dart"},"type":"suite","time":0}',
                '{"suite":{"id":1,"platform":"vm","path":"test/units/land_pool_test.dart"},"type":"suite","time":0}',
              ]);
            },
          );

          test(
            'then the report holds each file\'s, once its run ended, a whole line each (S487).',
            () {
              expect(report.skip(4).toList()..sort(), [
                '{"file":"pool"}',
                '{"file":"show"}',
              ]);
            },
          );

          test(
            'then it says how its runners were spent, and how long they had nothing to run (S796).',
            () {
              expect(
                ran.stdout,
                matches(
                  RegExp(
                    r'^spent: units 1 of 1, \d+ s, 2 at once: \d+ s of tests, '
                    r'\d+ s starting and loading, \d+ s with nothing to run \(\d+%\)$',
                    multiLine: true,
                  ),
                ),
              );
            },
          );
        },
      );

      group('when its check runs given --fail-fast, in one runner,', () {
        late List<String> calls;

        setUpAll(() async {
          await runUnits(
            checkout,
            ['--here', '--fail-fast', '1', '1'],
            runners: '1',
            calls: '$checkout/fail-fast-calls',
          );
          calls = File('$checkout/fail-fast-calls').readAsLinesSync();
        });

        test(
          'then each file\'s dart test stops at its first failure, given --fail-fast (S487).',
          () {
            expect(calls, [
              '-j 1 --fail-fast test/units/land_pool_test.dart',
              '-j 1 --fail-fast test/units/unit_show_test.dart',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a units checkout of a_test.dart and b_test.dart, whose server\'s pubspec.lock was written at 10:00:00.750,',
    () {
      late String checkout;

      setUp(() async {
        checkout = await unitsCheckout({'a_test.dart': '', 'b_test.dart': ''});
        final lock = File('$checkout/ruddr_server/pubspec.lock');
        await lock.writeAsString('');
        // By touch, as Dart 3.12's File.setLastModified writes 750 ms as 0.75.
        final dated = await Process.run('touch', [
          '-d',
          '2026-12-24T10:00:00.750Z',
          lock.path,
        ]);
        if (dated.exitCode != 0) throw StateError('touch: ${dated.stderr}');
      });

      test(
        'when its check runs in two runners, '
        'then each runner\'s copy holds it at that very time, by which dart tells what\'s built (L548).',
        () async {
          await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '2',
            calls: '$checkout/calls',
          );

          expect(File('$checkout/calls.times').readAsLinesSync(), [
            '10:00:00.750',
            '10:00:00.750',
          ]);
        },
      );
    },
  );

  group(
    'Given a units checkout whose harbor_test.dart reads support/harbor.dart, which makes migrations, and whose a_test.dart doesn\'t,',
    () {
      late String checkout;

      setUp(() async {
        checkout = await unitsCheckout({
          'harbor_test.dart': "import 'support/harbor.dart';\n",
          'a_test.dart': '',
        });
      });

      test(
        'when its check runs in two runners, '
        'then each file\'s run finds the programs of dart test and serverpod_cli built already (L548).',
        () async {
          await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '2',
            calls: '$checkout/calls',
          );

          expect(
            File('$checkout/calls.programs').readAsLinesSync()..sort(),
            [
              'test/units/a_test.dart serverpod_cli test',
              'test/units/harbor_test.dart serverpod_cli test',
            ],
          );
        },
      );

      test(
        'when its check runs for a_test.dart alone, '
        'then its run builds what it starts itself, as nothing else would take it (L548).',
        () async {
          await runUnits(
            checkout,
            ['--here', '1', '1', 'test/units/a_test.dart'],
            runners: '2',
            calls: '$checkout/calls',
          );

          expect(File('$checkout/calls.programs').readAsLinesSync(), [
            'test/units/a_test.dart ',
          ]);
        },
      );
    },
  );

  group(
    'Given a units checkout whose test/units holds a_test.dart, b_test.dart, c_test.dart and new_test.dart,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'a_test.dart': '',
          'b_test.dart': '',
          'c_test.dart': '',
          'new_test.dart': '',
        });
      });

      group(
        'when its check runs as this machine\'s, in one runner, with a table of 5 s for a_test.dart, 20 for b_test.dart, 60 for c_test.dart, 40 for gone_test.dart, which isn\'t there, and none for new_test.dart,',
        () {
          late ProcessResult ran;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '1',
              calls: '$checkout/calls',
              seconds: {
                'a_test.dart': 5,
                'b_test.dart': 20,
                'c_test.dart': 60,
                'gone_test.dart': 40,
              },
            );
          });

          test('then it passes (S460).', () {
            expect(ran.exitCode, 0);
          });

          test(
            'then dart test runs each file once, the tests tagged here among them, the longest first, new_test.dart as its folder\'s median, 30 s, and passes over gone_test.dart (S460, L548).',
            () {
              expect(File('$checkout/calls').readAsLinesSync(), [
                '-j 1 test/units/c_test.dart',
                '-j 1 test/units/new_test.dart',
                '-j 1 test/units/b_test.dart',
                '-j 1 test/units/a_test.dart',
              ]);
            },
          );
        },
      );

      group(
        'when its check runs in one runner with no table, as on a machine of ours,',
        () {
          setUpAll(() async {
            await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '1',
              calls: '$checkout/calls-with-none',
            );
          });

          test('then dart test runs each file once, by path (L548).', () {
            expect(File('$checkout/calls-with-none').readAsLinesSync(), [
              '-j 1 test/units/a_test.dart',
              '-j 1 test/units/b_test.dart',
              '-j 1 test/units/c_test.dart',
              '-j 1 test/units/new_test.dart',
            ]);
          });
        },
      );
    },
  );

  group(
    'Given a units checkout whose test/units holds a_test.dart, which passes, and b_test.dart, which fails,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'a_test.dart': '',
          'b_test.dart': '// exits 1\n',
        });
      });

      group(
        'when its check runs in one runner with a table, and a file for the seconds they take,',
        () {
          late List<String> took;
          late List<String> given;

          setUpAll(() async {
            await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '1',
              calls: '$checkout/calls',
              seconds: {'a_test.dart': 5},
              took: '$checkout/took/units-1.txt',
            );
            took = File('$checkout/took/units-1.txt').readAsLinesSync();
            given = File('$checkout/calls.given').readAsLinesSync();
          });

          test(
            'then the seconds of a_test.dart alone are there, as the table has them (L548).',
            () {
              expect(took, [matches(r'^\d+ test/units/a_test\.dart$')]);
            },
          );

          test(
            'then no test is given the table or that file, so a job it runs writes in neither (L548).',
            () {
              expect(given, ['table none, took none', 'table none, took none']);
            },
          );
        },
      );
    },
  );

  group(
    'Given a units checkout of six files, a_test.dart to f_test.dart, whose e_test.dart fails, and a table of 60 s for a_test.dart, 50, 40, 30, 20 and 10 for those after it,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          for (final name in ['a', 'b', 'c', 'd', 'f']) '${name}_test.dart': '',
          'e_test.dart': '// exits 1\n',
        });
      });

      group(
        'when its check runs in one runner, given a file for the seconds they take,',
        () {
          late ProcessResult ran;
          late List<String> took;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['1', '1'],
              runners: '1',
              calls: '$checkout/calls',
              seconds: {
                'a_test.dart': 60,
                'b_test.dart': 50,
                'c_test.dart': 40,
                'd_test.dart': 30,
                'e_test.dart': 20,
                'f_test.dart': 10,
              },
              took: '$checkout/took',
            );
            took = File('$checkout/took').readAsLinesSync();
          });

          test(
            'then dart test starts four times, as a runner\'s, each file in one of them, a_test.dart and b_test.dart by themselves (S796).',
            () {
              expect(
                runsOf('$checkout/calls'),
                [
                  ['a_test.dart'],
                  ['b_test.dart'],
                  ['c_test.dart', 'f_test.dart'],
                  ['d_test.dart', 'e_test.dart'],
                ],
              );
            },
          );

          test(
            'then it fails, its error naming e_test.dart alone, and not d_test.dart, whose dart test it shares (S796).',
            () {
              expect(
                [ran.exitCode, ran.stderr],
                [1, 'units.sh: failed in test/units/e_test.dart\n'],
              );
            },
          );

          test(
            'then the seconds of the five that passed are there, each its own (S796).',
            () {
              expect(
                [for (final line in took) line.split('/').last],
                [
                  'a_test.dart',
                  'b_test.dart',
                  'c_test.dart',
                  'f_test.dart',
                  'd_test.dart',
                ],
              );
              expect(took.last, '1 test/units/d_test.dart');
            },
          );
        },
      );
    },
  );

  group(
    'Given a units checkout of six files, a_test.dart to f_test.dart, whose c_test.dart\'s run dies of a SIGTERM, as a kill ends one, and a table of 60 s for a_test.dart, 50, 40, 30, 20 and 10 for those after it,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          for (final name in ['a', 'b', 'd', 'e', 'f']) '${name}_test.dart': '',
          'c_test.dart': '// dies of SIGTERM\n',
        });
      });

      group('when its check runs in one runner,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await runUnits(
            checkout,
            ['1', '1'],
            runners: '1',
            calls: '$checkout/calls',
            seconds: {
              'a_test.dart': 60,
              'b_test.dart': 50,
              'c_test.dart': 40,
              'd_test.dart': 30,
              'e_test.dart': 20,
              'f_test.dart': 10,
            },
          );
        });

        test(
          'then it fails with exit 143, the kill\'s, naming c_test.dart as failed and killed (S796; S469).',
          () {
            expect(
              [ran.exitCode, ran.stderr],
              [
                143,
                'units.sh: failed in test/units/c_test.dart\n'
                    'units.sh: killed in test/units/c_test.dart\n',
              ],
            );
          },
        );

        test(
          'then f_test.dart, after it in its dart test, runs in one of its own, and passes (S796).',
          () {
            expect(
              [
                runsOf('$checkout/calls'),
                ran.stdout,
              ],
              [
                containsAllInOrder([
                  ['c_test.dart', 'f_test.dart'],
                  ['f_test.dart'],
                ]),
                contains('units.sh: test/units/f_test.dart passed in '),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a units checkout of six files, a_test.dart to f_test.dart, whose c_test.dart fails and whose f_test.dart, after it in its dart test, is killed as it loads,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          for (final name in ['a', 'b', 'd', 'e']) '${name}_test.dart': '',
          'c_test.dart': '// exits 1\n',
          'f_test.dart': '// dies of SIGTERM as it loads\n',
        });
      });

      test(
        'when its check runs in one runner, by a table of 60 s for a_test.dart, 50, 40, 30, 20 and 10 for those after it, '
        'then it fails with exit 143, the kill\'s, naming f_test.dart as killed, so no check runs its tests again (S796; S469).',
        () async {
          final ran = await runUnits(
            checkout,
            ['1', '1'],
            runners: '1',
            calls: '$checkout/calls',
            seconds: {
              'a_test.dart': 60,
              'b_test.dart': 50,
              'c_test.dart': 40,
              'd_test.dart': 30,
              'e_test.dart': 20,
              'f_test.dart': 10,
            },
          );

          expect(
            [ran.exitCode, ran.stderr],
            [
              143,
              'units.sh: failed in test/units/c_test.dart test/units/f_test.dart\n'
                  'units.sh: killed in test/units/f_test.dart\n',
            ],
          );
        },
      );
    },
  );

  group(
    'Given a units checkout of six files, a_test.dart to f_test.dart, whose c_test.dart passes and whose f_test.dart, after it in its dart test, is killed as it loads,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          for (final name in ['a', 'b', 'c', 'd', 'e']) '${name}_test.dart': '',
          'f_test.dart': '// dies of SIGTERM as it loads\n',
        });
      });

      test(
        'when its check runs in one runner, by a table of 60 s for a_test.dart, 50, 40, 30, 20 and 10 for those after it, '
        'then it fails with exit 143, naming f_test.dart as killed, and not c_test.dart, which passed (S796).',
        () async {
          final ran = await runUnits(
            checkout,
            ['1', '1'],
            runners: '1',
            calls: '$checkout/calls',
            seconds: {
              'a_test.dart': 60,
              'b_test.dart': 50,
              'c_test.dart': 40,
              'd_test.dart': 30,
              'e_test.dart': 20,
              'f_test.dart': 10,
            },
          );

          expect(
            [ran.exitCode, ran.stderr],
            [
              143,
              'units.sh: failed in test/units/f_test.dart\n'
                  'units.sh: killed in test/units/f_test.dart\n',
            ],
          );
        },
      );
    },
  );

  group(
    'Given a units checkout of six files, a_test.dart to f_test.dart, whose c_test.dart fails, f_test.dart after it in its dart test,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          for (final name in ['a', 'b', 'd', 'e', 'f']) '${name}_test.dart': '',
          'c_test.dart': '// exits 1\n',
        });
      });

      group(
        'when its check runs given --fail-fast, in one runner, by a table of 60 s for a_test.dart, 50, 40, 30, 20 and 10 for those after it,',
        () {
          late ProcessResult ran;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['--fail-fast', '1', '1'],
              runners: '1',
              calls: '$checkout/calls',
              seconds: {
                'a_test.dart': 60,
                'b_test.dart': 50,
                'c_test.dart': 40,
                'd_test.dart': 30,
                'e_test.dart': 20,
                'f_test.dart': 10,
              },
            );
          });

          test(
            'then f_test.dart runs all the same, in a dart test of its own (S796).',
            () {
              expect(
                runsOf('$checkout/calls'),
                containsAllInOrder([
                  ['c_test.dart', 'f_test.dart'],
                  ['f_test.dart'],
                ]),
              );
            },
          );

          test(
            'then it fails, its error naming c_test.dart alone (S796).',
            () {
              expect(
                [ran.exitCode, ran.stderr],
                [1, 'units.sh: failed in test/units/c_test.dart\n'],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a units checkout whose land_pool_test.dart and unit_land_restart_test.dart each wait for the other to start, beside ci_parts_test.dart,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart': '// waits for unit_land_restart_test.dart\n',
          'unit_land_restart_test.dart': '// waits for land_pool_test.dart\n',
          'ci_parts_test.dart': '',
        });
      });

      group(
        'when its check runs in two runners, with a table of 60 s for land_pool_test.dart, 40 for unit_land_restart_test.dart and 5 for ci_parts_test.dart,',
        () {
          late ProcessResult ran;
          late List<String> calls;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '2',
              calls: '$checkout/calls',
              seconds: {
                'land_pool_test.dart': 60,
                'unit_land_restart_test.dart': 40,
                'ci_parts_test.dart': 5,
              },
            );
            calls = File('$checkout/calls').readAsLinesSync();
          });

          test('then it passes (S460).', () {
            expect(ran.exitCode, 0);
          });

          test(
            'then the two longest start first, together, and ci_parts_test.dart after them (S460).',
            () {
              expect(
                [calls.take(2).toSet(), calls.skip(2).toList()],
                [
                  {
                    '-j 1 test/units/land_pool_test.dart',
                    '-j 1 test/units/unit_land_restart_test.dart',
                  },
                  ['-j 1 test/units/ci_parts_test.dart'],
                ],
              );
            },
          );

          test(
            'then each file\'s output comes whole under its name and its runner, then how it went (S460).',
            () {
              final lines = (ran.stdout as String).split('\n');
              List<String> outputOf(String file, String runner) {
                final at = lines.indexOf('units.sh: $file, runner $runner:');
                return at < 0 ? const [] : lines.sublist(at, at + 4);
              }

              expect(
                [
                  outputOf('test/units/land_pool_test.dart', '1'),
                  outputOf('test/units/unit_land_restart_test.dart', '2'),
                ],
                [
                  [
                    'units.sh: test/units/land_pool_test.dart, runner 1:',
                    'test/units/land_pool_test.dart starts',
                    'test/units/land_pool_test.dart ends',
                    matches(
                      r'^units.sh: test/units/land_pool_test.dart passed in \d+ s$',
                    ),
                  ],
                  [
                    'units.sh: test/units/unit_land_restart_test.dart, runner 2:',
                    'test/units/unit_land_restart_test.dart starts',
                    'test/units/unit_land_restart_test.dart ends',
                    matches(
                      r'^units.sh: test/units/unit_land_restart_test.dart passed in \d+ s$',
                    ),
                  ],
                ],
              );
            },
          );

          test(
            'then the two run in two copies of ruddr_server, beside it, gone once the job ends (S460).',
            () {
              final folders = {
                for (final line in File(
                  '$checkout/calls.folders',
                ).readAsLinesSync())
                  if (line.split(' ') case [final file, final folder, ...])
                    file: folder,
              };
              final pool = folders['test/units/land_pool_test.dart']!;
              final restart =
                  folders['test/units/unit_land_restart_test.dart']!;

              expect(
                [
                  pool == restart,
                  pool,
                  restart,
                  Directory(pool).existsSync(),
                  Directory(restart).existsSync(),
                ],
                [
                  false,
                  matches('^${RegExp.escape(checkout)}/ruddr_server_\\w{6}\$'),
                  matches('^${RegExp.escape(checkout)}/ruddr_server_\\w{6}\$'),
                  false,
                  false,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a units checkout whose land_pool_test.dart, the first, fails, beside unit_land_restart_test.dart and unit_show_test.dart,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart': '// exits 1\n',
          'unit_land_restart_test.dart': '',
          'unit_show_test.dart': '',
        });
      });

      group('when its check runs in two runners,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '2',
            calls: '$checkout/calls',
          );
        });

        test(
          'then it fails, its error naming land_pool_test.dart alone (S460).',
          () {
            expect(
              (ran.exitCode, ran.stderr),
              (
                1,
                'units.sh: failed in test/units/land_pool_test.dart\n',
              ),
            );
          },
        );

        test('then the files after it still run, each once (S460).', () {
          expect(File('$checkout/calls').readAsLinesSync()..sort(), [
            '-j 1 test/units/land_pool_test.dart',
            '-j 1 test/units/unit_land_restart_test.dart',
            '-j 1 test/units/unit_show_test.dart',
          ]);
        });
      });
    },
  );

  group(
    'Given a units checkout whose land_pool_test.dart fails, its run printing the line of its failing test without its file, as a run of one file does, beside unit_land_restart_test.dart and unit_show_test.dart,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart':
              '// prints 00:05 +3 -1: Given a pool, then it holds. [E]\n'
              '// exits 1\n',
          'unit_land_restart_test.dart': '',
          'unit_show_test.dart': '',
        });
      });

      group(
        'when its check runs given land_pool_test.dart alone, as the units part\'s rerun gives it,',
        () {
          late ProcessResult ran;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['--here', '1', '1', 'test/units/land_pool_test.dart'],
              runners: '2',
              calls: '$checkout/calls',
            );
          });

          test(
            'then dart test runs land_pool_test.dart alone, its company its file (S469).',
            () {
              expect(File('$checkout/calls').readAsLinesSync(), [
                '-j 1 test/units/land_pool_test.dart',
              ]);
            },
          );

          test(
            'then its failing test\'s line names its file after its counts, as a folder\'s run names it, and it fails (S469).',
            () {
              expect(
                (
                  exit: ran.exitCode,
                  line: '${ran.stdout}'
                      .split('\n')
                      .where((line) => line.endsWith(' [E]'))
                      .toList()
                      .toString(),
                ),
                (
                  exit: 1,
                  line:
                      '[00:05 +3 -1: test/units/land_pool_test.dart: Given a '
                      'pool, then it holds. [E]]',
                ),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a units checkout of land_pool_test.dart, land_alone_test.dart, unit_land_restart_test.dart, unit_team_review_test.dart, unit_show_test.dart and ci_parts_test.dart, whose tests are all left out, as dart test says with its code 79,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'ci_parts_test.dart': '// exits 79\n',
          'land_alone_test.dart': '',
          'land_pool_test.dart': '',
          'unit_land_restart_test.dart': '',
          'unit_show_test.dart': '',
          'unit_team_review_test.dart': '',
        });
      });

      group(
        'when the CI\'s units jobs 1 and 2 of 2 run, one after another, each in one runner, with one table: land_pool_test.dart 60 s, land_alone_test.dart 55, unit_land_restart_test.dart 20, unit_team_review_test.dart 15, unit_show_test.dart 10 and ci_parts_test.dart 5,',
        () {
          final exits = <int>[];

          setUpAll(() async {
            for (final job in ['1', '2']) {
              final ran = await runUnits(
                checkout,
                [job, '2'],
                runners: '1',
                calls: '$checkout/calls-$job',
                seconds: {
                  'land_pool_test.dart': 60,
                  'land_alone_test.dart': 55,
                  'unit_land_restart_test.dart': 20,
                  'unit_team_review_test.dart': 15,
                  'unit_show_test.dart': 10,
                  'ci_parts_test.dart': 5,
                },
              );
              exits.add(ran.exitCode);
            }
          });

          test(
            'then each job passes, ci_parts_test.dart\'s among them (S460).',
            () {
              expect(exits, [0, 0]);
            },
          );

          test(
            'then together they run each of the six files once, the tests tagged here left out (S460).',
            () {
              expect(
                [
                  ...File('$checkout/calls-1').readAsLinesSync(),
                  ...File('$checkout/calls-2').readAsLinesSync(),
                ]..sort(),
                [
                  '-j 1 -x here test/units/ci_parts_test.dart',
                  '-j 1 -x here test/units/land_alone_test.dart',
                  '-j 1 -x here test/units/land_pool_test.dart',
                  '-j 1 -x here test/units/unit_land_restart_test.dart',
                  '-j 1 -x here test/units/unit_show_test.dart',
                  '-j 1 -x here test/units/unit_team_review_test.dart',
                ],
              );
            },
          );

          test(
            'then each file, the longest first, goes to the job with the least so far: 85 s to job 1 and 80 to job 2 (S460, L548).',
            () {
              expect(
                [
                  File('$checkout/calls-1').readAsLinesSync(),
                  File('$checkout/calls-2').readAsLinesSync(),
                ],
                [
                  [
                    '-j 1 -x here test/units/land_pool_test.dart',
                    '-j 1 -x here test/units/unit_team_review_test.dart',
                    '-j 1 -x here test/units/unit_show_test.dart',
                  ],
                  [
                    '-j 1 -x here test/units/land_alone_test.dart',
                    '-j 1 -x here test/units/unit_land_restart_test.dart',
                    '-j 1 -x here test/units/ci_parts_test.dart',
                  ],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a units checkout whose ruddr_server holds the kernel "the last check\'s", '
    'and whose land_pool_test.dart leaves the kernel "land_pool_test.dart\'s, the largest", and unit_show_test.dart "unit_show\'s",',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart':
              '// leaves the kernel land_pool_test.dart\'s, the largest\n',
          'unit_show_test.dart': '// leaves the kernel unit_show\'s\n',
        });
        await File(
          '$checkout/ruddr_server/.dart_tool/test/incremental_kernel.test',
        ).create(recursive: true);
        await File(
          '$checkout/ruddr_server/.dart_tool/test/incremental_kernel.test',
        ).writeAsString('the last check\'s\n');
      });

      group('when its check runs in two runners,', () {
        setUpAll(() async {
          await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '2',
            calls: '$checkout/calls',
          );
        });

        test('then each run starts from the last check\'s kernel (S460).', () {
          expect(
            [
              for (final line in File(
                '$checkout/calls.folders',
              ).readAsLinesSync())
                line.split(' ').skip(2).join(' '),
            ],
            ['the last check\'s', 'the last check\'s'],
          );
        });

        test(
          'then ruddr_server\'s kernel is land_pool_test.dart\'s, the largest (S460).',
          () {
            expect(
              File(
                '$checkout/ruddr_server/.dart_tool/test/incremental_kernel.test',
              ).readAsStringSync(),
              'land_pool_test.dart\'s, the largest\n',
            );
          },
        );
      });
    },
  );

  group(
    'Given a units checkout in the folder "a checkout", a space in its path, whose land_pool_test.dart leaves the kernel "land_pool_test.dart\'s",',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart':
              '// leaves the kernel land_pool_test.dart\'s\n',
        }, named: 'a checkout');
      });

      group('when its check runs in one runner,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '1',
            calls: '$checkout/calls',
          );
        });

        test('then it passes (S460).', () {
          expect(ran.exitCode, 0);
        });

        test(
          'then ruddr_server\'s kernel is land_pool_test.dart\'s (S460).',
          () {
            expect(
              File(
                '$checkout/ruddr_server/.dart_tool/test/incremental_kernel.test',
              ).readAsStringSync(),
              'land_pool_test.dart\'s\n',
            );
          },
        );
      });
    },
  );

  group(
    'Given a units checkout whose unit_show_test.dart passes, and an empty temporary folder,',
    () {
      late String checkout;
      late String temporary;

      setUpAll(() async {
        checkout = await unitsCheckout({'unit_show_test.dart': ''});
        temporary = await scratchFolder('temporary');
      });

      group(
        'when its check runs in one runner, its temporary files there,',
        () {
          late ProcessResult ran;

          setUpAll(() async {
            ran = await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '1',
              calls: '$checkout/calls',
              temporary: temporary,
            );
          });

          test('then it passes (S460).', () {
            expect(ran.exitCode, 0);
          });

          test('then it leaves the temporary folder empty (S460).', () {
            expect(Directory(temporary).listSync(), isEmpty);
          });
        },
      );
    },
  );

  group(
    'Given a units checkout whose test/units holds a_test.dart, whose test "a note" fails, '
    'and b_test.dart, whose run a SIGTERM ends,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'a_test.dart': '// prints 00:00 +0 -1: a note [E]\n// exits 1\n',
          'b_test.dart': '// dies of SIGTERM\n',
        });
      });

      group('when its check runs in one runner,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '1',
            calls: '$checkout/calls',
          );
        });

        test(
          'then it fails with exit 143, the kill\'s, as a land\'s check runs no test again after a kill (S469; SPEC §19).',
          () {
            expect(ran.exitCode, 143);
          },
        );

        test(
          'then it names both files as failed, then b_test.dart as killed (S469).',
          () {
            expect(
              ran.stderr,
              'units.sh: failed in test/units/a_test.dart '
              'test/units/b_test.dart\n'
              'units.sh: killed in test/units/b_test.dart\n',
            );
          },
        );
      });
    },
  );

  group(
    'Given a units checkout whose test/units holds a_test.dart, whose test "a note" fails, '
    'and b_test.dart, whose run a SIGTERM ends as the script prints a_test.dart\'s output,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'a_test.dart': '// prints 00:00 +0 -1: a note [E]\n// exits 1\n',
          'b_test.dart': '// dies of SIGTERM as a_test.dart prints\n',
        });
      });

      group('when its check runs in two runners,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '2',
            calls: '$checkout/calls',
          );
        });

        test(
          'then it fails with exit 143, the kill\'s, as a land\'s check runs no test again after a kill (S469; SPEC §19).',
          () {
            expect(ran.exitCode, 143);
          },
        );

        test(
          'then it names both files as failed, then b_test.dart as killed (S469).',
          () {
            expect(
              ran.stderr,
              'units.sh: failed in test/units/a_test.dart '
              'test/units/b_test.dart\n'
              'units.sh: killed in test/units/b_test.dart\n',
            );
          },
        );
      });
    },
  );

  group(
    'Given a units checkout in a git repository whose test/units holds a_test.dart, whose test "a note" fails, '
    'and b_test.dart, whose run a SIGTERM ends, '
    'and a land whose units part runs its check as its tests, and again given the failing files,',
    () {
      late String checkout;
      late List<LandStep> steps;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'a_test.dart': '// prints 00:00 +0 -1: a note [E]\n// exits 1\n',
          'b_test.dart': '// dies of SIGTERM\n',
        });
        await gitInit(checkout);
        steps = [
          (
            part: 'units',
            tests: true,
            command: 'tool/ci/units.sh --here 1 1',
            rerun: 'tool/ci/units.sh --here 1 1 "\$@"',
            files: null,
            changed: const [],
            guard: null,
          ),
        ];
      });

      group('when the land\'s check runs it, in one runner,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await Process.run(
            '/bin/bash',
            ['-c', landStepsScript('s80', steps)],
            workingDirectory: checkout,
            environment: {
              ...scratchGit,
              'PATH': '$checkout/bin:${Platform.environment['PATH']}',
              'RUDDR_TEST_JOBS': '1',
              'CALLS': '$checkout/calls',
            },
          );
        });

        test(
          'then its tests don\'t run again, as a kill ended them: the check ends with exit 143, saying so (S469; SPEC §19).',
          () {
            final steps = LandStepsRan.read(ran.stdout as String, 's80');
            expect(
              [ran.exitCode, steps.reruns.length, steps.noRerun],
              [143, 0, 'they ended with exit 143, as a kill ends them'],
            );
          },
        );
      });
    },
  );
}
