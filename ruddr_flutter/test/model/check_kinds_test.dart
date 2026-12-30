import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/check_kinds.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart';

// A PR's checks by kind (A750; design page 149, *Many failed*): a matrix's jobs
// as one line, by what's before the parentheses GitHub names each by.

ReviewChecksRow _failed(String name) =>
    ReviewChecksRow(id: name, name: name, state: ReviewChecksState.failed);

void main() {
  test(
    'Given a check named by its kind, its station and its machine, '
    "when it's read, "
    'then its kind is what stands before the parentheses, and which of it, what they hold.',
    () {
      final read = checkNameOf('Integration tests (kestrel, ubuntu-latest)');

      expect(read, (
        kind: 'Integration tests',
        which: 'kestrel, ubuntu-latest',
      ));
    },
  );

  test('Given a check whose parentheses hold others, '
      "when it's read, "
      'then its kind ends where the outer ones begin.', () {
    final read = checkNameOf('Integration tests (station_server (tagged))');

    expect(read, (kind: 'Integration tests', which: 'station_server (tagged)'));
  });

  test('Given a check named in one word, '
      "when it's read, "
      'then its name whole is its kind.', () {
    final read = checkNameOf('Analyze');

    expect(read, (kind: 'Analyze', which: null));
  });

  test(
    'Given a kind of which one failed, another of which two of three did, '
    'when those that failed are read by kind, '
    'then the one with the most comes first, each knowing how many of it there are.',
    () {
      final checks = ReviewChecks(
        head: 'c2',
        checks: 4,
        failedChecks: 3,
        rows: [
          _failed('Analyze'),
          _failed('Tests (1 of 3)'),
          _failed('Tests (2 of 3)'),
          const ReviewChecksRow(
            id: 'Tests (3 of 3)',
            name: 'Tests (3 of 3)',
            state: ReviewChecksState.passed,
          ),
        ],
      );

      final kinds = checkKindsOf(checks, ReviewChecksState.failed);

      expect(
        [
          for (final kind in kinds)
            (kind.name, kind.count, kind.of, kind.alone),
        ],
        [('Tests', 2, 3, false), ('Analyze', 1, 1, true)],
      );
    },
  );

  test('Given a kind of which one failed and two passed, '
      'when those that failed are read by kind, '
      "then it's still that kind, one of its three.", () {
    final checks = ReviewChecks(
      head: 'c2',
      checks: 3,
      failedChecks: 1,
      rows: [
        _failed('Tests (1 of 3)'),
        for (final name in const ['Tests (2 of 3)', 'Tests (3 of 3)'])
          ReviewChecksRow(
            id: name,
            name: name,
            state: ReviewChecksState.passed,
          ),
      ],
    );

    final kind = checkKindsOf(checks, ReviewChecksState.failed).single;

    expect((kind.count, kind.of, kind.alone), (1, 3, false));
  });

  test('Given a kind of twelve stations, by their numbers, '
      "when it's read, "
      'then its checks go by how much each number is.', () {
    final checks = ReviewChecks(
      head: 'c2',
      checks: 4,
      failedChecks: 4,
      rows: [
        for (final n in const [1, 10, 12, 2])
          _failed('Tests (station $n, ubuntu-latest)'),
      ],
    );

    final kind = checkKindsOf(checks, ReviewChecksState.failed).single;

    expect(
      [for (final row in kind.rows) checkNameOf(row.name).which],
      [
        'station 1, ubuntu-latest',
        'station 2, ubuntu-latest',
        'station 10, ubuntu-latest',
        'station 12, ubuntu-latest',
      ],
    );
  });
}
