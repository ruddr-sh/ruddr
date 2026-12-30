@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/cli_harness.dart';

/// Every call to the server takes a token (S446; SPEC §15): an agent's
/// `ruddr` sends its RUDDR_TOKEN as each call's bearer, beside the token
/// its call passes, and a command of the owner's too, typed in their own
/// terminal with no RUDDR_TOKEN, sends the key that this machine's server
/// keeps for the account it runs in (S956), or none where there's none. All
/// data is synthetic.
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
        replies: ['0 apps unpaired.'],
        token: null,
        bearers: true,
      );

      expect(result['bearers'], [null]);
    },
  );

  group(
    'Given Ruddr installed on this machine, whose server wrote the key "here-1" as it started (S956),',
    () {
      late String data;

      setUp(() async {
        data = (await Directory.systemTemp.createTemp('data.')).path;
        addTearDown(() => Directory(data).delete(recursive: true));
        final key = File('$data/ruddr/here.key');
        await key.create(recursive: true);
        await key.writeAsString('here-1\n');
      });

      test(
        'when the owner resets the pairing in their own terminal, '
        'then its call carries "here-1" as its bearer.',
        () async {
          final result = await cli.run(
            ['pairing', 'reset'],
            replies: ['0 apps unpaired.'],
            token: null,
            dataHome: data,
            bearers: true,
          );

          expect(result['bearers'], ['Bearer here-1']);
        },
      );

      test(
        'when an agent reads the answers reported, '
        'then its call carries "here-1" as its bearer.',
        () async {
          final result = await cli.run(
            ['feedback', 'ls'],
            replies: [''],
            dataHome: data,
            bearers: true,
          );

          expect(result['bearers'], ['Bearer here-1']);
        },
      );

      test(
        'when an agent lists its team, '
        'then its call carries its own token as its bearer.',
        () async {
          final result = await cli.run(
            ['agent', 'ls'],
            replies: [<Object?>[]],
            dataHome: data,
            bearers: true,
          );

          expect(result['bearers'], ['Bearer test-token']);
        },
      );
    },
  );
}
