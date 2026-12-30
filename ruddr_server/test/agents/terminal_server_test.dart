import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart' show HcFrame, HcFrameKind;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/kernel_programs.dart';
import '../transcripts/support/fixtures.dart';
import 'support/fake_terminals.dart';

/// The app's watch of a chat's live terminal, made by a script on
/// ruddr_client against the server given first, then the call named
/// second, with its arguments after:
///
/// - `launch <folder>`: a Claude chat there, printing its chat;
/// - `watch <chat>`: its live terminal, a line for each event until the
///   stream ends, then `done`, telling the server it drew each output;
/// - `close <chat>`: its live terminal until its first output, then the
///   view closes, printing `closed`; the app stays until its input ends;
/// - `go <chat>`: its live terminal until its first output, then the app
///   goes, its connection with it, while it still watches: its watch is
///   never cancelled.
///
/// A refusal prints `<kind>: <message>`.
const terminalCalls = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';

String lineOf(TerminalEvent event) => switch (event.kind) {
  TerminalEventKind.size => 'size ${event.cols} × ${event.rows}',
  TerminalEventKind.output => 'output ${jsonEncode(utf8.decode(
    event.bytes!.buffer.asUint8List(
      event.bytes!.offsetInBytes,
      event.bytes!.lengthInBytes,
    ),
  ))}',
  TerminalEventKind.ended => 'ended ${event.reason} ${event.exitCode}',
  _ => 'unknown',
};

/// What a view of 200 × 120, open on a terminal, tells the server.
StreamController<TerminalView> opened() => StreamController()
  ..add(TerminalView(kind: TerminalViewKind.size, cols: 200, rows: 120));

Future<void> main(List<String> args) async {
  // The app's calls carry its token (S269).
  final client = Client(args[0])
    ..authKeyProvider = PairedKey(Platform.environment['APP_TOKEN']);
  try {
    switch (args[1]) {
      case 'launch':
        final agent = await client.agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: args[2]),
        );
        print(agent.chatId);
      case 'watch':
        final view = opened();
        var total = 0;
        await for (final event in client.agents.sizedTerminal(
          int.parse(args[2]),
          view.stream,
        )) {
          print(lineOf(event));
          if (event.bytes case final bytes?) {
            total += bytes.lengthInBytes;
            view.add(TerminalView(kind: TerminalViewKind.drawn, drawn: total));
          }
        }
        print('done');
      case 'close':
        final first = Completer<void>();
        final watching = client.agents
            .sizedTerminal(int.parse(args[2]), opened().stream)
            .listen((event) {
              if (event.kind == TerminalEventKind.output &&
                  !first.isCompleted) {
                first.complete();
              }
            });
        await first.future;
        await watching.cancel();
        print('closed');
        await stdin.drain<void>();
      case 'go':
        // The app goes with its watch still open: nothing cancels it first.
        client.agents
            .sizedTerminal(int.parse(args[2]), opened().stream)
            .listen((event) {
              if (event.kind == TerminalEventKind.output) exit(0);
            });
        await Completer<void>().future;
    }
  } on AgentException catch (error) {
    print('${error.kind.name}: ${error.message}');
  } finally {
    client.close();
  }
}
''';

/// A chat's live terminal through the server the service runs, the
/// compiled one (S142; shell.md, The agent's live terminal): its size, its
/// raw output, colours kept, and its end, as hc sends them; its viewer let
/// go as the app's view closes, and as the app goes.
void main() {
  group(
    'Given the compiled server on the port it bound, and a working Claude chat the app launched there,',
    () {
      late FakeHcCore core;
      late StartedServer server;
      late String client;
      late String program;
      late int chat;

      /// The script's run for [args], as the app, with its token.
      Future<Process> start(List<String> args) async => Process.start(
        Platform.resolvedExecutable,
        [
          '--packages=$client/.dart_tool/package_config.json',
          program,
          'http://127.0.0.1:${server.port}/',
          ...args,
        ],
        environment: {'APP_TOKEN': await server.appToken},
        includeParentEnvironment: false,
      );

      /// The script's lines for [args], once it ends.
      Future<List<String>> call(List<String> args) async {
        final process = await start(args);
        final lines = process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .toList();
        final errors = process.stderr.transform(utf8.decoder).join();
        if (await process.exitCode != 0) {
          throw StateError('The call failed: ${await errors}');
        }
        return lines;
      }

      /// [text] as output to the viewer, as hc sends it.
      HcFrame output(String text) => HcFrame(
        FakeTerminals.attachChannel,
        HcFrameKind.data,
        utf8.encode(text),
      );

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'working');
        server = await StartedServer.start(
          environment: {'HC_SOCKET': core.socketPath},
          agents: {'claude'},
        );
        addTearDown(server.stop);
        await until(() => core.connections > 0);
        client = '${Directory.current.parent.path}/ruddr_client';
        final folder = (await scratchFolder()).path;
        final script = '$folder/terminal_calls.dart';
        await File(script).writeAsString(terminalCalls);
        // Compiled once, not again at each call, as owner_calls is (S447).
        program = await kernelProgram(
          script,
          packages: '$client/.dart_tool/package_config.json',
          folder: folder,
        );
        chat = int.parse((await call(['launch', folder])).single);
      });

      test(
        'when its terminal shows "ready" in red, then its program ends with code 0, and the app watches it in a view of 200 × 120, '
        'then the app gets its size, 200 × 120, the output as hc sent it, colours kept, and its end, and the stream ends.',
        () async {
          core.afterReply['terminal.attach'] = [
            output('\x1b[31mready\x1b[0m'),
            HcFrame(
              FakeTerminals.attachChannel,
              HcFrameKind.close,
              Uint8List.fromList(
                utf8.encode(jsonEncode({'reason': 'exited', 'exit_code': 0})),
              ),
            ),
          ];

          final lines = await call(['watch', '$chat']);

          expect(lines, [
            'size 200 × 120',
            r'output "\u001b[31mready\u001b[0m"',
            'ended exited 0',
            'done',
          ]);
        },
      );

      test(
        'when its terminal shows "ready", and the app watches it in a view of 200 × 120, then closes that view, '
        'then hc is sent CLOSE on its viewer\'s channel and its sizer\'s: no viewer of it is left.',
        () async {
          core.afterReply['terminal.attach'] = [output('ready')];
          final closes = core.subscribers.single.closes;
          final before = closes.length;

          final process = await start(['close', '$chat']);
          process.stdout.drain<void>().ignore();
          process.stderr.drain<void>().ignore();
          addTearDown(() {
            process.kill();
            return process.exitCode;
          });
          await until(
            () => closes.length > before + 1,
            what: 'hc to be sent CLOSE twice',
          );

          expect(closes.sublist(before), [
            FakeTerminals.attachChannel,
            FakeTerminals.sizingChannel,
          ]);
        },
      );

      test(
        'when its terminal shows "ready", and the app watches it in a view of 200 × 120, then goes while it still watches, '
        'then hc is sent CLOSE on its viewer\'s channel and its sizer\'s: no viewer of it is left.',
        () async {
          core.afterReply['terminal.attach'] = [output('ready')];
          final closes = core.subscribers.single.closes;
          final before = closes.length;

          await call(['go', '$chat']);
          await until(
            () => closes.length > before + 1,
            what: 'hc to be sent CLOSE twice',
          );

          expect(closes.sublist(before), [
            FakeTerminals.attachChannel,
            FakeTerminals.sizingChannel,
          ]);
        },
      );
    },
  );
}
