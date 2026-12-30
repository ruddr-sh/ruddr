import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/live_terminal.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/scratch_terminals.dart';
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
/// output, colours kept, as they come; at its view's size; its viewer let
/// go as the view closes, the terminal running on; and its end ending it.
void main() {
  late ScratchTerminals terminals;
  late HcGateway gateway;
  late TerminalSizes sizes;

  setUpAll(() async {
    terminals = await ScratchTerminals.start();
    addTearDown(terminals.stop);
    gateway = terminals.gateway;
    sizes = TerminalSizes(gateway);
  });

  group(
    'Given a terminal of 200 × 120 whose program printed "ready" in green and prints each line it\'s sent in red,',
    () {
      late String address;

      setUpAll(() async {
        address = await terminals.run(
          echoInRed,
          ready: 'ready',
        );
      });

      group(
        'when the app watches it in a view of 200 × 120, drawing what it gets, and the program is sent "hello",',
        () {
          late TerminalWatch watch;
          late (int, int) after;

          setUpAll(() async {
            watch = TerminalWatch.sized(
              (view) =>
                  watchTerminal(gateway, address, view: view, sizes: sizes),
            )..size(200, 120);
            addTearDown(watch.close);
            await watch.untilOutputHas('ready');
            watch.draw();
            await gateway.send(address, 'hello');
            await watch.untilOutputHas('\x1b[31mhello');
            watch.draw();
            after = await terminals.sizeOf(address);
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
            'then the terminal is still 200 × 120, never the 80 × 24 the watch attached with.',
            () {
              expect(after, (200, 120));
            },
          );
        },
      );
    },
  );

  group(
    'Given a terminal of 200 × 120 whose program printed "ready" in green and prints each line it\'s sent in red, watched by the app in a view of its size,',
    () {
      late String address;
      late TerminalWatch watch;

      setUpAll(() async {
        address = await terminals.run(
          echoInRed,
          ready: 'ready',
        );
        watch = TerminalWatch.sized(
          (view) => watchTerminal(gateway, address, view: view, sizes: sizes),
        )..size(200, 120);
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
            screen = await terminals.screenShows(address, 'after');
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
    'Given a terminal of 200 × 120 whose program printed "ready" in green and ends with code 3 once it\'s sent "bye", watched by the app in a view of its size,',
    () {
      late String address;
      late TerminalWatch watch;

      setUpAll(() async {
        address = await terminals.run(
          echoInRed,
          ready: 'ready',
        );
        watch = TerminalWatch.sized(
          (view) => watchTerminal(gateway, address, view: view, sizes: sizes),
        )..size(200, 120);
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
