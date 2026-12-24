import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart';

// A PR's checks as the server tells them (S698; A488): what moved of them
// goes into those told before, and each kind has its order.

ReviewChecksRow _check(
  String id, {
  String? name,
  ReviewChecksState state = ReviewChecksState.running,
  DateTime? startedAt,
  DateTime? endedAt,
  String? step,
}) => ReviewChecksRow(
  id: id,
  name: name ?? id,
  state: state,
  startedAt: startedAt,
  endedAt: endedAt,
  step: step,
);

void main() {
  group('Given the checks of commit c2, lint passed and tests running,', () {
    final lint = _check('lint', state: ReviewChecksState.passed);
    final tests = _check('tests');
    final checks = ReviewChecks(
      head: 'c2',
      checks: 2,
      runningChecks: 1,
      rows: [lint, tests],
    );

    test('when a move says tests failed, '
        'then it stands failed in its place, with the counts of the move.', () {
      final failed = _check('tests', state: ReviewChecksState.failed);

      final moved = checks.moved(
        ReviewChecksMove(
          head: 'c2',
          checks: 2,
          failedChecks: 1,
          failingCheck: 'tests',
          moved: [failed],
        ),
      );

      expect(
        moved,
        ReviewChecks(
          head: 'c2',
          checks: 2,
          failedChecks: 1,
          failingCheck: 'tests',
          rows: [lint, failed],
        ),
      );
    });

    test(
      'when a move says lint runs again under a new id, '
      'then the one before it is gone and the new one stands after tests.',
      () {
        final again = _check('lint again', name: 'lint');

        final moved = checks.moved(
          ReviewChecksMove(
            head: 'c2',
            checks: 2,
            runningChecks: 2,
            moved: [again],
            gone: const ['lint'],
          ),
        );

        expect(moved.rows, [tests, again]);
      },
    );

    test("when commit c1's move comes late, "
        'then they stand as they were.', () {
      final moved = checks.moved(
        const ReviewChecksMove(head: 'c1', checks: 0, gone: ['lint', 'tests']),
      );

      expect(moved, checks);
    });
  });

  group('Given checks told in no order,', () {
    final noon = DateTime.utc(2026, 11, 23, 12);
    DateTime after(int minutes) => noon.add(Duration(minutes: minutes));

    test('when those that failed are listed, '
        'then the first to end is first, and one with no end is last.', () {
      final checks = ReviewChecks(
        head: 'c2',
        checks: 3,
        failedChecks: 3,
        rows: [
          _check('never began', state: ReviewChecksState.failed),
          _check('later', state: ReviewChecksState.failed, endedAt: after(9)),
          _check('sooner', state: ReviewChecksState.failed, endedAt: after(2)),
        ],
      );

      final listed = checks.standing(ReviewChecksState.failed);

      expect(listed.map((row) => row.name), ['sooner', 'later', 'never began']);
    });

    test(
      'when those that run are listed, '
      'then the first to begin is first, and one waiting its turn is last.',
      () {
        final checks = ReviewChecks(
          head: 'c2',
          checks: 3,
          runningChecks: 3,
          rows: [
            _check('waiting'),
            _check('later', startedAt: after(5)),
            _check('sooner', startedAt: noon),
          ],
        );

        final listed = checks.standing(ReviewChecksState.running);

        expect(listed.map((row) => row.name), ['sooner', 'later', 'waiting']);
      },
    );

    test('when those that passed are listed, '
        'then they stand by their names.', () {
      final checks = ReviewChecks(
        head: 'c2',
        checks: 2,
        rows: [
          _check('Format', state: ReviewChecksState.passed, endedAt: noon),
          _check('Analyze', state: ReviewChecksState.passed, endedAt: after(9)),
        ],
      );

      final listed = checks.standing(ReviewChecksState.passed);

      expect(listed.map((row) => row.name), ['Analyze', 'Format']);
    });
  });
}
