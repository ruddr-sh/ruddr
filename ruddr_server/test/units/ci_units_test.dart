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
  /// nothing for `pub` and `run`, the packages' fetch and its build hooks
  /// (tool/ci/fetch.sh), and notes each `dart test` call's words, a line each, in the file `$CALLS`,
  /// and in `$CALLS.folders` the file, its folder and the kernel it found
  /// there, dart test's .dart_tool/test/incremental_kernel.test; prints
  /// `<file> starts`, then `<file> ends`; and does as its file says:
  /// `// waits for <name>` until that file's run started, `// prints
  /// <line>` as it ends, `// leaves the kernel <text>` then, `// dies of
  /// SIGTERM`, as a kill ends a run, `// dies of SIGTERM as <name>
  /// prints`, once the script prints that file's output, `// exits
  /// <code>`, and `// reports <line>`, the line its json report holds,
  /// given `--file-reporter json:<path>` (S487). Its `awk`, as the script prints a file's output, holds it
  /// until the run that dies as it prints is gone. Its folder is named
  /// [named].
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
      inRepository('tool/ci/fetch.sh'),
      '$checkout/tool/ci/fetch.sh',
    );
    await Directory('$checkout/ruddr_client').create();
    writeExecutable('$checkout/ruddr_server/tool/grok_sdk.sh', '#!/bin/sh\n');
    for (final MapEntry(key: name, value: text) in files.entries) {
      await File(
        '$checkout/ruddr_server/test/units/$name',
      ).create(recursive: true);
      await File('$checkout/ruddr_server/test/units/$name').writeAsString(text);
    }
    writeExecutable('$checkout/bin/dart', r'''#!/usr/bin/env bash
set -euo pipefail
case $1 in
  pub | run) exit 0 ;;
  test) shift ;;
  *) exit 2 ;;
esac
echo "$*" >> "$CALLS"
file=${!#}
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
  /// environment these tests run in holds (S503).
  Future<ProcessResult> runUnits(
    String checkout,
    List<String> arguments, {
    required String runners,
    required String calls,
    String? temporary,
    String? report,
  }) => Process.run(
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
    },
  );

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
        'when its check runs as a land\'s, in two runners, given a report to write,',
        () {
          late List<String> report;

          setUpAll(() async {
            await runUnits(
              checkout,
              ['--here', '1', '1'],
              runners: '2',
              calls: '$checkout/calls',
              report: '$checkout/report',
            );
            report = File('$checkout/report').readAsLinesSync();
          });

          test(
            'then the report starts with a run that counts the two files and names them, the longest first, as dart test\'s report does as it starts (S487).',
            () {
              expect(report.take(4), [
                '{"type":"start","time":0}',
                '{"count":2,"type":"allSuites","time":0}',
                '{"suite":{"id":0,"platform":"vm","path":"test/units/land_pool_test.dart"},"type":"suite","time":0}',
                '{"suite":{"id":1,"platform":"vm","path":"test/units/unit_show_test.dart"},"type":"suite","time":0}',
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
          'then each file\'s dart test stops at its first failure, given --fail-fast, the longest first (S487).',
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
    'Given a units checkout whose test/units holds land_pool_test.dart, unit_land_restart_test.dart and unit_show_test.dart, '
    'and unit_next_test.dart, which has no seconds yet,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'unit_show_test.dart': '',
          'land_pool_test.dart': '',
          'unit_next_test.dart': '',
          'unit_land_restart_test.dart': '',
        });
      });

      group('when its check runs as this machine\'s, in one runner,', () {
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
          'then dart test runs each file once, the tests tagged here among them, unit_next_test.dart first, then the longest first (S460).',
          () {
            expect(File('$checkout/calls').readAsLinesSync(), [
              '-j 1 test/units/unit_next_test.dart',
              '-j 1 test/units/land_pool_test.dart',
              '-j 1 test/units/unit_land_restart_test.dart',
              '-j 1 test/units/unit_show_test.dart',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a units checkout whose land_pool_test.dart and unit_land_restart_test.dart each wait for the other to start, beside unit_show_test.dart,',
    () {
      late String checkout;

      setUpAll(() async {
        checkout = await unitsCheckout({
          'land_pool_test.dart': '// waits for unit_land_restart_test.dart\n',
          'unit_land_restart_test.dart': '// waits for land_pool_test.dart\n',
          'unit_show_test.dart': '',
        });
      });

      group('when its check runs in two runners,', () {
        late ProcessResult ran;
        late List<String> calls;

        setUpAll(() async {
          ran = await runUnits(
            checkout,
            ['--here', '1', '1'],
            runners: '2',
            calls: '$checkout/calls',
          );
          calls = File('$checkout/calls').readAsLinesSync();
        });

        test('then it passes (S460).', () {
          expect(ran.exitCode, 0);
        });

        test(
          'then the two longest start first, together, and unit_show_test.dart after them (S460).',
          () {
            expect(
              [calls.take(2).toSet(), calls.skip(2).toList()],
              [
                {
                  '-j 1 test/units/land_pool_test.dart',
                  '-j 1 test/units/unit_land_restart_test.dart',
                },
                ['-j 1 test/units/unit_show_test.dart'],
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
            final restart = folders['test/units/unit_land_restart_test.dart']!;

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
      });
    },
  );

  group(
    'Given a units checkout whose land_pool_test.dart, the longest, fails, beside unit_land_restart_test.dart and unit_show_test.dart,',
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
        'when the CI\'s units jobs 1 and 2 of 2 run, one after another, each in one runner,',
        () {
          final exits = <int>[];

          setUpAll(() async {
            for (final job in ['1', '2']) {
              final ran = await runUnits(
                checkout,
                [job, '2'],
                runners: '1',
                calls: '$checkout/calls-$job',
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
            'then the files, the longest first, are dealt to the jobs in turn, job 1 taking the first, third and fifth, and job 2 the others (S460).',
            () {
              expect(
                [
                  File('$checkout/calls-1').readAsLinesSync(),
                  File('$checkout/calls-2').readAsLinesSync(),
                ],
                [
                  [
                    '-j 1 -x here test/units/land_pool_test.dart',
                    '-j 1 -x here test/units/unit_land_restart_test.dart',
                    '-j 1 -x here test/units/unit_show_test.dart',
                  ],
                  [
                    '-j 1 -x here test/units/land_alone_test.dart',
                    '-j 1 -x here test/units/unit_team_review_test.dart',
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
