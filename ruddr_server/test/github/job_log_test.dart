import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/job_log.dart';
import 'package:test/test.dart';

import 'support/pull_shapes.dart';

/// A job's log read by GitHub's marks alone (S970; design page 149): each
/// line's time and mark apart from its words, and which step each line is in,
/// on made-up logs in the shape of GitHub's.
void main() {
  /// Second [second] of the minute the jobs here ran in.
  DateTime at(int second) => DateTime.utc(2026, 12, 10, 9, 0, second);

  /// [steps] with the lines of [log] each has, of those kept, from line
  /// [firstKept] on.
  List<ReviewCheckStep> placed(
    String log,
    List<Map<String, Object?>> steps, {
    int firstKept = 1,
  }) {
    final placer = StepPlacer(stepsOf({'steps': steps}));
    final lines = const LineSplitter().convert(log);
    for (final (at, line) in lines.indexed) {
      placer.take(line, at + 1);
    }
    return placer.placed(first: firstKept, last: lines.length);
  }

  /// The first line and the last of each of [steps], by its name.
  Map<String, String> linesOf(List<ReviewCheckStep> steps) => {
    for (final step in steps)
      step.name: step.firstLine == null
          ? 'none'
          : '${step.firstLine} to ${step.lastLine}',
  };

  group('Given a line of a job\'s log,', () {
    test(
      'when it has a colour among its words, '
      'then its time stands apart, and its colour stays.',
      () {
        final line = logLineOf(
          '2026-12-10T09:00:04.1234567Z \x1b[31m-1\x1b[0m: Some tests failed.',
        );

        expect(
          (line.at, line.mark, line.text),
          (
            DateTime.utc(2026, 12, 10, 9, 0, 4, 123, 456),
            null,
            '\x1b[31m-1\x1b[0m: Some tests failed.',
          ),
        );
      },
    );

    test(
      'when GitHub marks it an error, '
      'then its mark stands apart from its words.',
      () {
        final line = logLineOf(
          '2026-12-10T09:00:04.1000000Z ##[error]The tide is out.',
        );

        expect(
          (line.mark, line.text),
          (
            ReviewCheckMark.error,
            'The tide is out.',
          ),
        );
      },
    );

    test(
      'when it\'s a command an action ran, '
      'then its mark stands apart from its words.',
      () {
        final line = logLineOf(
          '2026-12-10T09:00:04.1000000Z [command]/usr/bin/git version',
        );

        expect(
          (line.mark, line.text),
          (
            ReviewCheckMark.command,
            '/usr/bin/git version',
          ),
        );
      },
    );

    test(
      'when it starts a composite action\'s step named "Moor; then [wait]", '
      'then its mark stands apart, and its words are that name.',
      () {
        final line = logLineOf(
          '2026-12-10T09:00:04.1000000Z ##[start-action '
          'display=Moor%3B then [wait%5D;id=__self.__run]',
        );

        expect(
          (line.mark, line.text),
          (
            ReviewCheckMark.action,
            'Moor; then [wait]',
          ),
        );
      },
    );

    test(
      'when it ends a composite action\'s step, '
      'then it has its mark, and no words.',
      () {
        final line = logLineOf(
          '2026-12-10T09:00:04.1000000Z ##[end-action '
          'id=__self.__run;outcome=success;conclusion=success;duration_ms=9]',
        );

        expect((line.mark, line.text), (ReviewCheckMark.actionEnd, ''));
      },
    );

    test(
      'when it has no time, as the second of two written at once, '
      'then it has none, and all its words.',
      () {
        final line = logLineOf('  Expected: null');

        expect(
          (line.at, line.mark, line.text),
          (
            null,
            null,
            '  Expected: null',
          ),
        );
      },
    );
  });

  group(
    'Given a job that set itself up, checked the code out, resolved its packages in a composite action, '
    'and failed at "Run the tests", its report skipped, with GitHub\'s own cleanup after,',
    () {
      const log = '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:00.2000000Z ##[group]Operating System
2026-12-10T09:00:00.3000000Z Ubuntu
2026-12-10T09:00:00.4000000Z ##[endgroup]
2026-12-10T09:00:01.1000000Z ##[group]Run actions/checkout@v5
2026-12-10T09:00:01.2000000Z ##[endgroup]
2026-12-10T09:00:01.3000000Z [command]/usr/bin/git version
2026-12-10T09:00:02.1000000Z ##[group]Run ./.github/actions/resolve
2026-12-10T09:00:02.2000000Z ##[endgroup]
2026-12-10T09:00:02.3000000Z ##[start-action display=Get them;id=__self.__run]
2026-12-10T09:00:02.4000000Z ##[group]Run dart pub get
2026-12-10T09:00:03.1000000Z Got dependencies!
2026-12-10T09:00:03.2000000Z ##[end-action id=__self.__run;outcome=success;conclusion=success;duration_ms=100]
2026-12-10T09:00:04.1000000Z ##[group]Run dart test
2026-12-10T09:00:04.2000000Z ##[endgroup]
2026-12-10T09:00:05.1000000Z ##[error]the tide test failed
2026-12-10T09:00:05.2000000Z +15 -1: Some tests failed.
2026-12-10T09:00:06.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:06.2000000Z Post job cleanup.
2026-12-10T09:00:06.3000000Z Cleaning up orphan processes
''';
      late List<ReviewCheckStep> steps;

      setUpAll(() {
        steps = placed(log, [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Run actions/checkout@v5',
            started: at(1),
            completed: at(2),
            conclusion: 'success',
          ),
          stepShape(
            3,
            'Resolve the packages',
            started: at(2),
            completed: at(4),
            conclusion: 'success',
          ),
          stepShape(
            4,
            'Run the tests',
            started: at(4),
            completed: at(6),
            conclusion: 'failure',
          ),
          stepShape(
            5,
            'Send the report',
            started: at(6),
            completed: at(6),
            conclusion: 'skipped',
          ),
          stepShape(
            9,
            'Post Run actions/checkout@v5',
            started: at(6),
            completed: at(6),
            conclusion: 'success',
          ),
          stepShape(
            10,
            'Complete job',
            started: at(6),
            completed: at(6),
            conclusion: 'success',
          ),
        ]);
      });

      group('when its log is read,', () {
        test(
          'then each step starts at its own mark, the failed one ends at its last error, and the cleanup has the rest.',
          () {
            expect(linesOf(steps), {
              'Set up job': '1 to 4',
              'Run actions/checkout@v5': '5 to 7',
              'Resolve the packages': '8 to 13',
              'Run the tests': '14 to 18',
              'Send the report': 'none',
              'Post Run actions/checkout@v5': '19 to 20',
              'Complete job': 'none',
            });
          },
        );

        test('then each step that GitHub marks says what it runs.', () {
          expect(
            {for (final step in steps) step.name: ?step.runs},
            {
              'Run actions/checkout@v5': 'actions/checkout@v5',
              'Resolve the packages': './.github/actions/resolve',
              'Run the tests': 'dart test',
            },
          );
        });

        test('then the step it ended at is "Run the tests".', () {
          expect(endedAtStep(steps)?.name, 'Run the tests');
        });
      });
    },
  );

  test(
    'Given a composite action\'s step and "Bring the tides" after it, begun in one second, where a step of the action\'s step started a group too, '
    'when their log is read, '
    'then "Bring the tides" starts at the first group after the action\'s own.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run ./.github/actions/tides
2026-12-10T09:00:01.2000000Z ##[start-action display=Lay out;id=__self.__self]
2026-12-10T09:00:01.3000000Z ##[start-action display=Make;id=__self.__self.__run]
2026-12-10T09:00:01.4000000Z ##[group]Run mkdir -p tides
2026-12-10T09:00:01.5000000Z ##[end-action id=__self.__self.__run;outcome=success;conclusion=success;duration_ms=100]
2026-12-10T09:00:01.6000000Z ##[end-action id=__self.__self;outcome=success;conclusion=success;duration_ms=100]
2026-12-10T09:00:01.7000000Z ##[group]Run ./bring.sh
2026-12-10T09:00:01.8000000Z brought
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Lay the tides out',
            started: at(1),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            3,
            'Bring the tides',
            started: at(1),
            completed: at(2),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Lay the tides out': '2 to 7',
        'Bring the tides': '8 to 9',
      });
    },
  );

  test(
    'Given a job whose cleanup after "Run actions/cache@v4" failed, which GitHub marks no start of, '
    'when its log is read, '
    'then the cleanup has its error\'s line.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run actions/cache@v4
2026-12-10T09:00:01.2000000Z Cache restored
2026-12-10T09:00:03.1000000Z Post job cleanup.
2026-12-10T09:00:03.2000000Z ##[error]No room for the cache.
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Run actions/cache@v4',
            started: at(1),
            completed: at(2),
            conclusion: 'success',
          ),
          stepShape(
            5,
            'Post Run actions/cache@v4',
            started: at(3),
            completed: at(3),
            conclusion: 'failure',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Run actions/cache@v4': '2 to 4',
        'Post Run actions/cache@v4': '5 to 5',
      });
    },
  );

  test(
    'Given a job that failed in a step of a composite action\'s, with GitHub\'s own cleanup after, '
    'when its log is read, '
    'then the action\'s step ends where that step of its does, and the cleanup has the rest.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run ./.github/actions/tides
2026-12-10T09:00:01.2000000Z ##[start-action display=Test;id=__self.__run]
2026-12-10T09:00:01.3000000Z ##[group]Run dart test
2026-12-10T09:00:02.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:02.2000000Z ##[end-action id=__self.__run;outcome=failure;conclusion=failure;duration_ms=100]
2026-12-10T09:00:02.3000000Z Cleaning up orphan processes
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test the tides',
            started: at(1),
            completed: at(2),
            conclusion: 'failure',
          ),
          stepShape(
            3,
            'Complete job',
            started: at(2),
            completed: at(2),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Test the tides': '2 to 6',
        'Complete job': '7 to 7',
      });
    },
  );

  test(
    'Given a job that failed in a composite action, at its step "Test", whose step "Report" ran all the same and wrote an error, but passed, '
    'when its log is read, '
    'then the action\'s step ends where "Test" does, and the cleanup has what comes after "Report".',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run ./.github/actions/tides
2026-12-10T09:00:01.2000000Z ##[start-action display=Test;id=__self.__run]
2026-12-10T09:00:02.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:02.2000000Z ##[end-action id=__self.__run;outcome=failure;conclusion=failure;duration_ms=900]
2026-12-10T09:00:02.3000000Z ##[start-action display=Report;id=__self.__run_2]
2026-12-10T09:00:03.1000000Z ##[error]the tide test failed
2026-12-10T09:00:03.2000000Z 1 test reported
2026-12-10T09:00:03.3000000Z ##[end-action id=__self.__run_2;outcome=success;conclusion=success;duration_ms=900]
2026-12-10T09:00:04.1000000Z Cleaning up orphan processes
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test the tides',
            started: at(1),
            completed: at(4),
            conclusion: 'failure',
          ),
          stepShape(
            3,
            'Complete job',
            started: at(4),
            completed: at(4),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Test the tides': '2 to 5',
        'Complete job': '10 to 10',
      });
    },
  );

  test(
    'Given a job that failed in a composite action, at its step "Test", after its step "Look" failed and was let by, '
    'when its log is read, '
    'then the action\'s step ends where "Test" does.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run ./.github/actions/tides
2026-12-10T09:00:01.2000000Z ##[start-action display=Look;id=__self.__run]
2026-12-10T09:00:01.3000000Z ##[error]no tide table
2026-12-10T09:00:01.4000000Z ##[end-action id=__self.__run;outcome=failure;conclusion=success;duration_ms=200]
2026-12-10T09:00:02.1000000Z ##[start-action display=Test;id=__self.__run_2]
2026-12-10T09:00:03.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:03.2000000Z ##[end-action id=__self.__run_2;outcome=failure;conclusion=failure;duration_ms=1100]
2026-12-10T09:00:04.1000000Z Cleaning up orphan processes
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test the tides',
            started: at(1),
            completed: at(4),
            conclusion: 'failure',
          ),
          stepShape(
            3,
            'Complete job',
            started: at(4),
            completed: at(4),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Test the tides': '2 to 8',
        'Complete job': '9 to 9',
      });
    },
  );

  test(
    'Given a job that failed in a composite action within another, at its step "Test", with "Report" after it in both, '
    'when its log is read, '
    'then the outer action\'s step ends where "Test" does.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run ./.github/actions/tides
2026-12-10T09:00:01.2000000Z ##[start-action display=Tides;id=__self.__tides]
2026-12-10T09:00:01.3000000Z ##[start-action display=Test;id=__self.__tides.__run]
2026-12-10T09:00:02.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:02.2000000Z ##[end-action id=__self.__tides.__run;outcome=failure;conclusion=failure;duration_ms=900]
2026-12-10T09:00:02.3000000Z ##[start-action display=Report;id=__self.__tides.__run_2]
2026-12-10T09:00:02.4000000Z ##[end-action id=__self.__tides.__run_2;outcome=success;conclusion=success;duration_ms=100]
2026-12-10T09:00:02.5000000Z ##[end-action id=__self.__tides;outcome=failure;conclusion=failure;duration_ms=1300]
2026-12-10T09:00:03.1000000Z ##[start-action display=Report;id=__self.__run]
2026-12-10T09:00:03.2000000Z ##[end-action id=__self.__run;outcome=success;conclusion=success;duration_ms=100]
2026-12-10T09:00:04.1000000Z Cleaning up orphan processes
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test the tides',
            started: at(1),
            completed: at(4),
            conclusion: 'failure',
          ),
          stepShape(
            3,
            'Complete job',
            started: at(4),
            completed: at(4),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Test the tides': '2 to 6',
        'Complete job': '12 to 12',
      });
    },
  );

  test(
    'Given a failed step and "Tell the harbour" after it, which runs all the same, '
    'when their log is read, '
    'then each starts at its own mark.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run dart test
2026-12-10T09:00:02.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:02.2000000Z ##[group]Run ./tell.sh
2026-12-10T09:00:03.1000000Z told
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test',
            started: at(1),
            completed: at(2),
            conclusion: 'failure',
          ),
          stepShape(
            3,
            'Tell the harbour',
            started: at(2),
            completed: at(3),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Test': '2 to 3',
        'Tell the harbour': '4 to 5',
      });
    },
  );

  test(
    'Given a failed step that wrote a line more after its error, and "Tell the harbour" after it, which runs all the same, '
    'when their log is read, '
    'then the failed step ends at its error, and that line is no step\'s.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run dart test
2026-12-10T09:00:02.1000000Z ##[error]Process completed with exit code 1.
2026-12-10T09:00:02.2000000Z the tide is out
2026-12-10T09:00:02.3000000Z ##[group]Run ./tell.sh
2026-12-10T09:00:03.1000000Z told
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test',
            started: at(1),
            completed: at(2),
            conclusion: 'failure',
          ),
          stepShape(
            3,
            'Tell the harbour',
            started: at(2),
            completed: at(3),
            conclusion: 'success',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Test': '2 to 3',
        'Tell the harbour': '5 to 6',
      });
    },
  );

  test(
    'Given a step that passed with an error among its lines, in the second that "Test" after it began, which failed, '
    'when their log is read, '
    'then "Test" starts at its own mark, and the error is the step\'s before it.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run ./look.sh
2026-12-10T09:00:02.1000000Z ##[error]no tide table, going on without
2026-12-10T09:00:02.2000000Z ##[group]Run dart test
2026-12-10T09:00:03.1000000Z ##[error]Process completed with exit code 1.
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Look',
            started: at(1),
            completed: at(2),
            conclusion: 'success',
          ),
          stepShape(
            3,
            'Test',
            started: at(2),
            completed: at(3),
            conclusion: 'failure',
          ),
        ],
      );

      expect(linesOf(steps), {
        'Set up job': '1 to 1',
        'Look': '2 to 3',
        'Test': '4 to 5',
      });
    },
  );

  test(
    'Given a job of two steps whose log is kept from line 4 on, in the midst of the second, '
    'when its steps are placed, '
    'then the first has no lines, and the second those kept.',
    () {
      final steps = placed(
        '''
2026-12-10T09:00:00.1000000Z Current runner version: '2.330.0'
2026-12-10T09:00:01.1000000Z ##[group]Run dart test
2026-12-10T09:00:02.1000000Z the first tide
2026-12-10T09:00:03.1000000Z the second tide
2026-12-10T09:00:04.1000000Z the third tide
''',
        [
          stepShape(
            1,
            'Set up job',
            started: at(0),
            completed: at(1),
            conclusion: 'success',
          ),
          stepShape(
            2,
            'Test',
            started: at(1),
            completed: at(4),
            conclusion: 'success',
          ),
        ],
        firstKept: 4,
      );

      expect(linesOf(steps), {'Set up job': 'none', 'Test': '4 to 5'});
    },
  );
}
