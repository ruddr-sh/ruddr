import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/team_settings.dart' show LandPartSetting;
import 'package:test/test.dart';

import '../../tool/ci_parts.dart'
    show
        CiRead,
        ciPartLinesOff,
        ciPartsOf,
        ciReadsOf,
        ciReadsOutside,
        teamYamlHere;
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';

/// What a part's tests read (S466; S463's map, *Base red*): each file its
/// tests read by path at run time, outside the part's paths, is one of
/// them, so a commit to it runs that part, as a docs commit to quiet.md
/// ran none of quiet_skill_test's. A read is a string from the
/// repository's root or the test's package, a string File, Directory or
/// Link opens from the package, or one given to a function that reads the
/// root by a path, in a test its script lists or its support; or a file
/// they import from outside their package's test/, or anything the part's
/// package imports from outside it, when the part holds all of it, as its
/// check analyzes it whole (L549). Such a function given anything but a
/// string is refused, as nothing is resolved. Each part's check runs
/// `ci_parts.dart reads <part>`, which fails on one. And each part's land
/// runs the tests its script lists (ciPartLinesOff).
void main() {
  /// Each of [reads], as its file, its line and its path.
  List<String> named(Iterable<CiRead> reads) => [
    for (final read in reads) '${read.file}:${read.line} ${read.path}',
  ];

  group(
    'Given a repository whose ruddr_server/test/agents/reads_test.dart reads docs/features/quiet.md, ruddr_client, its package\'s tool/test_batches.dart and tool/ci/parts.txt, by their paths as strings, three paths by a name, and a fixture\'s path, '
    'and whose support there reads ruddr_flutter\'s plist, and a file of docs/features by its name, '
    'and declares fromRoot, which the test calls for docs/dependency.md, '
    'and whose test/chats/old_test.dart, a comment, an escaped string and a raw one read docs/old.md,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its tests',
          branch: 'main',
          at: '2026-12-16T12:00:00Z',
          files: {
            'docs/features/quiet.md': 'Quiet\n',
            'docs/old.md': 'Old\n',
            'docs/dependency.md': 'Dependency\n',
            'ruddr_client/pubspec.yaml': 'name: ruddr_client\n',
            'ruddr_flutter/macos/Runner/sh.ruddr.server.plist': '<plist/>\n',
            'tool/ci/parts.txt': 'server ruddr_server/\n',
            'ruddr_server/tool/test_batches.dart': 'void main() {}\n',
            'ruddr_server/test/agents/reads_test.dart':
                "import 'dart:io';\n"
                "import 'support/reader.dart';\n"
                "const partsFile = 'tool/ci/parts.txt';\n"
                'void main() {\n'
                "  File inRepository(String path) => File('\${Directory.current.parent.path}/\$path');\n"
                "  // File('\${Directory.current.parent.path}/docs/old.md');\n"
                "  File('\${Directory.current.parent.path}/docs/features/quiet.md');\n"
                "  Directory('\${Directory.current.parent.path}/ruddr_client');\n"
                "  File('\${Directory.current.path}/tool/test_batches.dart');\n"
                "  inRepository('tool/ci/parts.txt');\n"
                "  for (final name in ['a.md', 'b.md']) inRepository(name);\n"
                "  File('\${Directory.current.parent.path}/\$plist');\n"
                "  File('../kestrel-optimizer/lib/picker.dart');\n"
                "  print('\\\${Directory.current.parent.path}/docs/old.md');\n"
                "  print(r'\${Directory.current.parent.path}/docs/old.md');\n"
                "  File(fromRoot('docs/dependency.md'));\n"
                '  inRepository(partsFile);\n'
                '}\n',
            'ruddr_server/test/agents/support/reader.dart':
                "const plist = '../ruddr_flutter/macos/Runner/sh.ruddr.server.plist';\n"
                "String featureOf(String name) => '../docs/features/\$name';\n"
                "String fromRoot(String path) => '\${Directory.current.parent.path}/\$path';\n",
            'ruddr_server/test/chats/old_test.dart':
                "import 'dart:io';\n"
                "void main() => File('\${Directory.current.parent.path}/docs/old.md');\n",
          },
        );
      });

      group('when its reads are found from its test folder test/agents,', () {
        late List<CiRead> reads;

        setUpAll(() {
          reads = ciReadsOf(repository, ['ruddr_server/test/agents/']);
        });

        test(
          'then each string from the root reads its file or folder at its line, the folder with its /.',
          () {
            expect(
              named(
                reads.where(
                  (read) =>
                      read.file == 'ruddr_server/test/agents/reads_test.dart' &&
                      (read.line == 7 || read.line == 8),
                ),
              ),
              [
                'ruddr_server/test/agents/reads_test.dart:7 docs/features/quiet.md',
                'ruddr_server/test/agents/reads_test.dart:8 ruddr_client/',
              ],
            );
          },
        );

        test(
          'then the string from its package\'s folder reads ruddr_server/tool/test_batches.dart.',
          () {
            expect(
              named(
                reads.where(
                  (read) =>
                      read.file == 'ruddr_server/test/agents/reads_test.dart' &&
                      read.line == 9,
                ),
              ),
              [
                'ruddr_server/test/agents/reads_test.dart:9 ruddr_server/tool/test_batches.dart',
              ],
            );
          },
        );

        test(
          'then its own function from the root, given a string, reads tool/ci/parts.txt.',
          () {
            expect(
              named(
                reads.where(
                  (read) =>
                      read.file == 'ruddr_server/test/agents/reads_test.dart' &&
                      read.line == 10,
                ),
              ),
              ['ruddr_server/test/agents/reads_test.dart:10 tool/ci/parts.txt'],
            );
          },
        );

        test(
          'then its function given a variable or a constant, and a string from the root that goes on with a name, are reads of no path, at their lines.',
          () {
            expect(
              named(reads.where((read) => read.path == null)),
              [
                'ruddr_server/test/agents/reads_test.dart:11 null',
                'ruddr_server/test/agents/reads_test.dart:12 null',
                'ruddr_server/test/agents/reads_test.dart:17 null',
              ],
            );
          },
        );

        test(
          'then its support\'s strings that start with ../ read the plist from the root, and docs/features/ where a name goes on from it.',
          () {
            expect(
              named(
                reads.where(
                  (read) =>
                      read.file ==
                      'ruddr_server/test/agents/support/reader.dart',
                ),
              ),
              [
                'ruddr_server/test/agents/support/reader.dart:1 ruddr_flutter/macos/Runner/sh.ruddr.server.plist',
                'ruddr_server/test/agents/support/reader.dart:2 docs/features/',
              ],
            );
          },
        );

        test(
          'then the test\'s call of its support\'s fromRoot reads docs/dependency.md, and the support\'s declaration of it is no read.',
          () {
            expect(
              named(
                reads.where(
                  (read) =>
                      read.path == 'docs/dependency.md' ||
                      read.file ==
                              'ruddr_server/test/agents/support/reader.dart' &&
                          read.line == 3,
                ),
              ),
              [
                'ruddr_server/test/agents/reads_test.dart:16 docs/dependency.md',
              ],
            );
          },
        );

        test(
          'then those are all its reads: neither the comment, nor the escaped or the raw string, nor the fixture\'s path, nor test/chats reads anything.',
          () {
            expect(named(reads), [
              'ruddr_server/test/agents/reads_test.dart:7 docs/features/quiet.md',
              'ruddr_server/test/agents/reads_test.dart:8 ruddr_client/',
              'ruddr_server/test/agents/reads_test.dart:9 ruddr_server/tool/test_batches.dart',
              'ruddr_server/test/agents/reads_test.dart:10 tool/ci/parts.txt',
              'ruddr_server/test/agents/reads_test.dart:11 null',
              'ruddr_server/test/agents/reads_test.dart:12 null',
              'ruddr_server/test/agents/reads_test.dart:16 docs/dependency.md',
              'ruddr_server/test/agents/reads_test.dart:17 null',
              'ruddr_server/test/agents/support/reader.dart:1 ruddr_flutter/macos/Runner/sh.ruddr.server.plist',
              'ruddr_server/test/agents/support/reader.dart:2 docs/features/',
            ]);
          },
        );
      });
    },
  );

  test(
    'Given a repository whose ruddr_server/test/units/fixture_test.dart opens its package\'s tool/fixture.txt by a string, the same by a constant, and an absolute path, '
    'when its reads are found, '
    'then the string alone is a read, from its package.',
    () async {
      final repository = await gitRepository();
      await commitChanges(
        repository,
        'Its tests',
        branch: 'main',
        at: '2026-12-17T12:00:00Z',
        files: {
          'ruddr_server/tool/fixture.txt': 'Fixture\n',
          'ruddr_server/test/units/fixture_test.dart':
              "import 'dart:io';\n"
              "const fixture = 'tool/fixture.txt';\n"
              'void main() {\n'
              "  File('tool/fixture.txt').readAsStringSync();\n"
              '  File(fixture).readAsStringSync();\n'
              "  File('/tmp/elsewhere.txt');\n"
              '}\n',
        },
      );

      final reads = ciReadsOf(repository, ['ruddr_server/test/units/']);

      expect(named(reads), [
        'ruddr_server/test/units/fixture_test.dart:4 ruddr_server/tool/fixture.txt',
      ]);
    },
  );

  group(
    'Given a repository whose server part\'s paths hold docs/dependency.md, '
    'and whose five tests read it through their support\'s inRepository, given a string, the test\'s constant, the support\'s constant through its import\'s prefix, a constant local to each of two tests by one name, and itself given to a map,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its tests',
          branch: 'main',
          at: '2026-12-17T12:00:00Z',
          files: {
            'docs/dependency.md': 'Dependency\n',
            'tool/ci/parts.txt': 'server ruddr_server/ docs/dependency.md\n',
            'tool/ci/server.sh':
                'package=ruddr_server\n'
                'tests="test/agents"\n',
            'ruddr_server/test/agents/support/paths.dart':
                "import 'dart:io';\n"
                "const fixturePath = 'docs/dependency.md';\n"
                "String inRepository(String path) => '\${Directory.current.parent.path}/\$path';\n",
            'ruddr_server/test/agents/by_string_test.dart':
                "import 'support/paths.dart' as paths;\n"
                "void main() => paths.inRepository('docs/dependency.md');\n",
            'ruddr_server/test/agents/by_constant_test.dart':
                "import 'support/paths.dart' show inRepository;\n"
                "const path = 'docs/dependency.md';\n"
                'void main() => inRepository(path);\n',
            'ruddr_server/test/agents/by_prefix_test.dart':
                "import 'support/paths.dart' as paths;\n"
                'void main() => paths.inRepository(paths.fixturePath);\n',
            'ruddr_server/test/agents/by_local_test.dart':
                "import 'package:test/test.dart';\n"
                "import 'support/paths.dart';\n"
                'void main() {\n'
                "  test('one', () {\n"
                "    const path = 'docs/dependency.md';\n"
                '    inRepository(path);\n'
                '  });\n'
                "  test('other', () {\n"
                "    const path = 'test/agents/fixture.txt';\n"
                '    inRepository(path);\n'
                '  });\n'
                '}\n',
            'ruddr_server/test/agents/by_map_test.dart':
                "import 'support/paths.dart';\n"
                "void main() => ['docs/dependency.md'].map(inRepository).toList();\n",
          },
        );
      });

      test(
        'when the server part\'s reads are checked, '
        'then the string passes, and each other is refused at its line, to be given as a string.',
        () {
          final outside = ciReadsOutside(repository, part: 'server');

          expect(outside, [
            'server ruddr_server/test/agents/by_constant_test.dart:3 a path not given as a string: give it as a string',
            'server ruddr_server/test/agents/by_local_test.dart:6 a path not given as a string: give it as a string',
            'server ruddr_server/test/agents/by_local_test.dart:10 a path not given as a string: give it as a string',
            'server ruddr_server/test/agents/by_map_test.dart:2 a path not given as a string: give it as a string',
            'server ruddr_server/test/agents/by_prefix_test.dart:2 a path not given as a string: give it as a string',
          ]);
        },
      );
    },
  );

  group(
    'Given a repository whose tool/ci/server.sh runs ruddr_server\'s test/agents, whose reads_test.dart reads docs/features/quiet.md, outside the server part\'s ruddr_server/, '
    'and whose tool/ci/units.sh runs its test/units, with no units line in tool/ci/parts.txt, '
    'when ruddr_server/tool/ci_parts.dart reads it, as a part\'s check runs it,',
    () {
      late ProcessResult ran;

      setUpAll(() async {
        final repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-16T12:00:00Z',
          files: {
            'docs/features/quiet.md': 'Quiet\n',
            'tool/ci/parts.txt': 'server ruddr_server/\n',
            'tool/ci/server.sh':
                'package=ruddr_server\n'
                'tests="test/agents"\n',
            'tool/ci/units.sh':
                'package=ruddr_server\n'
                'tests="test/units"\n',
            'ruddr_server/test/agents/reads_test.dart':
                "import 'dart:io';\n"
                'void main() {\n'
                "  File('\${Directory.current.parent.path}/docs/features/quiet.md');\n"
                '}\n',
            'ruddr_server/test/units/land_test.dart': 'void main() {}\n',
          },
        );
        ran = await Process.run(Platform.resolvedExecutable, [
          'run',
          'tool/ci_parts.dart',
          'reads',
          '--root',
          repository,
        ]);
      });

      test(
        'then it names the read outside its part, and the part with no line in parts.txt.',
        () {
          expect(LineSplitter.split('${ran.stdout}').toList(), [
            'server ruddr_server/test/agents/reads_test.dart:3 docs/features/quiet.md',
            'units: no line in tool/ci/parts.txt',
          ]);
        },
      );

      test('then it fails.', () {
        expect(ran.exitCode, 1);
      });
    },
  );

  group(
    'Given a repository whose app part\'s paths hold all of ruddr_flutter and its script lists test/shell, '
    'and whose test/server/pulls_test.dart there, which no part runs, imports the server\'s test/support/stand_in.dart, which imports its own executables.dart, '
    'and whose units part\'s hold ruddr_server\'s test/units alone, whose try_test.dart imports its package\'s test/support/team.dart and tool/ci_try.dart, which imports ci_reports.dart beside it,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its tests',
          branch: 'main',
          at: '2026-12-24T12:00:00Z',
          files: {
            'tool/ci/parts.txt':
                'app ruddr_flutter/\n'
                'units ruddr_server/test/units/\n',
            'tool/ci/app.sh':
                'package=ruddr_flutter\n'
                'tests="test/shell"\n',
            'tool/ci/units.sh':
                'package=ruddr_server\n'
                'tests="test/units"\n',
            'ruddr_flutter/test/shell/shell_test.dart': 'void main() {}\n',
            'ruddr_flutter/test/server/pulls_test.dart':
                "import '../../../ruddr_server/test/support/stand_in.dart';\n"
                'void main() {}\n',
            'ruddr_server/test/support/stand_in.dart':
                "import 'dart:io';\n"
                "import 'executables.dart';\n",
            'ruddr_server/test/support/executables.dart': '',
            'ruddr_server/test/support/team.dart': '',
            'ruddr_server/test/units/try_test.dart':
                "import '../../tool/ci_try.dart';\n"
                "import '../support/team.dart';\n"
                'void main() {}\n',
            'ruddr_server/tool/ci_try.dart': "import 'ci_reports.dart';\n",
            'ruddr_server/tool/ci_reports.dart': '',
          },
        );
      });

      test(
        'when the app part\'s reads are checked, '
        'then both the server\'s files are outside it, each at the import that takes it, as its analysis reads them (L549).',
        () {
          final outside = ciReadsOutside(repository, part: 'app');

          expect(outside, [
            'app ruddr_flutter/test/server/pulls_test.dart:1 ruddr_server/test/support/stand_in.dart',
            'app ruddr_server/test/support/stand_in.dart:2 ruddr_server/test/support/executables.dart',
          ]);
        },
      );

      test(
        'when the units part\'s reads are checked, '
        'then both tools are outside it, and its package\'s test/support/team.dart passes, as another part\'s (L549).',
        () {
          final outside = ciReadsOutside(repository, part: 'units');

          expect(outside, [
            'units ruddr_server/test/units/try_test.dart:1 ruddr_server/tool/ci_try.dart',
            'units ruddr_server/tool/ci_try.dart:1 ruddr_server/tool/ci_reports.dart',
          ]);
        },
      );
    },
  );

  test(
    'Given this repository, '
    'when what each part\'s tests read outside its paths in tool/ci/parts.txt is found, as tool/ci/<part>.sh lists them, '
    'then there\'s nothing, and each part that runs tests has its line.',
    () {
      final outside = ciReadsOutside(Directory.current.parent.path);

      expect(outside, isEmpty);
    },
  );

  group(
    'Given a repository whose tool/ci/app.sh lists test/shell and test/support, and whose tool/ci/units.sh lists test/units,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'Its parts',
          branch: 'main',
          at: '2026-12-17T12:00:00Z',
          files: {
            'tool/ci/app.sh':
                'package=ruddr_flutter\n'
                'tests="test/shell test/support"\n',
            'tool/ci/units.sh':
                'package=ruddr_server\n'
                'tests="test/units"\n',
            'ruddr_flutter/test/shell/app_test.dart': 'void main() {}\n',
            'ruddr_flutter/test/support/keys_test.dart': 'void main() {}\n',
            'ruddr_server/test/units/land_test.dart': 'void main() {}\n',
          },
        );
      });

      test(
        'when the app part\'s tests and files lines name both folders, and the units part\'s tests line runs tool/ci/units.sh, '
        'then nothing is off.',
        () {
          final off = ciPartLinesOff(repository, [
            _part(
              'app',
              tests: 'cd ruddr_flutter && flutter test test/shell test/support',
              files: 'cd ruddr_flutter && find test/shell test/support',
            ),
            _part('units', tests: 'tool/ci/units.sh --here 1 1'),
          ]);

          expect(off, isEmpty);
        },
      );

      test(
        'when the app part\'s tests line names no folder, '
        'then it is off, its part named, as flutter test would run every folder.',
        () {
          final off = ciPartLinesOff(repository, [
            _part('app', tests: 'cd ruddr_flutter && flutter test -j 8'),
          ]);

          expect(off, [
            'app: its tests line names no test folders: tool/ci/app.sh lists test/shell test/support',
          ]);
        },
      );

      test(
        'when the units part\'s tests line runs another part\'s script, '
        'then it is off, its part named.',
        () {
          final off = ciPartLinesOff(repository, [
            _part('units', tests: 'tool/ci/app.sh'),
          ]);

          expect(off, [
            'units: its tests line names no test folders: tool/ci/units.sh lists test/units',
          ]);
        },
      );

      test(
        'when the app part\'s tests line names both folders, and its files line leaves out test/support, '
        'then its files line is off.',
        () {
          final off = ciPartLinesOff(repository, [
            _part(
              'app',
              tests: 'cd ruddr_flutter && flutter test test/shell test/support',
              files: 'cd ruddr_flutter && find test/shell',
            ),
          ]);

          expect(off, [
            'app: its files line names test/shell: tool/ci/app.sh lists test/shell test/support',
          ]);
        },
      );
    },
  );

  test(
    'Given this machine\'s team.yaml, the server\'s own, '
    'when each part\'s tests and files lines are held to the folders its script lists, '
    'then nothing is off (S466).',
    () {
      final team = teamYamlHere();
      final parts = team == null || !File(team).existsSync()
          ? null
          : ciPartsOf(File(team).readAsStringSync());
      if (parts == null || parts.isEmpty) {
        markTestSkipped('no team.yaml here whose project ruddr has parts');
        return;
      }

      final off = ciPartLinesOff(Directory.current.parent.path, parts);

      expect(off, isEmpty);
    },
    tags: 'here',
  );
}

/// The part [name], its land's [tests] and [files] lines alone.
LandPartSetting _part(String name, {required String tests, String? files}) => (
  name: name,
  paths: const [],
  check: null,
  tests: tests,
  rerun: null,
  files: files,
  after: null,
  reads: const [],
  guard: null,
);
