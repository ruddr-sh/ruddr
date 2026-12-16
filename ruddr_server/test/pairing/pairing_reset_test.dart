import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/kernel_programs.dart';

/// `ruddr pairing reset`, yours, in your own terminal (S269; platform.md,
/// *Answering as you*): against the compiled server, it clears every
/// pairing, and the open claim is free again, so your app pairs again as
/// it connects.
void main() {
  final client = '${Directory.current.parent.path}/ruddr_client';
  late String cliProgram;

  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('ruddr-cli.');
    addTearDown(() => folder.delete(recursive: true));
    // The CLI, compiled once, not again at each reset (S486).
    cliProgram = await kernelProgram(
      '$client/bin/ruddr.dart',
      packages: '$client/.dart_tool/package_config.json',
      folder: folder.path,
    );
  });

  group('Given the compiled server with your desktop app paired,', () {
    late StartedServer server;
    late String token;

    /// What `pairing.code`, a call in your voice, answers with [key]:
    /// `ok`, or its refusal's kind.
    Future<String> codeWith(String? key) async {
      final app = Client('http://127.0.0.1:${server.port}/')
        ..authKeyProvider = PairedKey(key);
      try {
        await app.pairing.code();
        return 'ok';
      } on AgentException catch (error) {
        return error.kind.name;
      } finally {
        app.close();
      }
    }

    setUp(() async {
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      server = await StartedServer.start(
        environment: {'HC_SOCKET': core.socketPath},
      );
      addTearDown(server.stop);
      await until(() => core.connections > 0);
      token = await server.appToken;
    });

    Future<ProcessResult> resetPairing() => Process.run(
      Platform.resolvedExecutable,
      [
        '--packages=$client/.dart_tool/package_config.json',
        cliProgram,
        'pairing',
        'reset',
      ],
      environment: {'RUDDR_SERVER': 'http://127.0.0.1:${server.port}/'},
      includeParentEnvironment: false,
      stdoutEncoding: utf8,
    );

    group(
      'when you reset pairing in your own terminal, with no RUDDR_TOKEN,',
      () {
        late ProcessResult reset;
        late String refused;

        setUp(() async {
          reset = await resetPairing();
          refused = await codeWith(token);
        });

        test('then it prints that it unpaired your app, and exits 0.', () {
          expect(
            (reset.stdout, reset.exitCode),
            (
              'reset · 1 paired app unpaired: your app pairs again as it '
                  'connects, and your phone by Pair a phone\'s QR\n',
              0,
            ),
          );
        });

        test('then your app\'s token is refused in your voice.', () {
          expect(refused, 'unauthorized');
        });
      },
    );

    test(
      'when you reset pairing and your desktop app claims again with no code, '
      'then it answers in your voice.',
      () async {
        await resetPairing();
        final app = Client('http://127.0.0.1:${server.port}/');
        addTearDown(app.close);

        final again = await app.pairing.claim(DevicePlatform.windows, null);
        final answered = await codeWith(again);

        expect(answered, 'ok');
      },
    );
  });
}
