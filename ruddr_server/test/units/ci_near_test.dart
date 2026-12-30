import 'dart:io';

import 'package:ruddr_server/src/units/ci_jobs.dart' show ciPartTestsIn;
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../reviews/support/review_repos.dart';
import '../support/executables.dart';
import '../team/support/team_support.dart' show gitRepository;

/// The tests near a change (S890; tool/ci/near.py), which who writes it runs
/// before handing it in: those that a changed file's name, what it declares, its
/// words or its path leads to, and the part whole where none of those can.
void main() {
  group(
    'Given a server whose TideTable, in lib/src/tides/tide_table.dart, has heightAt and says "The tide is out.", with tests of that folder\'s, of heightAt, of those words, of a support file, of a fixture and of nothing of these,',
    () {
      late String repository;

      setUp(() async {
        repository = await _repositoryOf({
          'ruddr_server/lib/src/tides/tide_table.dart': '''
class TideTable {
  /// How high it is.
  int heightAt(DateTime at) => 0;

  String get bulletin => 'The tide is out.';
}
''',
          'ruddr_server/test/tides/tide_table_test.dart': 'void main() {}\n',
          'ruddr_server/test/tides/currents_test.dart': 'void main() {}\n',
          'ruddr_server/test/harbor/moorings_test.dart':
              'void main() => print(table.heightAt(noon));\n',
          'ruddr_server/test/harbor/radio_test.dart':
              "void main() => print('The tide is out.');\n",
          'ruddr_server/test/harbor/support/harbor_world.dart':
              'class HarborWorld {\n  int boats = 2;\n}\n',
          'ruddr_server/test/harbor/boats_test.dart':
              "import 'support/harbor_world.dart';\n"
              'void main() {}\n',
          'ruddr_server/test/fixtures/buoys.json': '[]\n',
          'ruddr_server/test/harbor/buoys_test.dart':
              "void main() => File('test/fixtures/buoys.json');\n",
          'ruddr_server/test/harbor/lamps_test.dart': 'void main() {}\n',
        });
      });

      test(
        'when what heightAt gives changes, '
        'then the test named for its file, its folder\'s and the one that calls it are near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_server/lib/src/tides/tide_table.dart': '''
class TideTable {
  /// How high it is.
  int heightAt(DateTime at) => 1;

  String get bulletin => 'The tide is out.';
}
''',
          });

          final near = await _nearIn(repository);

          expect(near.files['server'], [
            'ruddr_server/test/harbor/moorings_test.dart',
            'ruddr_server/test/tides/currents_test.dart',
            'ruddr_server/test/tides/tide_table_test.dart',
          ]);
        },
      );

      test(
        'when it says "Low tide." in place of those words, '
        'then the test that holds them is near, and the one of heightAt isn\'t.',
        () async {
          await _changes(repository, {
            'ruddr_server/lib/src/tides/tide_table.dart': '''
class TideTable {
  /// How high it is.
  int heightAt(DateTime at) => 0;

  String get bulletin => 'Low tide.';
}
''',
          });

          final near = await _nearIn(repository);

          expect(near.files['server'], [
            'ruddr_server/test/harbor/radio_test.dart',
            'ruddr_server/test/tides/currents_test.dart',
            'ruddr_server/test/tides/tide_table_test.dart',
          ]);
        },
      );

      test(
        'when a comment of its file alone changes, '
        'then its folder\'s tests are near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_server/lib/src/tides/tide_table.dart': '''
class TideTable {
  /// How high the water is.
  int heightAt(DateTime at) => 0;

  String get bulletin => 'The tide is out.';
}
''',
          });

          final near = await _nearIn(repository);

          expect(near.files['server'], [
            'ruddr_server/test/tides/currents_test.dart',
            'ruddr_server/test/tides/tide_table_test.dart',
          ]);
        },
      );

      test(
        'when the support file changes, '
        'then the test that imports it is near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_server/test/harbor/support/harbor_world.dart':
                'class HarborWorld {\n  int boats = 3;\n}\n',
          });

          final near = await _nearIn(repository);

          expect(near.files['server'], [
            'ruddr_server/test/harbor/boats_test.dart',
          ]);
        },
      );

      test(
        'when the fixture changes, '
        'then the test that names its path is near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_server/test/fixtures/buoys.json': '["red"]\n',
          });

          final near = await _nearIn(repository);

          expect(near.files['server'], [
            'ruddr_server/test/harbor/buoys_test.dart',
          ]);
        },
      );

      test(
        'when its package\'s pubspec changes, '
        'then the server\'s part is whole, and it says why.',
        () async {
          await _changes(repository, {
            'ruddr_server/pubspec.yaml': 'name: ruddr_server\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, {
            'server': "ruddr_server/pubspec.yaml is a package's own settings",
          });
        },
      );

      test(
        'when a migration is added, '
        'then the server\'s part is whole, and it says why.',
        () async {
          await _changes(repository, {
            'ruddr_server/migrations/2/migration.sql': 'BEGIN;\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, {
            'server': 'ruddr_server/migrations/2/migration.sql is a migration',
          });
        },
      );

      test(
        'when its generated code changes, '
        'then the server\'s part is whole, and it says why.',
        () async {
          await _changes(repository, {
            'ruddr_server/lib/src/generated/tide.dart': 'class Tide {}\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, {
            'server':
                'ruddr_server/lib/src/generated/tide.dart is generated code',
          });
        },
      );

      test(
        'when a file that no test is near is added, '
        'then the server\'s part is whole, and it names the file.',
        () async {
          await _changes(repository, {
            'ruddr_server/lib/src/lights/beacon.dart': 'class Beacon {}\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, {
            'server': 'no test is near ruddr_server/lib/src/lights/beacon.dart',
          });
        },
      );
    },
  );

  test(
    'Given a server whose metres, in lib/src/tides/metres.dart, 101 tests of test/harbor import and call, and one test of test/tides doesn\'t, '
    'when what metres gives changes, '
    'then the test of its folder alone is near, as a file that so many take tells nothing.',
    () async {
      final repository = await _repositoryOf({
        'ruddr_server/lib/src/tides/metres.dart':
            'int metres(int feet) => feet ~/ 3;\n',
        'ruddr_server/test/tides/currents_test.dart': 'void main() {}\n',
        for (var n = 0; n < 101; n++)
          'ruddr_server/test/harbor/berth${n}_test.dart':
              "import 'package:ruddr_server/src/tides/metres.dart';\n"
              'void main() => print(metres(9));\n',
      });
      await _changes(repository, {
        'ruddr_server/lib/src/tides/metres.dart':
            'int metres(int feet) => feet * 3 ~/ 10;\n',
      });

      final near = await _nearIn(repository);

      expect(near.files['server'], [
        'ruddr_server/test/tides/currents_test.dart',
      ]);
    },
  );

  test(
    'Given the land system\'s Slipway, in lib/src/units/slipway.dart, with a test of its own in test/units, and a server\'s test of test/harbor, '
    'when Slipway changes, '
    'then its own test is near for the units part, and the server\'s part neither is whole for it nor has that one near.',
    () async {
      final repository = await _repositoryOf({
        'ruddr_server/lib/src/units/slipway.dart':
            'class Slipway {\n  int boats = 1;\n}\n',
        'ruddr_server/test/units/slipway_test.dart': 'void main() {}\n',
        'ruddr_server/test/harbor/lamps_test.dart': 'void main() {}\n',
      });
      await _changes(repository, {
        'ruddr_server/lib/src/units/slipway.dart':
            'class Slipway {\n  int boats = 2;\n}\n',
      });

      final near = await _nearIn(repository);

      expect(near.whole, isEmpty);
      expect(near.files, {
        'units': ['ruddr_server/test/units/slipway_test.dart'],
      });
    },
  );

  test(
    'Given a server that skips the tag hc, with core_test.dart, which is tagged so, and lamps_test.dart, whose text writes a test tagged so, '
    'when both change, '
    'then lamps_test.dart alone is near, and the server\'s part isn\'t whole for core_test.dart, which its runs skip.',
    () async {
      final repository = await _repositoryOf({
        'ruddr_server/dart_test.yaml':
            "tags:\n  hc:\n    skip: 'starts a core'\n",
        'ruddr_server/test/harbor/core_test.dart': 'void main() {}\n',
        'ruddr_server/test/harbor/lamps_test.dart': 'void main() {}\n',
      });
      await _changes(repository, {
        'ruddr_server/test/harbor/core_test.dart':
            "@Tags(['hc'])\nlibrary;\n\nvoid main() {}\n",
        'ruddr_server/test/harbor/lamps_test.dart':
            "void main() => print('''\n@Tags(['hc'])\n''');\n",
      });

      final near = await _nearIn(repository);

      expect(near.whole, isEmpty);
      expect(near.files, {
        'server': ['ruddr_server/test/harbor/lamps_test.dart'],
      });
    },
  );

  group(
    'Given a server whose metres, in lib/src/tides/depths.dart, is a function outside any class, with a test in that folder\'s and two in another, one of which calls it,',
    () {
      late String repository;

      setUp(() async {
        repository = await _repositoryOf({
          'ruddr_server/lib/src/tides/depths.dart': '''
Iterable<(int, String)> metres(String words) {
  final deep = words.length;
  return [(deep, words)];
}
''',
          'ruddr_server/test/tides/currents_test.dart': 'void main() {}\n',
          'ruddr_server/test/harbor/soundings_test.dart':
              "void main() => print(metres('six'));\n",
          'ruddr_server/test/harbor/lamps_test.dart': 'void main() {}\n',
        });
      });

      test(
        'when a line of its body alone changes, '
        'then its folder\'s test and the one that calls it are near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_server/lib/src/tides/depths.dart': '''
Iterable<(int, String)> metres(String words) {
  final deep = words.length + 1;
  return [(deep, words)];
}
''',
          });

          final near = await _nearIn(repository);

          expect(near.files['server'], [
            'ruddr_server/test/harbor/soundings_test.dart',
            'ruddr_server/test/tides/currents_test.dart',
          ]);
        },
      );
    },
  );

  group(
    'Given an app whose tide_view.dart, in lib/src/shell, has a test named for it in test/shell, beside lamp_view_test.dart,',
    () {
      late String repository;

      setUp(() async {
        repository = await _repositoryOf({
          'ruddr_flutter/lib/src/shell/tide_view.dart':
              'class TideView {\n  int rows = 1;\n}\n',
          'ruddr_flutter/test/shell/tide_view_test.dart': 'void main() {}\n',
          'ruddr_flutter/test/shell/lamp_view_test.dart': 'void main() {}\n',
          'ruddr_flutter/windows/runner/main.cpp': 'int main();\n',
          'ruddr_flutter/windows/runner/horn.h': 'int horn();\n',
          'ruddr_flutter/windows/runner/horn.cpp': '#include "horn.h"\n',
          'ruddr_flutter/test/shell/horn_sounds_test.dart':
              "void main() => print('windows/runner/horn.cpp');\n",
          'ruddr_flutter/windows/pack.sh': 'sh windows/sign.sh\n',
          'ruddr_flutter/windows/sign.sh': 'echo signed\n',
          'ruddr_flutter/test/shell/packed_test.dart':
              "void main() => print('windows/pack.sh');\n",
        });
      });

      test(
        'when tide_view.dart changes, '
        'then the test named for it is near, and its folder\'s other isn\'t, as test/shell is nearly half of all the tests\' time.',
        () async {
          await _changes(repository, {
            'ruddr_flutter/lib/src/shell/tide_view.dart':
                'class TideView {\n  int rows = 2;\n}\n',
          });

          final near = await _nearIn(repository);

          expect(near.files['app'], [
            'ruddr_flutter/test/shell/tide_view_test.dart',
          ]);
        },
      );

      test(
        'when a file of its Windows runner that no test names changes with tide_view.dart, '
        'then the test named for tide_view.dart is near alone, as the app\'s tests don\'t run the other.',
        () async {
          await _changes(repository, {
            'ruddr_flutter/windows/runner/main.cpp': 'int main() {}\n',
            'ruddr_flutter/lib/src/shell/tide_view.dart':
                'class TideView {\n  int rows = 2;\n}\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, isEmpty);
          expect(near.files['app'], [
            'ruddr_flutter/test/shell/tide_view_test.dart',
          ]);
        },
      );

      test(
        'when a header of its Windows runner changes, which horn.cpp includes, '
        'then the test that names horn.cpp is near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_flutter/windows/runner/horn.h': 'long horn();\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, isEmpty);
          expect(near.files['app'], [
            'ruddr_flutter/test/shell/horn_sounds_test.dart',
          ]);
        },
      );

      test(
        'when sign.sh changes, which pack.sh runs, '
        'then the test that names pack.sh is near, and no other.',
        () async {
          await _changes(repository, {
            'ruddr_flutter/windows/sign.sh': 'echo signed twice\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, isEmpty);
          expect(near.files['app'], [
            'ruddr_flutter/test/shell/packed_test.dart',
          ]);
        },
      );

      test(
        'when a font is added, '
        'then the app\'s part is whole, and it says why.',
        () async {
          await _changes(repository, {
            'ruddr_flutter/fonts/Harbor.ttf': 'glyphs\n',
          });

          final near = await _nearIn(repository);

          expect(near.whole, {
            'app': 'ruddr_flutter/fonts/Harbor.ttf is a font or a picture',
          });
        },
      );
    },
  );

  test(
    'Given the tests that near.py always names with a part, '
    'when each is looked for in its package, '
    'then it is there, so that one moved or renamed is named anew.',
    () {
      final script = File(_nearScript).readAsStringSync();
      final apps = ciPartTestsIn(Directory.current.parent.path)['app']!;

      final named = [
        for (final match in RegExp(
          r"'(test/[\w/]+_test\.dart)': ",
        ).allMatches(script))
          match[1]!,
      ];

      expect(named, isNotEmpty);
      expect(
        [
          for (final test in named)
            if (!File(test).existsSync() &&
                !apps.contains('ruddr_flutter/$test'))
              test,
        ],
        isEmpty,
      );
    },
  );
}

/// This repository's tool/ci/near.py.
final _nearScript = '${Directory.current.parent.path}/tool/ci/near.py';

/// When each commit is made.
const _at = '2026-12-28T12:00:00Z';

/// What near.py says: each part's test files near the change, sorted, by the
/// part's name; and why each part that's [whole] is.
typedef _Near = ({Map<String, List<String>> files, Map<String, String> whole});

/// A repository of a server, a units and an app part, as this one's are
/// listed, which holds near.py and [files], each its path and its text, in one
/// commit (mechanics only).
Future<String> _repositoryOf(Map<String, String> files) async {
  final repository = await gitRepository(name: 'atlas');
  await _takesNear(
    repository,
    'server ruddr_server/\n'
    'units ruddr_server/lib/src/units/ ruddr_server/test/units/\n'
    'app ruddr_flutter/',
  );
  await commitChanges(
    repository,
    'its tests',
    branch: 'main',
    at: _at,
    files: {
      'tool/ci/server.sh':
          'package=ruddr_server\ntests="test/tides test/harbor"\n',
      'tool/ci/units.sh': 'package=ruddr_server\ntests="test/units"\n',
      'tool/ci/app.sh': 'package=ruddr_flutter\ntests="test/shell"\n',
      ...files,
    },
  );
  return repository;
}

/// Has [checkout]'s next commit hold near.py, and [parts] as its parts' list,
/// with all else in it (mechanics only).
Future<void> _takesNear(String checkout, String parts) async {
  copyExecutable(_nearScript, '$checkout/tool/ci/near.py');
  await File('$checkout/tool/ci/parts.txt').writeAsString('$parts\n');
  await gitIn(checkout, ['add', '-A']);
}

/// Writes [files] over [repository]'s, in a commit of their own.
Future<void> _changes(String repository, Map<String, String> files) =>
    commitChanges(
      repository,
      'the change',
      branch: 'main',
      at: _at,
      files: files,
    );

/// What near.py says of [repository]'s last commit.
Future<_Near> _nearIn(String repository) async {
  final ran = await Process.run(
    'python3',
    ['tool/ci/near.py', 'HEAD^', 'HEAD'],
    workingDirectory: repository,
    environment: scratchGit,
  );
  if (ran.exitCode != 0) throw StateError('near.py: ${ran.stderr}');
  final files = <String, List<String>>{};
  final whole = <String, String>{};
  for (final line in '${ran.stdout}'.trim().split('\n')) {
    if (line.split('\t') case [final part, final file, final why]) {
      if (file == 'whole') {
        whole[part] = why;
      } else {
        (files[part] ??= []).add(file);
      }
    }
  }
  return (files: files, whole: whole);
}
