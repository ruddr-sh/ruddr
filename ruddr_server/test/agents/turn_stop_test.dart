import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/server_gateway.dart';
import '../hc/support/waits.dart';
import 'support/fake_terminals.dart';

/// How the server stops an agent's turn with the key its agent takes
/// (S535; TurnStop.stopTurn): Esc through hc's interrupt, as before, and
/// any other key pressed by the server, what followed read as hc's
/// interrupt reads it.
void main() {
  late FakeHcCore core;
  late FakeTerminals terminals;
  late HcGateway gateway;

  setUp(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    terminals = FakeTerminals(core);
    gateway = serverGateway(core.socketPath)..start();
    addTearDown(gateway.stop);
    await until(() => gateway.connected, what: 'the gateway to reach hc');
  });

  /// Runs an agent's terminal on hc that says [state], at hc's count of
  /// its turns [turn], and waits for the mirror to hold it: its address
  /// (mechanics only).
  Future<String> agentAt(String state, {required int turn}) async {
    final address = (await gateway.run(
      argv: const ['agent'],
      labels: const {'app': 'ruddr'},
    )).address;
    terminals.status(address, state, turn: turn);
    await hcHolds(
      gateway,
      address: address,
      shows: (it) => it.turn == turn && it.status?.state == state,
    );
    return address;
  }

  /// Has hc do [then] to the terminal a press of Ctrl+C goes to, once it
  /// answered the press (mechanics only).
  void atCtrlC(void Function(String address) then) {
    terminals.onKeys = (address, keys) {
      if (keys.contains('ctrl+c')) {
        unawaited(Future<void>.delayed(Duration.zero, () => then(address)));
      }
    };
  }

  group('Given an agent at work, at its turn 3, which Ctrl+C stops,', () {
    late String address;

    setUp(() async {
      address = await agentAt('working', turn: 3);
      atCtrlC((it) => terminals.status(it, 'idle', turn: 4));
    });

    test('when the server stops its turn with Ctrl+C, '
        'then hc presses Ctrl+C and its turn reads stopped.', () async {
      final outcome = await gateway.stopTurn(address, key: 'ctrl+c');

      expect(
        [terminals.pressed, outcome],
        [
          ['$address ctrl+c'],
          'stopped',
        ],
      );
    });
  });

  group('Given an agent at work, at its turn 3, which Ctrl+C never stops,', () {
    late String address;

    setUp(() async {
      address = await agentAt('working', turn: 3);
    });

    test('when the server stops its turn with Ctrl+C, watching for a moment, '
        'then its turn reads still working.', () async {
      final outcome = await gateway.stopTurn(
        address,
        key: 'ctrl+c',
        within: const Duration(milliseconds: 300),
      );

      expect(outcome, 'still_working');
    });
  });

  group('Given an agent at work, at its turn 3, which ends at Ctrl+C,', () {
    late String address;

    setUp(() async {
      address = await agentAt('working', turn: 3);
      atCtrlC(terminals.exit);
    });

    test('when the server stops its turn with Ctrl+C, '
        'then its turn reads exited.', () async {
      final outcome = await gateway.stopTurn(address, key: 'ctrl+c');

      expect(outcome, 'exited');
    });
  });

  group(
    'Given an agent at work, at its turn 3, which hc\'s interrupt stops,',
    () {
      late String address;

      setUp(() async {
        address = await agentAt('working', turn: 3);
      });

      test('when the server stops its turn with Esc, '
          'then hc\'s interrupt presses it, and says what followed.', () async {
        final outcome = await gateway.stopTurn(address, key: 'esc');

        expect(
          [
            [
              for (final (method, params) in core.calls)
                if (method == 'terminal.interrupt') params['terminal'],
            ],
            terminals.pressed,
            outcome,
          ],
          [
            [address],
            isEmpty,
            'stopped',
          ],
        );
      });
    },
  );
}
