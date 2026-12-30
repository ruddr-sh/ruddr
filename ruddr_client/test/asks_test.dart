import 'package:ruddr_client/asks.dart';
import 'package:test/test.dart';

/// What Ask an agent's box can come with for a check, by which the server
/// knows an ask left as it came (S900).
void main() {
  test(
    'Given the check "App tests (linux)" of PR #11, '
    'when what its box can come with is read, '
    'then it has the words for one that failed, one that was cancelled, one that still runs and one that ended (S897).',
    () {
      final asks = checkAsks('App tests (linux)', 11);

      expect(asks, [
        'App tests (linux) failed on #11: find why.',
        'App tests (linux) was cancelled on #11: find why.',
        'App tests (linux) still runs on #11: tell me how it ends.',
        'App tests (linux) on #11: read its log, then tell me what it says.',
      ]);
    },
  );
}
