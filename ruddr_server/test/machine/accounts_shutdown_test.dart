import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../server_start_test.dart' show StartedServer;
import 'support/fake_accounts.dart';

/// The server's shutdown ends its account reads (S145): the folder they
/// ran in goes with it.
void main() {
  group(
    'Given a server whose Claude and Codex are their stand-ins, Claude\'s week 35% used and Codex\'s 25% with 2 resets left,',
    () {
      late FakeAccounts accounts;
      late StartedServer server;
      var stopped = false;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
        await accounts.claudeHolds({
          'seven_day': claudeWindow(
            used: 35,
            resetsAt: DateTime.utc(2026, 11, 25),
          ),
        });
        await accounts.codexHolds(
          rateLimits: {
            'primary': codexWindow(
              used: 25,
              minutes: 10080,
              resetsAt: DateTime.utc(2026, 11, 25),
            ),
          },
          resetsLeft: 2,
        );
        server = await StartedServer.start(
          environment: {
            'RUDDR_CLAUDE': await accounts.claudeProgram(),
            'RUDDR_CODEX': await accounts.codexProgram(),
          },
        );
        addTearDown(() async {
          if (!stopped) await server.stop();
        });
      });

      group('when Providers opens through the app, and the server stops,', () {
        late String ranIn;
        late bool leftAfterStop;

        setUpAll(() async {
          final client = Client('http://127.0.0.1:${server.port}/');
          try {
            await client.machine.readProviders();
          } finally {
            client.close();
          }
          ranIn = await accounts.codexFolder();
          addTearDown(() async {
            if (Directory(ranIn).existsSync()) {
              await Directory(ranIn).delete(recursive: true);
            }
          });
          stopped = true;
          await server.stop();
          leftAfterStop = Directory(ranIn).existsSync();
        });

        test('then the folder Codex\'s account was read in is gone.', () {
          expect(leftAfterStop, isFalse);
        });
      });
    },
  );
}
