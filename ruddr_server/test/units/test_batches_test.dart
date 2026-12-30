import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/test_batches.dart'
    show
        TestBatchesException,
        batchesFolder,
        batchesHolding,
        testFilesApart,
        testFilesOn,
        testFilesTagged,
        writeTestBatches;
import '../projects/support/folders.dart';
import '../support/held_programs.dart';

/// The server part's test files in batches (S457): each batch a test file
/// of its own, which runs each of its files' tests under a group named by
/// the file's path, as the land's check and the CI's server jobs give them
/// to dart test.
/// A test dart test ran: its suite's path, its name, its result and its
/// first error's message, if any.
typedef Ran = ({String suite, String name, String result, String? error});

void main() {
  /// Writes [text] into the file [path] of [package], its folders made.
  void writeFile(String package, String path, String text) =>
      File('$package/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(text);

  /// A test file whose one test, named [name], passes.
  String passing(String name) =>
      '''
import 'package:test/test.dart';

void main() {
  test('$name', () {});
}
''';

  /// What [write] refuses with, as its message; null when it writes.
  String? refusalOf(void Function() write) {
    try {
      write();
    } on TestBatchesException catch (refusal) {
      return refusal.message;
    }
    return null;
  }

  /// Each test that `dart test --reporter json` runs of the files [paths]
  /// of [package], from this package's folder as the server's tests run,
  /// but those it hides: its suite's path, from [package], its name, its
  /// result and its first error's message, if any.
  Future<List<Ran>> testsRun(String package, List<String> paths) async {
    final ran = await Process.run(Platform.resolvedExecutable, [
      'test',
      '--reporter',
      'json',
      for (final path in paths) '$package/$path',
    ]);
    final suites = <int, String>{};
    final started = <int, ({String suite, String name})>{};
    final errors = <int, String>{};
    final done = <Ran>[];
    for (final line in LineSplitter.split('${ran.stdout}')) {
      if (!line.startsWith('{')) continue;
      switch (jsonDecode(line)) {
        case {
          'type': 'suite',
          'suite': {'id': final int id, 'path': final String path},
        }:
          suites[id] = path.substring(package.length + 1);
        case {
          'type': 'testStart',
          'test': {
            'id': final int id,
            'name': final String name,
            'suiteID': final int suite,
          },
        }:
          started[id] = (suite: suites[suite]!, name: name);
        case {
          'type': 'error',
          'testID': final int id,
          'error': final String error,
        }:
          errors.putIfAbsent(id, () => error);
        case {
          'type': 'testDone',
          'testID': final int id,
          'hidden': false,
          'skipped': final bool skipped,
          'result': final String result,
        }:
          final (:suite, :name) = started[id]!;
          done.add((
            suite: suite,
            name: name,
            result: skipped ? 'skipped' : result,
            error: errors[id],
          ));
      }
    }
    return done;
  }

  group(
    'Given a package whose dart_test.yaml skips the tag hc, and whose folders test/a and test/b hold test/a/one_test.dart, test/a/deep/two_test.dart, test/b/three_test.dart, test/b/four_test.dart and test/b/core_test.dart, tagged hc,',
    () {
      late String package;

      setUpAll(() async {
        package = await scratchFolder('package');
        writeFile(package, 'dart_test.yaml', '''
tags:
  hc:
    skip: 'starts a scratch hc core'
''');
        writeFile(package, 'test/a/one_test.dart', passing('one'));
        writeFile(package, 'test/a/deep/two_test.dart', passing('two'));
        writeFile(package, 'test/b/three_test.dart', passing('three'));
        writeFile(package, 'test/b/four_test.dart', passing('four'));
        writeFile(package, 'test/b/core_test.dart', '''
@Tags(['hc'])
library;

import 'package:test/test.dart';

void main() {
  test('starts a core', () {});
}
''');
      });

      group(
        'when the tool writes them into 2 batches, and dart test runs the paths it gives,',
        () {
          late List<String> paths;
          late List<Ran> ran;

          setUpAll(() async {
            paths = writeTestBatches(package, [
              'test/a',
              'test/b',
            ], batches: 2);
            ran = await testsRun(package, paths);
          });

          test(
            'then the first batch runs the tests of test/a/deep/two_test.dart and test/b/four_test.dart, the second those of test/a/one_test.dart and test/b/three_test.dart, each file whole, dealt in turn by its path, and dart test skips test/b/core_test.dart, run alone, whole (S457).',
            () {
              expect(
                [
                  for (final (:suite, :name, :result, error: _) in ran)
                    '$suite: $name: $result',
                ]..sort(),
                [
                  '$batchesFolder/batch_000_test.dart: test/a/deep/two_test.dart two: success',
                  '$batchesFolder/batch_000_test.dart: test/b/four_test.dart four: success',
                  '$batchesFolder/batch_001_test.dart: test/a/one_test.dart one: success',
                  '$batchesFolder/batch_001_test.dart: test/b/three_test.dart three: success',
                  'test/b/core_test.dart: (suite): skipped',
                ],
              );
            },
          );

          test(
            'then the paths it gives are the two batches, then test/b/core_test.dart, the file it left out (S457).',
            () {
              expect(paths, [
                '$batchesFolder/batch_000_test.dart',
                '$batchesFolder/batch_001_test.dart',
                'test/b/core_test.dart',
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a package whose dart_test.yaml skips the tag hc, and whose folder test/a holds test/a/one_test.dart and test/a/core_test.dart, tagged hc as the adjacent strings \'h\' \'c\',',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'dart_test.yaml', '''
tags:
  hc:
    skip: 'starts a scratch hc core'
''');
        writeFile(package, 'test/a/one_test.dart', passing('one'));
        writeFile(package, 'test/a/core_test.dart', '''
@Tags(['h' 'c'])
library;

import 'package:test/test.dart';

void main() {
  test('starts a core', () {});
}
''');
      });

      test(
        'when the tool writes the batches, '
        'then it leaves test/a/core_test.dart out, to run alone (S457).',
        () {
          final paths = writeTestBatches(package, ['test/a'], batches: 2);

          expect(paths, [
            '$batchesFolder/batch_000_test.dart',
            'test/a/core_test.dart',
          ]);
        },
      );
    },
  );

  group(
    'Given a package whose test file test/a/slow_test.dart imports package:test as checks, has the library annotation @checks.Timeout(Duration(milliseconds: 500)), and holds a test that waits a minute,',
    () {
      late String package;

      setUpAll(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/slow_test.dart', '''
@checks.Timeout(Duration(milliseconds: 500))
library;

import 'package:test/test.dart' as checks;

void main() {
  checks.test('waits a minute', () async {
    await Future<void>.delayed(const Duration(minutes: 1));
  });
}
''');
      });

      group('when dart test runs the batch the tool writes of it,', () {
        late List<Ran> ran;

        setUpAll(() async {
          ran = await testsRun(
            package,
            writeTestBatches(package, ['test/a'], batches: 1),
          );
        });

        test('then the test times out, as the file gives it (S457).', () {
          expect(
            [
              for (final (:suite, :name, :result, :error) in ran)
                (
                  test: '$suite: $name: $result',
                  timedOut: error?.contains('Test timed out') ?? false,
                ),
            ],
            [
              (
                test:
                    '$batchesFolder/batch_000_test.dart: test/a/slow_test.dart waits a minute: error',
                timedOut: true,
              ),
            ],
          );
        });
      });
    },
  );

  group(
    'Given a package whose test file test/a/later_test.dart has the library annotation @Skip(\'not yet\\nsee the plan\'), its reason two lines, beside test/a/now_test.dart, whose test passes,',
    () {
      late String package;

      setUpAll(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/later_test.dart', r'''
@Skip('not yet\nsee the plan')
library;

import 'package:test/test.dart';

void main() {
  test('waits', () => fail('runs, skipped'));
}
''');
        writeFile(package, 'test/a/now_test.dart', passing('runs'));
      });

      group('when dart test runs the batch the tool writes of them,', () {
        late List<Ran> ran;

        setUpAll(() async {
          ran = await testsRun(
            package,
            writeTestBatches(package, ['test/a'], batches: 1),
          );
        });

        test(
          'then the batch skips test/a/later_test.dart\'s test, and runs test/a/now_test.dart\'s, which passes (S457).',
          () {
            expect(
              [
                for (final (:name, :result, suite: _, error: _) in ran)
                  '$name: $result',
              ]..sort(),
              [
                'test/a/later_test.dart waits: skipped',
                'test/a/now_test.dart runs: success',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a package whose folder test/a holds test/a/vm_test.dart and test/a/browser_test.dart, which has the library annotation @TestOn(\'browser\') and imports dart:html,',
    () {
      late String package;

      setUpAll(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/vm_test.dart', passing('runs on the VM'));
        writeFile(package, 'test/a/browser_test.dart', '''
@TestOn('browser')
library;

import 'dart:html';

import 'package:test/test.dart';

void main() {
  test('finds the page', () => expect(document, isNotNull));
}
''');
      });

      group(
        'when the tool writes them into 1 batch, and dart test runs the paths it gives, on the VM,',
        () {
          late List<String> paths;
          late List<Ran> ran;

          setUpAll(() async {
            paths = writeTestBatches(package, ['test/a'], batches: 1);
            ran = await testsRun(package, paths);
          });

          test(
            'then it leaves test/a/browser_test.dart out, to run alone (S457).',
            () {
              expect(paths, [
                '$batchesFolder/batch_000_test.dart',
                'test/a/browser_test.dart',
              ]);
            },
          );

          test('then the VM\'s test runs, and passes (S457).', () {
            expect(
              [
                for (final (:name, :result, suite: _, error: _) in ran)
                  '$name: $result',
              ],
              ['test/a/vm_test.dart runs on the VM: success'],
            );
          });
        },
      );
    },
  );

  group(
    'Given a package whose test file test/a/old_test.dart has the library annotation @Deprecated(\'old\'),',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/old_test.dart', '''
@Deprecated('old')
library;

import 'package:test/test.dart';

void main() {
  test('still runs', () {});
}
''');
      });

      test(
        'when the tool writes the batches, '
        'then it refuses, naming the file and the annotation (S457).',
        () {
          final refusal = refusalOf(
            () => writeTestBatches(package, ['test/a'], batches: 2),
          );

          expect(
            refusal,
            'test/a/old_test.dart: a library annotation a batch can\'t carry: @Deprecated',
          );
        },
      );
    },
  );

  group(
    'Given a package whose test file test/a/later_test.dart has an async main,',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/later_test.dart', '''
import 'package:test/test.dart';

Future<void> main() async {
  test('waits', () {});
}
''');
      });

      test(
        'when the tool writes the batches, '
        'then it refuses, naming the file (S457).',
        () {
          final refusal = refusalOf(
            () => writeTestBatches(package, ['test/a'], batches: 2),
          );

          expect(
            refusal,
            'test/a/later_test.dart: its main is async, and a group\'s body can\'t be',
          );
        },
      );
    },
  );

  group(
    'Given a package whose test file test/a/program_test.dart holds, in a string, another program\'s async main, above its own main,',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/program_test.dart', """
import 'package:test/test.dart';

const program = r'''
Future<void> main(List<String> args) async {}
''';

void main() {
  test('runs the program', () {});
}
""");
      });

      test(
        'when the tool writes the batches, '
        'then it puts the file in a batch, by its own main (S457).',
        () {
          final paths = writeTestBatches(package, ['test/a'], batches: 2);

          expect(paths, ['$batchesFolder/batch_000_test.dart']);
        },
      );
    },
  );

  group(
    'Given a package whose folder test/a holds a test file, and whose folder test/empty holds test/empty/support.dart alone,',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/one_test.dart', passing('one'));
        writeFile(package, 'test/empty/support.dart', 'const helps = true;\n');
      });

      test(
        'when the tool runs on both folders, '
        'then it exits 1, saying test/empty holds no test file, and prints no path (S457).',
        () async {
          final ran = await Process.run(Platform.resolvedExecutable, [
            '--packages=${Directory.current.path}/.dart_tool/package_config.json',
            await heldProgram('tool/test_batches.dart'),
            '--batches',
            '2',
            'test/a',
            'test/empty',
          ], workingDirectory: package);

          expect(ran.exitCode, 1);
          expect(
            ran.stderr,
            endsWith('test_batches: test/empty holds no test file\n'),
          );
          expect(ran.stdout, isEmpty);
        },
      );
    },
  );

  group(
    'Given a package whose dart_test.yaml skips the tag hc, and whose folder test/a holds test/a/one_test.dart, test/a/two_test.dart, test/a/three_test.dart and test/a/core_test.dart, tagged hc,',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'dart_test.yaml', '''
tags:
  hc:
    skip: 'starts a scratch hc core'
''');
        writeFile(package, 'test/a/one_test.dart', passing('one'));
        writeFile(package, 'test/a/two_test.dart', passing('two'));
        writeFile(package, 'test/a/three_test.dart', passing('three'));
        writeFile(package, 'test/a/core_test.dart', '''
@Tags(['hc'])
library;

void main() {}
''');
      });

      test(
        'when the tool writes them into 2 batches with --held, '
        'then each line has the files its path holds, core_test.dart itself, run alone (S796).',
        () async {
          final ran = await Process.run(Platform.resolvedExecutable, [
            '--packages=${Directory.current.path}/.dart_tool/package_config.json',
            await heldProgram('tool/test_batches.dart'),
            '--held',
            '--batches',
            '2',
            'test/a',
          ], workingDirectory: package);

          expect(
            [ran.exitCode, ran.stdout],
            [
              0,
              '$batchesFolder/batch_000_test.dart test/a/one_test.dart test/a/two_test.dart\n'
                  '$batchesFolder/batch_001_test.dart test/a/three_test.dart\n'
                  'test/a/core_test.dart test/a/core_test.dart\n',
            ],
          );
        },
      );
    },
  );

  group(
    'Given a package whose test files test/a/one_test.dart, test/a/two_test.dart and test/b/three_test.dart hold five tests, two of them in a group and one skipped,',
    () {
      late String package;

      setUpAll(() async {
        package = await scratchFolder('package');
        writeFile(package, 'test/a/one_test.dart', '''
import 'package:test/test.dart';

void main() {
  test('reads', () {});

  group('a page', () {
    test('opens', () {});

    test('closes', () {});
  });
}
''');
        writeFile(package, 'test/a/two_test.dart', '''
import 'package:test/test.dart';

void main() {
  test('writes', () {});
}
''');
        writeFile(package, 'test/b/three_test.dart', '''
import 'package:test/test.dart';

void main() {
  test('waits', () {}, skip: 'not yet');
}
''');
      });

      group(
        'when dart test runs the files, and after them the 2 batches the tool writes of them,',
        () {
          late List<Ran> files;
          late List<Ran> batches;

          setUpAll(() async {
            files = await testsRun(package, [
              'test/a/one_test.dart',
              'test/a/two_test.dart',
              'test/b/three_test.dart',
            ]);
            batches = await testsRun(
              package,
              writeTestBatches(package, ['test/a', 'test/b'], batches: 2),
            );
          });

          test(
            'then the batches run the same five tests as the files, each named under its file\'s path, with the same results (S457).',
            () {
              final named = [
                for (final (:suite, :name, :result, error: _) in files)
                  '$suite $name: $result',
              ]..sort();

              expect(
                [
                  for (final (:name, :result, suite: _, error: _) in batches)
                    '$name: $result',
                ]..sort(),
                named,
              );
              expect(named, hasLength(5));
            },
          );
        },
      );
    },
  );

  group(
    'Given a package whose dart_test.yaml skips the tag hc, and whose folders test/a and test/b hold test/a/one_test.dart, test/a/deep/two_test.dart, test/b/three_test.dart, test/b/four_test.dart and test/b/core_test.dart, tagged hc,',
    () {
      late String package;

      setUp(() async {
        package = await scratchFolder('package');
        writeFile(package, 'dart_test.yaml', '''
tags:
  hc:
    skip: 'starts a scratch hc core'
''');
        writeFile(package, 'test/a/one_test.dart', passing('one'));
        writeFile(package, 'test/a/deep/two_test.dart', passing('two'));
        writeFile(package, 'test/b/three_test.dart', passing('three'));
        writeFile(package, 'test/b/four_test.dart', passing('four'));
        writeFile(package, 'test/b/core_test.dart', '''
@Tags(['hc'])
library;

import 'package:test/test.dart';

void main() {
  test('starts a core', () {});
}
''');
      });

      test(
        'when the tool gives the batches of 2 that hold test/b/three_test.dart and test/b/core_test.dart, '
        'then it gives the second batch, which holds three_test.dart beside one_test.dart, as the whole run deals them, then core_test.dart, run alone (S469).',
        () {
          final paths = batchesHolding(
            package,
            ['test/a', 'test/b'],
            ['test/b/three_test.dart', 'test/b/core_test.dart'],
            batches: 2,
          );

          expect(paths, [
            '$batchesFolder/batch_001_test.dart',
            'test/b/core_test.dart',
          ]);
        },
      );

      test(
        'when the tool is asked for the batches that hold test/c/five_test.dart, no file of the folders, '
        'then it refuses, naming it (S469).',
        () {
          expect(
            refusalOf(
              () => batchesHolding(
                package,
                ['test/a', 'test/b'],
                ['test/c/five_test.dart'],
                batches: 2,
              ),
            ),
            'test/c/five_test.dart isn\'t one of the folders\' test files',
          );
        },
      );
    },
  );

  /// A test file whose one test, named [name], passes, and whose library
  /// annotation says it runs on [platforms] alone.
  String passingOn(String platforms, String name) =>
      '''
@TestOn('$platforms')
library;

${passing(name)}''';

  test(
    "Given a package whose folder test holds test/a_test.dart, test/notes/b_test.dart, test/mac_test.dart, which has the library annotation @TestOn('mac-os'), and test/posix_test.dart, which has @TestOn('posix'), "
    'when the tool lists its test folder for a vm on Linux, as the nightly does there, '
    'then it gives every file but test/mac_test.dart, sorted by path (L449).',
    () async {
      final package = await scratchFolder('package');
      writeFile(package, 'test/a_test.dart', passing('a'));
      writeFile(package, 'test/notes/b_test.dart', passing('b'));
      writeFile(package, 'test/mac_test.dart', passingOn('mac-os', 'mac'));
      writeFile(package, 'test/posix_test.dart', passingOn('posix', 'posix'));

      final listed = testFilesOn(package, ['test'], os: 'linux');

      expect(listed, [
        'test/a_test.dart',
        'test/notes/b_test.dart',
        'test/posix_test.dart',
      ]);
    },
  );

  test(
    "Given a package whose folder test holds test/vm_test.dart, which has the library annotation @TestOn('vm'), "
    'when the tool lists its test folder for this machine, '
    'then it gives test/vm_test.dart (L449).',
    () async {
      final package = await scratchFolder('package');
      writeFile(package, 'test/vm_test.dart', passingOn('vm', 'vm'));

      final listed = testFilesOn(package, ['test']);

      expect(listed, ['test/vm_test.dart']);
    },
  );

  test(
    "Given a package whose folder test holds test/file_test.dart, whose library is tagged here, test/group_test.dart, one of whose groups is tagged slow and here, test/one_test.dart, one of whose tests is tagged here, test/slow_test.dart, tagged slow, and test/words_test.dart, which has a test named 'here', "
    'when the tool lists the files with a test tagged here, '
    'then it gives test/file_test.dart, test/group_test.dart and test/one_test.dart (S635).',
    () async {
      final package = await scratchFolder('package');
      writeFile(
        package,
        'test/file_test.dart',
        "@Tags(['here'])\nlibrary;\n\n${passing('file')}",
      );
      writeFile(package, 'test/group_test.dart', """
import 'package:test/test.dart';

void main() {
  group('a group', () {
    test('a test', () {});
  }, tags: ['slow', 'here']);
}
""");
      writeFile(package, 'test/one_test.dart', """
import 'package:test/test.dart';

void main() {
  group('a group', () {
    test('a test', () {});
    test('another', () {}, tags: 'here');
  });
}
""");
      writeFile(
        package,
        'test/slow_test.dart',
        "@Tags(['slow'])\nlibrary;\n\n${passing('here')}",
      );
      writeFile(package, 'test/words_test.dart', passing('here'));

      final listed = testFilesTagged(package, ['test'], 'here');

      expect(listed, [
        'test/file_test.dart',
        'test/group_test.dart',
        'test/one_test.dart',
      ]);
    },
  );

  test(
    "Given a package whose folder test holds whole_test.dart, tagged hc, one_test.dart, one of whose tests is tagged hc, suite_test.dart, tagged hc and suite, inner_test.dart, whose test tagged hc is tagged suite too, here_test.dart, tagged here and hc, mac_test.dart, tagged hc, which runs on a Mac alone (@TestOn), and words_test.dart, which has a test named 'hc', "
    'when the tool finds those with a test tagged hc and not suite, for linux, '
    'then it gives whole_test.dart and one_test.dart (S704).',
    () async {
      final package = await scratchFolder('package');
      String tagged(String tags) =>
          """
import 'package:test/test.dart';

void main() {
  test('starts no core', () {});

  test('starts a core', () {}, tags: $tags);
}
""";
      final files = {
        'test/whole_test.dart': "@Tags(['hc'])\nlibrary;\n\n${passing('a')}",
        'test/one_test.dart': tagged("'hc'"),
        'test/suite_test.dart':
            "@Tags(['hc', 'suite'])\nlibrary;\n\n${passing('a')}",
        'test/inner_test.dart': tagged("['hc', 'suite']"),
        'test/here_test.dart':
            "@Tags(['here', 'hc'])\nlibrary;\n\n${passing('a')}",
        'test/mac_test.dart':
            "@TestOn('mac-os')\n@Tags(['hc'])\nlibrary;\n\n${passing('a')}",
        'test/words_test.dart': passing('hc'),
      };
      files.forEach((path, text) => writeFile(package, path, text));

      final apart = testFilesApart(
        package,
        [...files.keys],
        os: 'linux',
        tag: 'hc',
        but: 'suite',
      );

      expect(apart, ['test/whole_test.dart', 'test/one_test.dart']);
    },
  );
}
