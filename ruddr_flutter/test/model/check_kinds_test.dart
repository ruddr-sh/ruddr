import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/check_kinds.dart';

// A PR's checks by their names (A750; design page 149): a matrix's jobs are of one
// kind, by what's before the parentheses GitHub names each by. How they're listed by
// it is in check_jobs_test.dart.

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
}
