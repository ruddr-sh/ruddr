import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/kernel_programs.dart';
import '../team/support/team_support.dart' show sends;
import '../transcripts/support/fixtures.dart';
import 'support/fake_terminals.dart';

/// The app's calls for a message's images (S72), made by a script on
/// ruddr_client against the server given first, then the call named
/// second, with its arguments after:
///
/// - `launch <folder>`: a Claude chat there, printing its chat and agent;
/// - `launch-with-image <folder>`: the same, its first message a PNG alone;
/// - `send <chat>`: "Look" with a PNG of 20 MB, the most an image may
///   hold, printing whether it waits;
/// - `read <chat> <id>`: the image's bytes, printing their length and
///   whether they are the PNG's.
///
/// A refusal prints `<kind>: <message>`, and Serverpod's own of a call with
/// no token `unauthenticated`.
const imageCalls = r'''
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

/// A PNG of 20 MB: its first bytes, then zeros.
final png = Uint8List(20 * 1024 * 1024)
  ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

Future<void> main(List<String> args) async {
  // The app's calls carry its token (S269); another process's, none.
  final client = Client(args[0])
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  try {
    switch (args[1]) {
      case 'launch' || 'launch-with-image':
        final agent = await client.agents.launch(
          LaunchRequest(
            kind: AgentKind.claude,
            cwd: args[2],
            images: args[1] == 'launch'
                ? null
                : [ChatImage(name: 'first.png', bytes: ByteData.sublistView(png))],
          ),
        );
        print(jsonEncode({'chat': agent.chatId, 'agent': agent.id}));
      case 'send':
        print(
          await client.agents.sendToChat(
            int.parse(args[2]),
            'Look',
            images: [ChatImage(name: 'shot.png', bytes: ByteData.sublistView(png))],
          ),
        );
      case 'read':
        final bytes = await client.chat.image(int.parse(args[2]), args[3]);
        final read = bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
        var same = read.length == png.length;
        for (var i = 0; same && i < read.length; i++) {
          same = read[i] == png[i];
        }
        print('${read.length} ${same ? 'the PNG' : 'other bytes'}');
    }
  } on AgentException catch (error) {
    print('${error.kind.name}: ${error.message}');
  } on ServerpodClientUnauthorized {
    // Serverpod's own refusal of a call with no token (S446).
    print('unauthenticated');
  } finally {
    client.close();
  }
}
''';

/// A message's images go through the server the service runs, the
/// compiled one (S72): the app sends a PNG of 20 MB, the most an image may
/// hold, through the request's size limit, and reads it back by its id;
/// an agent's process can't launch a chat whose first message is an image
/// (§20, Only the app speaks for you).
void main() {
  group(
    'Given the compiled server on the port it bound, and a Claude chat the app launched there, ready,',
    () {
      late FakeHcCore core;
      late StartedServer server;
      late String client;
      late String program;
      late String folder;
      late int chat;
      late String agent;

      /// The script's line for [args], run as the app, with its token, or,
      /// with [environment], as that process, which carries none.
      Future<String> call(
        List<String> args, {
        Map<String, String>? environment,
      }) async {
        final result = await Process.run(
          Platform.resolvedExecutable,
          [
            '--packages=$client/.dart_tool/package_config.json',
            program,
            'http://127.0.0.1:${server.port}/',
            ...args,
          ],
          environment: environment ?? {'APP_TOKEN': await server.appToken},
          includeParentEnvironment: false,
          stdoutEncoding: utf8,
        );
        if (result.exitCode != 0) {
          throw StateError('The call failed: ${result.stderr}');
        }
        return (result.stdout as String).trim();
      }

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'idle');
        server = await StartedServer.start(
          environment: {'HC_SOCKET': core.socketPath},
          agents: {'claude'},
        );
        addTearDown(server.stop);
        await until(() => core.connections > 0);
        client = '${Directory.current.parent.path}/ruddr_client';
        folder = (await scratchFolder()).path;
        final script = '$folder/image_calls.dart';
        await File(script).writeAsString(imageCalls);
        // Compiled once, not again at each call, as owner_calls is (S447).
        program = await kernelProgram(
          script,
          packages: '$client/.dart_tool/package_config.json',
          folder: folder,
        );
        final launched = jsonDecode(await call(['launch', folder])) as Map;
        chat = launched['chat'] as int;
        agent = launched['agent'] as String;
      });

      group(
        'when the app sends the chat "Look" with a PNG of 20 MB, then reads back the image its agent was typed the path of,',
        () {
          late String sent;
          late String read;

          setUpAll(() async {
            sent = await call(['send', '$chat']);
            final typed =
                sends(
                      core,
                    ).lastWhere((send) => send.$1 == agent).$2!
                    as String;
            read = await call(['read', '$chat', typed.split('/').last]);
          });

          test('then the send goes in at once.', () {
            expect(sent, 'false');
          });

          test('then the bytes read back are the PNG\'s.', () {
            expect(read, '${20 * 1024 * 1024} the PNG');
          });
        },
      );

      group(
        'when an agent\'s process launches a Claude chat there whose first message is a PNG alone,',
        () {
          late String answer;

          setUpAll(() async {
            answer = await call(
              ['launch-with-image', folder],
              environment: {'RUDDR_AGENT': '1'},
            );
          });

          test(
            'then it is refused as unauthenticated, as a call with no token, the agents\' calls being yours alone (S446).',
            () {
              expect(answer, 'unauthenticated');
            },
          );
        },
      );
    },
  );
}
