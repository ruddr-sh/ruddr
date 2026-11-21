@Timeout(Duration(minutes: 2))
library;

import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/live_terminal.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/terminal_watch.dart';

/// A program that prints "ready" in green, then each line it's sent in
/// red, and ends with code 3 once it's sent "bye".
const echoInRed =
    r'''printf '\033[32mready\033[0m\n'; '''
    r'''while read -r line; do '''
    r'''[ "$line" = bye ] && exit 3; '''
    r'''printf '\033[31m%s\033[0m\n' "$line"; '''
    r'''done''';

/// An agent's live terminal, watched (S142; shell.md, The agent's live
/// terminal), on a real hc core of the test's own: its size and its raw
/// output, colours kept, as they come; never resized; its viewer let go
/// as the view closes, the terminal running on; and its end ending it.
void main() {
  late ScratchCore core;
  late HcGateway gateway;

  setUpAll(() async {
    core = await ScratchCore.start();
    addTearDown(core.stop);
    gateway = HcGateway(socketPath: core.socketPath);
    addTearDown(gateway.stop);
    gateway.start();
    await gateway.firstTry;
  });

  /// The screen of the terminal at [address] once it shows [text], waited
  /// for up to 10 s.
  Future<String> screenShows(String address, String text) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (true) {
      final screen = (await gateway.read(address, lines: 0)).text;
      if (screen.contains(text)) return screen;
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('waited for "$text" on $address');
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  /// A terminal on the core running [script] in `sh`, at hc's size for a
  /// program started with no viewer, 200 × 120, once its screen shows
  /// [ready]. Returns its address.
  Future<String> terminalOf(
    String script, {
    required String ready,
  }) async {
    final record = await gateway.call('terminal.run', {
      'argv': ['sh', '-c', script],
      'cwd': core.home,
      'no_parent': true,
    });
    final address = (record! as Map)['address'] as String;
    await screenShows(address, ready);
    return address;
  }

  /// The terminal at [address]'s size, as hc has it.
  Future<(int, int)> sizeOf(String address) async {
    final record = await core.hc(['get', address, '--json']);
    return (record['cols']! as int, record['rows']! as int);
  }

  group(
    'Given a terminal of 200 × 120 whose program printed "ready" in green and prints each line it\'s sent in red,',
    () {
      late String address;

      setUpAll(() async {
        address = await terminalOf(
          echoInRed,
          ready: 'ready',
        );
      });

      group(
        'when the app watches it, drawing what it gets, and the program is sent "hello",',
        () {
          late TerminalWatch watch;
          late (int, int) after;

          setUpAll(() async {
            watch = TerminalWatch(
              (drawn) => watchTerminal(gateway, address, drawn: drawn),
            );
            addTearDown(watch.close);
            await watch.untilOutputHas('ready');
            watch.draw();
            await gateway.send(address, 'hello');
            await watch.untilOutputHas('\x1b[31mhello');
            watch.draw();
            after = await sizeOf(address);
          });

          test('then its first event is its size, 200 × 120.', () {
            expect(
              [
                watch.events.first.kind,
                watch.events.first.cols,
                watch.events.first.rows,
              ],
              [TerminalEventKind.size, 200, 120],
            );
          });

          test(
            'then its first output paints its screen whole, "ready" in green.',
            () {
              final paint = String.fromCharCodes(watch.bytes.first);

              expect(
                [paint.codeUnitAt(0), paint],
                [0x18, matches(RegExp(r'\x1b\[(32|38;5;2)mready'))],
              );
            },
          );

          test(
            'then "hello" comes after it in red, as the program printed it.',
            () {
              expect(watch.text, contains('\x1b[31mhello\x1b[0m'));
            },
          );

          test(
            'then the terminal is still 200 × 120, never the 80 × 24 the watch attached with: watching it never resized it.',
            () {
              expect(after, (200, 120));
            },
          );
        },
      );
    },
  );

  group(
    'Given a terminal of 200 × 120 whose program printed "ready" in green and prints each line it\'s sent in red, watched by the app,',
    () {
      late String address;
      late TerminalWatch watch;

      setUpAll(() async {
        address = await terminalOf(
          echoInRed,
          ready: 'ready',
        );
        watch = TerminalWatch(
          (drawn) => watchTerminal(gateway, address, drawn: drawn),
        );
        addTearDown(watch.close);
        await watch.untilOutputHas('ready');
      });

      group(
        'when the app closes its view, then the program is sent "after",',
        () {
          late int seen;
          late String screen;

          setUpAll(() async {
            await untilDone(watch.close(), 'hc to let the viewer go');
            seen = watch.events.length;
            await gateway.send(address, 'after');
            screen = await screenShows(address, 'after');
          });

          test('then the view gets nothing after it closed.', () {
            expect(watch.events, hasLength(seen));
          });

          test(
            'then the terminal runs on: its program printed "after" for no viewer.',
            () {
              expect(screen, contains('after'));
            },
          );
        },
      );
    },
  );

  group(
    'Given a terminal of 200 × 120 whose program printed "ready" in green and ends with code 3 once it\'s sent "bye", watched by the app,',
    () {
      late String address;
      late TerminalWatch watch;

      setUpAll(() async {
        address = await terminalOf(
          echoInRed,
          ready: 'ready',
        );
        watch = TerminalWatch(
          (drawn) => watchTerminal(gateway, address, drawn: drawn),
        );
        addTearDown(watch.close);
        await watch.untilOutputHas('ready');
      });

      group('when the program is sent "bye",', () {
        late Object? error;

        setUpAll(() async {
          await gateway.send(address, 'bye');
          error = await untilDone(watch.ended, 'the stream to end');
        });

        test(
          'then the stream\'s last event is its end: exited, with code 3.',
          () {
            final last = watch.events.last;

            expect(
              [last.kind, last.reason, last.exitCode],
              [TerminalEventKind.ended, 'exited', 3],
            );
          },
        );

        test('then the stream ends with no error.', () {
          expect(error, isNull);
        });
      });
    },
  );
}
