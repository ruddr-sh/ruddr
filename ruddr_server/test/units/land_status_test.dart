import 'package:ruddr_server/src/units/land_status.dart';
import 'package:test/test.dart';

/// What GitHub shows of a pull request this PC checked (S885).
void main() {
  test(
    'Given a check that passed 12410 tests, '
    'when GitHub is told of it, then its words count them, thousands apart.',
    () {
      expect(passedStatus(12410), '12,410 tests on the owner\'s machine');
    },
  );

  test(
    'Given a check that passed one test, '
    'when GitHub is told of it, then its words say one test.',
    () {
      expect(passedStatus(1), '1 test on the owner\'s machine');
    },
  );

  test(
    'Given a check that passed and whose tests write no report, '
    'when GitHub is told of it, then its words count none.',
    () {
      expect(passedStatus(null), 'Passed on the owner\'s machine');
    },
  );

  test(
    'Given a check that failed on two tests, '
    'when GitHub is told of it, then its words say how many failed.',
    () {
      expect(
        failedStatus(2, 'the app part\'s tests failed (exit 1)'),
        '2 failed',
      );
    },
  );

  test(
    'Given a check that failed on no test, in words longer than the 140 characters GitHub takes, '
    'when GitHub is told of it, then its words are those, cut to what GitHub takes.',
    () {
      final words = failedStatus(0, 'the ${'long ' * 40}part\'s check failed');

      expect(words, hasLength(140));
      expect(words, allOf(startsWith('The long long '), endsWith('…')));
    },
  );
}
