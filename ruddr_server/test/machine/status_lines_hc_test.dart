import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import 'support/status_lines.dart';

/// What the server knows of a terminal's status line goes with the
/// terminal (S268; StatusLines.follow): once hc removes it, or a snapshot,
/// after a time the server missed hc's own word, no longer lists it, so
/// Claude's terminals coming and going leave nothing behind.
void main() {
  /// Claude's line on claude-haiku-5-5, which names no effort.
  const line = {
    'model': {'id': 'claude-haiku-5-5', 'display_name': 'Haiku 5.5'},
  };

  /// A gateway on [core], as the server's, stopped after the test
  /// (mechanics only).
  HcGateway gatewayOn(FakeHcCore core) {
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    addTearDown(gateway.stop);
    return gateway;
  }

  group(
    'Given the status lines the server takes, following hc, which has Claude\'s terminals t7 and t8, each of which drew a line,',
    () {
      late FakeTerminals terminals;
      late HcGateway gateway;
      late StatusLineWorld world;

      setUp(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        terminals.records['t7'] = terminalRecord('t7');
        terminals.records['t8'] = terminalRecord('t8');
        core.terminals = terminals.records.values.toList();
        world = StatusLineWorld();
        gateway = gatewayOn(core);
        final following = world.lines.follow(gateway.changes);
        addTearDown(following.cancel);
        gateway.start();
        // Its snapshot, which holds both.
        await hcHolds(gateway, address: 't8');
        await world.take(line, at: 1000, terminal: 't7');
        await world.take(line, at: 1000, terminal: 't8');
      });

      test(
        'when hc removes t7, '
        'then the server knows t8\'s line alone.',
        () async {
          terminals.remove('t7');
          await until(() => !gateway.terminals.containsKey('t7'));

          expect(world.lines.known, {'t8'});
        },
      );
    },
  );

  group(
    'Given the status lines the server takes, which took a line from terminal t7, gone from hc while the server was away, and hc, which has t8 alone,',
    () {
      late HcGateway gateway;
      late StatusLineWorld world;

      setUp(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        core.terminals = [terminalRecord('t8')];
        world = StatusLineWorld();
        await world.take(line, at: 1000, terminal: 't7');
        gateway = gatewayOn(core);
      });

      test(
        'when the server follows hc and its snapshot comes, '
        'then the server knows nothing of t7.',
        () async {
          final following = world.lines.follow(gateway.changes);
          addTearDown(following.cancel);
          gateway.start();
          await hcHolds(gateway, address: 't8');

          expect(world.lines.known, isEmpty);
        },
      );
    },
  );

  group(
    'Given the status lines the server takes, following hc, which has Claude\'s terminal t7, whose line at 12% of its week waits for its agent\'s last answer to be read,',
    () {
      late FakeTerminals terminals;
      late HcGateway gateway;
      late StatusLineWorld world;
      late Completer<DateTime?> answered;
      late Future<List<List<Object>>> taken;

      setUp(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core);
        terminals.records['t7'] = terminalRecord('t7');
        core.terminals = terminals.records.values.toList();
        answered = Completer<DateTime?>();
        final asked = Completer<void>();
        world = StatusLineWorld(
          answeredAt: (_, _) {
            asked.complete();
            return answered.future;
          },
        );
        gateway = gatewayOn(core);
        final following = world.lines.follow(gateway.changes);
        addTearDown(following.cancel);
        gateway.start();
        await hcHolds(gateway, address: 't7');
        taken = world.take(
          const {
            'rate_limits': {
              'seven_day': {'used_percentage': 12, 'resets_at': 1795132800},
            },
          },
          at: 1000,
          terminal: 't7',
        );
        await untilDone(asked.future, 'its agent\'s last answer asked for');
      });

      test(
        'when hc removes t7, and that answer is then read, '
        'then the server labels nothing.',
        () async {
          terminals.remove('t7');
          await until(
            () => !gateway.terminals.containsKey('t7'),
            what: 't7 to go',
          );
          answered.complete(DateTime.fromMillisecondsSinceEpoch(990000));

          expect(await taken, isEmpty);
        },
      );
    },
  );
}
