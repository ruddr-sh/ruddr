import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/team/tokens.dart' show tokenHashOf;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../transcripts/support/fixtures.dart';

/// No agent ever sees your app's token (S269; platform.md, *Answering as
/// you*): the compiled server, with a fake hc core, takes the calls your
/// app makes with it, and keeps nothing of it but its SHA-256: not in an
/// agent's launch line or environment, which go to hc, nor in any file of
/// its folder, its hooks, its agents' settings and its database included,
/// nor in what it prints.
void main() {
  group(
    'Given the compiled server with a fake hc core, and your app paired with it,',
    () {
      late FakeHcCore core;
      late StartedServer server;
      late String token;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'idle');
        // No Codex: the server never runs this machine's for its models,
        // which would write its journal in the scratch home.
        final noCodex = await Directory.systemTemp.createTemp('no-codex.');
        addTearDown(() => noCodex.delete(recursive: true));
        server = await StartedServer.start(
          environment: {
            'HC_SOCKET': core.socketPath,
            'RUDDR_CODEX': '${noCodex.path}/codex',
          },
          agents: {'claude'},
        );
        addTearDown(server.stop);
        await until(() => core.connections > 0);
        token = await server.appToken;
      });

      group(
        'when your app launches a Claude chat with the first task "Hi", and sends it "Look",',
        () {
          late List<String> filesHolding;
          late bool databaseHoldsHash;
          late String hcCalls;

          setUpAll(() async {
            final folder = (await scratchFolder()).path;
            final client = Client('http://127.0.0.1:${server.port}/')
              ..authKeyProvider = PairedKey(token);
            try {
              final agent = await client.agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: folder, task: 'Hi'),
              );
              await client.agents.sendToChat(agent.chatId, 'Look');
            } finally {
              client.close();
            }
            hcCalls = jsonEncode([
              for (final (method, params) in core.calls)
                {'method': method, 'params': params},
            ]);
            // Killed, so its folder is read as it stood while it ran, with
            // nothing writing in it: a file it writes whole goes by a passing
            // name first, gone between the listing and the read, and a
            // planned stop writes and clears files of its own.
            await server.kill();
            filesHolding = [];
            var hash = false;
            await for (final entity in Directory(
              server.folder,
            ).list(recursive: true, followLinks: false)) {
              if (entity is! File) continue;
              final text = latin1.decode(await entity.readAsBytes());
              if (text.contains(token)) filesHolding.add(entity.path);
              // The database, its journal beside it.
              if (entity.uri.pathSegments.last.startsWith('ruddr_dev.db') &&
                  text.contains(tokenHashOf(token))) {
                hash = true;
              }
            }
            databaseHoldsHash = hash;
          });

          test(
            'then no call the server made to hc, an agent\'s launch line and environment among them, holds the token.',
            () {
              expect(
                (hcCalls.contains('terminal.run'), hcCalls.contains(token)),
                (true, false),
              );
            },
          );

          test(
            'then no file of the server\'s folder holds the token, its hooks, its agents\' settings and its database among them.',
            () {
              expect(filesHolding, isEmpty);
            },
          );

          test('then its database holds the token\'s SHA-256.', () {
            expect(databaseHoldsHash, isTrue);
          });

          test('then what the server printed doesn\'t hold the token.', () {
            expect(server.output.contains(token), isFalse);
          });
        },
      );
    },
  );
}
