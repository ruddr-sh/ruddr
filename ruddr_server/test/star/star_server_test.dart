import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../github/support/fake_github.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;

/// The ask for a star over the wire (S642; stars.md): the compiled server
/// names the login its gh has, takes your star and the ask's end from your
/// app, and keeps your answer in its data folder. Its gh is a stand-in with
/// no token, so no star can reach GitHub.
void main() {
  /// The compiled server with a stand-in gh logged in as [login], or with
  /// no login for null, and your desktop's app on it (mechanics only).
  Future<(StartedServer, Client)> serverWith({required String? login}) async {
    final gh = await FakeGh.make(token: null, login: login);
    final server = await StartedServer.start(
      environment: {'RUDDR_GH': gh.path},
    );
    addTearDown(server.stop);
    final app = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(await server.appToken);
    addTearDown(app.close);
    return (server, app);
  }

  group(
    'Given the compiled server on its first day, its gh logged in as ana-dev,',
    () {
      late StartedServer server;
      late Client app;

      setUpAll(() async {
        (server, app) = await serverWith(login: 'ana-dev');
      });

      group('when your app watches the ask, then closes it,', () {
        late StarAsk first;
        late Object? kept;

        setUpAll(() async {
          first = await untilDone(
            app.star.watch().first,
            'the ask to be read',
          );
          await app.star.close();
          kept = jsonDecode(
            await File('${server.folder}/star.json').readAsString(),
          );
        });

        test('then it reads ana-dev, no ask and no star.', () {
          expect(
            (first.login, first.asks, first.starred),
            ('ana-dev', false, false),
          );
        });

        test('then the server\'s data folder keeps it closed.', () {
          expect(kept, containsPair('closed', true));
        });
      });
    },
  );

  test(
    'Given the compiled server, its gh with no login, '
    'when your app stars Ruddr, '
    'then it answers no login.',
    () async {
      final (_, app) = await serverWith(login: null);

      final outcome = await app.star.give();

      expect(outcome, StarOutcome.noLogin);
    },
  );
}
