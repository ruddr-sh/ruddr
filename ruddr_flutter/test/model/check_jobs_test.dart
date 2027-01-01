import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/check_jobs.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart';

// A PR's checks by job (A814; github.md, *The Checks list says how far they are,
// then each job*; design page 163), and about how long is left of them.

/// When these tests read them.
final _now = DateTime(2026, 11, 19, 14);

DateTime _ago(int minutes) => _now.subtract(Duration(minutes: minutes));

/// The id GitHub gave the run [name], by its [number] where the scenario has one.
String _idOf(String name, int? number) => number == null ? name : 'run/$number';

/// A check that began [began] minutes ago and ended as [state], [took] minutes later.
ReviewChecksRow _ended(
  String name, {
  int? number,
  ReviewChecksState state = ReviewChecksState.passed,
  int began = 30,
  required int took,
}) => ReviewChecksRow(
  id: _idOf(name, number),
  name: name,
  state: state,
  startedAt: _ago(began),
  endedAt: _ago(began - took),
);

/// A check that has run for [minutes].
ReviewChecksRow _runs(String name, int minutes, {int? number}) =>
    ReviewChecksRow(
      id: _idOf(name, number),
      name: name,
      state: ReviewChecksState.running,
      startedAt: _ago(minutes),
      waits: false,
    );

/// A check that waits for a machine.
ReviewChecksRow _waits(String name, {int? number}) => ReviewChecksRow(
  id: _idOf(name, number),
  name: name,
  state: ReviewChecksState.running,
  waits: true,
);

ReviewChecks _checks(List<ReviewChecksRow> rows) {
  int standing(ReviewChecksState state) =>
      rows.where((row) => row.state == state).length;
  return ReviewChecks(
    head: 'c2',
    checks: rows.length,
    runningChecks: standing(ReviewChecksState.running),
    failedChecks: standing(ReviewChecksState.failed),
    cancelledChecks: standing(ReviewChecksState.cancelled),
    rows: rows,
  );
}

List<String> _names(Iterable<ReviewChecksRow> rows) => [
  for (final row in rows) row.name,
];

void main() {
  test(
    'Given jobs made in turn, the second and the fourth under way, the third with a failure, '
    'when they are read by job, '
    'then the one with a failure comes first, then the two under way as they were made, then the rest so.',
    () {
      final jobs = checkJobsOf(
        _checks([
          _ended('Analyze', number: 60, took: 2),
          _waits('Bootstrap (2)', number: 52),
          _waits('Bootstrap (1)', number: 51),
          _ended('Web (1)', number: 32, took: 3),
          _ended(
            'Web (2)',
            number: 31,
            state: ReviewChecksState.failed,
            took: 4,
          ),
          _runs('Unit (1)', 2, number: 22),
          _ended('Unit (2)', number: 21, took: 3),
          _ended('Format', number: 9, took: 1),
        ]),
      );

      expect(
        [for (final job in jobs) job.name],
        ['Web', 'Unit', 'Bootstrap', 'Format', 'Analyze'],
      );
    },
  );

  test("Given a job's runs 2, 10 and 1, as GitHub tells them, "
      'when they are read by job, '
      'then they stand as 1, 2 and 10.', () {
    final job = checkJobsOf(
      _checks([
        _ended('Unit (2)', number: 7, took: 2),
        _ended('Unit (10)', number: 9, took: 2),
        _ended('Unit (1)', number: 8, took: 2),
      ]),
    ).single;

    expect(_names(job.runs), ['Unit (1)', 'Unit (2)', 'Unit (10)']);
  });

  test('Given two jobs that ended, Format made before Analyze, '
      'when Format is asked again, comes under a number after Analyze, and ends, '
      'then it stands after it, as it was made last.', () {
    final jobs = checkJobsOf(
      _checks([
        _ended('Format', number: 90, took: 1),
        _ended('Analyze', number: 60, took: 2),
      ]),
    );

    expect([for (final job in jobs) job.name], ['Analyze', 'Format']);
  });

  group('Given a job of eight runs, one failed, six going and one waiting,', () {
    late CheckJob job;

    setUp(
      () => job = CheckJob('Unit', [
        _runs('Unit (1)', 3),
        _runs('Unit (2)', 9),
        _ended('Unit (3)', state: ReviewChecksState.failed, took: 2),
        _runs('Unit (4)', 5),
        _waits('Unit (5)'),
        _runs('Unit (6)', 4),
        _runs('Unit (7)', 7),
        _runs('Unit (8)', 1),
      ]),
    );

    test('when it says what failed and goes, '
        'then it has the failure and the four that go the longest.', () {
      final told = job.told;

      expect(_names(told.failed), ['Unit (3)']);
      expect(_names(told.going), [
        'Unit (2)',
        'Unit (7)',
        'Unit (4)',
        'Unit (6)',
      ]);
    });

    test(
      'when all its runs are listed, '
      'then the failure comes first, those that go next, the longest first, and the one that waits last.',
      () {
        final listed = job.listed;

        expect(_names(listed), [
          'Unit (3)',
          'Unit (2)',
          'Unit (7)',
          'Unit (4)',
          'Unit (6)',
          'Unit (1)',
          'Unit (8)',
          'Unit (5)',
        ]);
      },
    );
  });

  test('Given a job of five that go and one that passed, '
      'when it says what goes, '
      'then all five are said, the longest first.', () {
    final told = CheckJob('Unit', [
      for (var at = 1; at <= 5; at++) _runs('Unit ($at)', at),
      _ended('Unit (6)', took: 2),
    ]).told;

    expect(_names(told.going), [
      'Unit (5)',
      'Unit (4)',
      'Unit (3)',
      'Unit (2)',
      'Unit (1)',
    ]);
  });

  test(
    'Given a job that ended, one skipped, two of one time and one slower, '
    'when all its runs are listed, '
    "then the slowest comes first, the two by their names, and the skipped one last.",
    () {
      final listed = CheckJob('Unit', [
        _ended('Unit (1)', state: ReviewChecksState.skipped, took: 0),
        _ended('Unit (2)', took: 3),
        _ended('Unit (3)', took: 6),
        _ended('Unit (4)', took: 3),
      ]).listed;

      expect(_names(listed), ['Unit (3)', 'Unit (2)', 'Unit (4)', 'Unit (1)']);
    },
  );

  group(
    'Given a job whose ended runs took 6, 8 and 20 min, one skipped and one cancelled among them,',
    () {
      List<ReviewChecksRow> ended() => [
        _ended('Unit (1)', took: 6),
        _ended('Unit (2)', took: 20),
        _ended('Unit (3)', took: 8),
        _ended('Unit (4)', state: ReviewChecksState.skipped, took: 0),
        _ended('Unit (5)', state: ReviewChecksState.cancelled, took: 1),
      ];

      test('when one of it has run for 5 min, '
          'then about 3 min are left, by the middle of the three.', () {
        final left = checksLeftAt(
          checkJobsOf(_checks([...ended(), _runs('Unit (6)', 5)])),
          _now,
        );

        expect(left, const Duration(minutes: 3));
      });

      test('when one more waits for a machine, '
          'then about 8 min are left, all of what one takes.', () {
        final left = checksLeftAt(
          checkJobsOf(
            _checks([...ended(), _runs('Unit (6)', 5), _waits('Unit (7)')]),
          ),
          _now,
        );

        expect(left, const Duration(minutes: 8));
      });

      test('when one of it has run for 9 min, longer than the others, '
          'then none is left.', () {
        final left = checksLeftAt(
          checkJobsOf(_checks([...ended(), _runs('Unit (6)', 9)])),
          _now,
        );

        expect(left, Duration.zero);
      });

      test('when a check alone runs too, with no other to go by, '
          'then how long is left is not known.', () {
        final left = checksLeftAt(
          checkJobsOf(
            _checks([...ended(), _runs('Unit (6)', 5), _runs('Preview', 4)]),
          ),
          _now,
        );

        expect(left, isNull);
      });
    },
  );

  test(
    'Given two checks that began 30 and 12 min ago and ended 20 and 4 min ago, '
    'when how long they took is read, '
    'then it goes from the first start to the last end.',
    () {
      final span = checksSpanOf(
        _checks([
          _ended('Analyze', took: 10),
          _ended('Format', began: 12, took: 8),
        ]),
      );

      expect(span, (began: _ago(30), ended: _ago(4)));
    },
  );
}
