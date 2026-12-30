import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/check_end.dart';
import 'package:ruddr_server/src/github/pull_facts.dart';
import 'package:test/test.dart';

import 'support/pull_shapes.dart';

/// How GitHub ends a check reads one way for everyone (S897), in a pull
/// request's row and review as in a land: what each does with one cancelled, or
/// failed, is their own tests'.
void main() {
  test(
    'Given a check run ended in each way GitHub names, and one in a way it may name one day, '
    'when a pull request\'s checks are read, '
    'then those that failed, ran out of time or never started stand failed, the cancelled one cancelled, and each other as it ended.',
    () {
      final rows = checkRowsOf([
        for (final word in const [
          'success',
          'failure',
          'timed_out',
          'startup_failure',
          'cancelled',
          'skipped',
          'neutral',
          'action_required',
          'stale',
          'postponed',
        ])
          checkRunShape(word, conclusion: word),
      ], const []);

      expect(
        {for (final row in rows) row.name: row.state},
        {
          'success': ReviewChecksState.passed,
          'failure': ReviewChecksState.failed,
          'timed_out': ReviewChecksState.failed,
          'startup_failure': ReviewChecksState.failed,
          'cancelled': ReviewChecksState.cancelled,
          'skipped': ReviewChecksState.skipped,
          'neutral': ReviewChecksState.neutral,
          'action_required': ReviewChecksState.neutral,
          'stale': ReviewChecksState.neutral,
          'postponed': ReviewChecksState.neutral,
        },
      );
    },
  );

  test(
    'Given each way GitHub names an end, '
    'when a land asks what it says of a run and of a job, '
    'then a run goes on by a success, a skip or a neutral end alone, and a job is told of for each other but a stale one.',
    () {
      final ends = {
        for (final word in const [
          'success',
          'failure',
          'timed_out',
          'startup_failure',
          'cancelled',
          'skipped',
          'neutral',
          'action_required',
          'stale',
        ])
          word: CheckEnd.of(word)!,
      };

      expect(
        {
          for (final MapEntry(key: word, value: end) in ends.entries)
            word: (goesOn: end.failsNothing, toldOf: end.failsItsRun),
        },
        {
          'success': (goesOn: true, toldOf: false),
          'failure': (goesOn: false, toldOf: true),
          'timed_out': (goesOn: false, toldOf: true),
          'startup_failure': (goesOn: false, toldOf: true),
          'cancelled': (goesOn: false, toldOf: true),
          'skipped': (goesOn: true, toldOf: false),
          'neutral': (goesOn: true, toldOf: false),
          'action_required': (goesOn: false, toldOf: true),
          'stale': (goesOn: false, toldOf: false),
        },
      );
    },
  );
}
