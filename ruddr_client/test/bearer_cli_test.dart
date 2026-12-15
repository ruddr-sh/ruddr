@Timeout(Duration(minutes: 3))
library;

import 'package:test/test.dart';

import 'support/cli_harness.dart';

/// Every call to the server takes a token (S446; SPEC §15): an agent's
/// `ruddr` sends its RUDDR_TOKEN as each call's bearer, beside the token
/// its call passes, and a command of the owner's too, typed in their own
/// terminal with no RUDDR_TOKEN, sends none, which the server takes from
/// this machine alone. All data is synthetic.
void main() {
  late CliHarness cli;

  setUpAll(() async {
    cli = await CliHarness.build();
  });

  tearDownAll(() async {
    await cli.close();
  });

  test(
    'Given the agent token "test-token", when the agent lists its team, '
    'then its call carries the token as its bearer.',
    () async {
      final result = await cli.run(
        ['agent', 'ls'],
        replies: [<Object?>[]],
        bearers: true,
      );

      expect(result['bearers'], ['Bearer test-token']);
    },
  );

  test(
    'Given the agent token "test-token", when the agent runs savings, '
    'then its call carries the token as its bearer.',
    () async {
      final result = await cli.run(
        ['savings'],
        replies: ['2026-11-06 to 2026-11-12: where things stand never opened'],
        bearers: true,
      );

      expect(result['bearers'], ['Bearer test-token']);
    },
  );

  test(
    'Given no agent token, when the owner runs savings, '
    'then its call carries no bearer.',
    () async {
      final result = await cli.run(
        ['savings'],
        replies: ['2026-11-06 to 2026-11-12: where things stand never opened'],
        token: null,
        bearers: true,
      );

      expect(result['bearers'], [null]);
    },
  );

  test(
    'Given no agent token, when the owner resets the pairing, '
    'then its call carries no bearer.',
    () async {
      final result = await cli.run(
        ['pairing', 'reset'],
        replies: ['reset · 0 paired apps unpaired'],
        token: null,
        bearers: true,
      );

      expect(result['bearers'], [null]);
    },
  );
}
