import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/ci_finding.dart';
import '../projects/support/folders.dart';
import '../support/executables.dart';
import 'support/workflow_steps.dart';

/// What the night's run on GitHub leaves of the server's tests (S635;
/// .github/workflows/night.yml, tool/ci_finding.dart): from its machines'
/// json reports, and that of the failing files' runs by themselves, an
/// entry for each file they show passing whole or failing.
void main() {
  /// The json report of a run of the test files [suites], by their paths, as
  /// dart test writes it, each with how many tests it [counts] and those
  /// that ended, by their names: none for one that passed, else the words
  /// it failed with. A test [never] ended comes last in its suite.
  Future<File> report(
    Map<String, ({int counts, Map<String, String?> ended, String? never})>
    suites,
  ) async {
    var id = 0;
    final events = <Map<String, Object?>>[
      {'type': 'start', 'time': 0},
    ];
    for (final MapEntry(key: path, value: suite) in suites.entries) {
      final suiteId = id++;
      final group = id++;
      events.addAll([
        {
          'suite': {'id': suiteId, 'path': path},
          'type': 'suite',
        },
        {
          'group': {
            'id': group,
            'suiteID': suiteId,
            'parentID': null,
            'name': '',
            'testCount': suite.counts,
          },
          'type': 'group',
        },
      ]);
      for (final name in [...suite.ended.keys, ?suite.never]) {
        final test = id++;
        final error = suite.ended[name];
        events.addAll([
          {
            'test': {
              'id': test,
              'name': name,
              'suiteID': suiteId,
              'groupIDs': [group],
            },
            'type': 'testStart',
          },
          if (error != null) {'testID': test, 'error': error, 'type': 'error'},
          if (name != suite.never)
            {
              'testID': test,
              'result': error == null ? 'success' : 'failure',
              'skipped': false,
              'hidden': false,
              'type': 'testDone',
            },
        ]);
      }
    }
    final file = File('${await scratchFolder('reports')}/report.json');
    await file.writeAsString('${events.map(jsonEncode).join('\n')}\n');
    return file;
  }

  group(
    'Given a machine\'s report in which test/a_test.dart passes whole and test/b_test.dart\'s "a rest" and test/c_test.dart\'s "a wait" fail, '
    'and another\'s, cut short as test/d_test.dart\'s "a core" hung, after one of test/e_test.dart\'s two tests, '
    'and a report of the failing files by themselves, in which test/b_test.dart passes whole and test/c_test.dart fails again,',
    () {
      late List<File> machines;
      late File again;

      setUpAll(() async {
        machines = [
          await report({
            'test/a_test.dart': (counts: 1, ended: {'a': null}, never: null),
            'test/b_test.dart': (
              counts: 2,
              ended: {'a start': null, 'a rest': 'waited for t1'},
              never: null,
            ),
            'test/c_test.dart': (
              counts: 1,
              ended: {'a wait': 'Expected: <2>'},
              never: null,
            ),
          }),
          await report({
            'test/e_test.dart': (counts: 2, ended: {'e': null}, never: null),
            'test/d_test.dart': (counts: 1, ended: {}, never: 'a core'),
          }),
        ];
        again = await report({
          'test/b_test.dart': (
            counts: 2,
            ended: {'a start': null, 'a rest': null},
            never: null,
          ),
          'test/c_test.dart': (
            counts: 1,
            ended: {'a wait': 'Expected: <3>'},
            never: null,
          ),
        });
      });

      test(
        'when the files to run by themselves are asked, '
        'then they are those with a failing test, the hung one among them.',
        () {
          final files = filesFailedIn(machines);

          expect(files, [
            'test/b_test.dart',
            'test/c_test.dart',
            'test/d_test.dart',
          ]);
        },
      );

      test(
        'when the files to run by themselves are asked with a report of the app\'s test/server/f_test.dart, by its path from ruddr_server, whose "a pairing" failed, '
        'then the app\'s file is among them (S842).',
        () async {
          final app = await report({
            '../ruddr_flutter/test/server/f_test.dart': (
              counts: 1,
              ended: {'a pairing': 'Unauthorized'},
              never: null,
            ),
          });

          final files = filesFailedIn([...machines, app]);

          expect(files, contains('../ruddr_flutter/test/server/f_test.dart'));
        },
      );

      group('when the finding is written,', () {
        late List<Finding> findings;

        setUpAll(() async {
          findings = await findingsIn(machines, again);
        });

        test(
          'then it holds each file that passed or failed, with what failed at first and by itself, and nothing of test/e_test.dart, which neither did.',
          () {
            expect(jsonDecode(findingJson(findings)), [
              {'name': 'test/a_test.dart', 'failures': <Object>[]},
              {
                'name': 'test/b_test.dart',
                'failures': [
                  {'name': 'a rest', 'words': 'waited for t1'},
                ],
                'again': <Object>[],
              },
              {
                'name': 'test/c_test.dart',
                'failures': [
                  {'name': 'a wait', 'words': 'Expected: <2>'},
                ],
                'again': [
                  {'name': 'a wait', 'words': 'Expected: <3>'},
                ],
              },
              {
                'name': 'test/d_test.dart',
                'failures': [
                  {
                    'name': 'a core',
                    'words': 'It never ended: its run was ended first.',
                  },
                ],
              },
            ]);
          },
        );

        test('then its words for a person say the same.', () {
          expect(findingText(findings), '''
# 2 files failed, and 1 file passed only alone

2 files of the 4 that ran passed.

## Failed

**`test/c_test.dart`**

- `a wait`

  ~~~
  Expected: <2>
  ~~~

**`test/d_test.dart`**

- `a core`

  ~~~
  It never ended: its run was ended first.
  ~~~

## Failed, then passed alone

**`test/b_test.dart`**

- `a rest`

  ~~~
  waited for t1
  ~~~
''');
        });
      });
    },
  );

  group(
    "Given the night's last job, and a finding's tool that names the files its machines' reports show failing,",
    () {
      /// How the job runs those files again, when the tool names [failed]
      /// (mechanics only): the calls of nightly.sh, each its words.
      Future<List<String>> again(List<String> failed) async {
        final folder = await scratchFolder('job');
        await Directory('$folder/ruddr_server').create();
        final calls = File('$folder/calls')..createSync();
        writeExecutable(
          '$folder/bin/dart',
          "#!/bin/sh\n${[for (final file in failed) 'echo $file\n'].join()}",
        );
        writeExecutable(
          '$folder/tool/ci/nightly.sh',
          '#!/bin/sh\necho "\$*" >> "${calls.path}"\n',
        );
        final ran = await stepRun(
          workflowAt('../.github/workflows/night.yml'),
          'finding',
          'again',
          folder: folder,
          environment: {'RUNNER_TEMP': folder},
        );
        if (ran.exit != 0) throw StateError('the step ended with ${ran.exit}');
        return calls.readAsLinesSync();
      }

      test(
        'when it names test/a_test.dart and test/units/b_test.dart, '
        'then nightly.sh runs the two by themselves, without the tests that need a machine of ours.',
        () async {
          final calls = await again([
            'test/a_test.dart',
            'test/units/b_test.dart',
          ]);

          expect(calls, ['--away test/a_test.dart test/units/b_test.dart']);
        },
      );

      test(
        'when it names none, '
        'then nightly.sh runs nothing, which with no file would be every test.',
        () async {
          final calls = await again([]);

          expect(calls, isEmpty);
        },
      );
    },
  );
}
