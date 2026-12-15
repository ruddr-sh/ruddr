import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../server_start_test.dart' show StartedServer;

/// The server's shutdown ends its account reads (S145): the folder they
/// ran in goes with it.
void main() {
  group(
    'Given a server whose Claude and Codex are their recorded kits\' players, logged in,',
    () {
      late String notes;
      late StartedServer server;
      var stopped = false;

      setUpAll(() async {
        final folder = await Directory.systemTemp.createTemp('players.');
        addTearDown(() => folder.delete(recursive: true));
        notes = '${folder.path}/codex-ran.json';
        server = await StartedServer.start(
          environment: {
            'RUDDR_CLAUDE': await Player(
              Kit.named('claude'),
            ).script(folder.path, 'claude', 'usage/logged_in.jsonl'),
            'RUDDR_CODEX':
                await Player(
                  Kit.named('codex'),
                ).script(
                  folder.path,
                  'codex',
                  'usage/logged_in.jsonl',
                  notes: notes,
                ),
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
          final client = Client('http://127.0.0.1:${server.port}/')
            ..authKeyProvider = PairedKey(await server.appToken);
          try {
            await client.machine.readProviders();
          } finally {
            client.close();
          }
          ranIn =
              (jsonDecode(await File(notes).readAsString()) as Map)['folder']
                  as String;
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
