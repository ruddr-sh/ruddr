import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/live_terminal.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import 'support/terminal_watch.dart';

/// A live terminal's output paced by what the app draws (S142): past its
/// window sent and not drawn, the watch takes no more, so hc holds it
/// back, its credit coming only for what was taken; and its view closed,
/// hc is told to let its viewer go.
void main() {
  late FakeHcCore core;
  late HcGateway gateway;
  late TerminalSizes sizes;

  setUp(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    gateway = HcGateway(socketPath: core.socketPath);
    addTearDown(gateway.stop);
    gateway.start();
    await gateway.firstTry;
    sizes = TerminalSizes(gateway);
  });

  /// hc's answer to `terminal.attach` of [address]: to a watch's on
  /// [channel], with [frames] after it, and to its view's sizer on the next
  /// one, with none; and to `terminal.get`, which a test calls to know the
  /// core read all the client sent before it.
  void answerAttach(String address, int channel, List<HcFrame> frames) =>
      core.onCall = (method, params) => switch (method) {
        'terminal.attach' when params['observe'] == false => {
          'channel': channel + 1,
          'terminal': terminalRecord(address),
          'resize_notifications': true,
        },
        'terminal.attach' => FakeHcReply({
          'channel': channel,
          'terminal': terminalRecord(address),
          'resize_notifications': true,
        }, after: frames),
        'terminal.get' => terminalRecord(address),
        _ => throw FakeHcError('unknown_method', method),
      };

  /// [count] bytes of [letter] as output on [channel].
  HcFrame output(int channel, String letter, int count) => HcFrame(
    channel,
    HcFrameKind.data,
    Uint8List.fromList(List.filled(count, letter.codeUnitAt(0))),
  );

  /// The credit the gateway's connection sent for [channel], once the core
  /// read everything it sent so far.
  Future<int?> creditOn(int channel) async {
    await gateway.call('terminal.get', {'terminal': 't1'});
    return core.subscribers.single.credits[channel];
  }

  group(
    'Given t1, whose viewer on channel 7 is sent its size, 200 × 120, and three outputs of 3,000 bytes, of "a", "b" and "c", and a window of 4,000 bytes,',
    () {
      setUp(() {
        answerAttach('t1', 7, [
          HcFrame(
            7,
            HcFrameKind.resize,
            (ByteData(4)
                  ..setUint16(0, 200, Endian.little)
                  ..setUint16(2, 120, Endian.little))
                .buffer
                .asUint8List(),
          ),
          output(7, 'a', 3000),
          output(7, 'b', 3000),
          output(7, 'c', 3000),
        ]);
      });

      group(
        'when the app watches it in a view of 200 × 120 and draws none of them,',
        () {
          late TerminalWatch watch;
          late int? credit;

          setUp(() async {
            watch = TerminalWatch.sized(
              (view) => watchTerminal(
                gateway,
                't1',
                view: view,
                sizes: sizes,
                window: 4000,
              ),
            )..size(200, 120);
            addTearDown(watch.close);
            await until(() => watch.outputs.length >= 2, what: 'two outputs');
            credit = await creditOn(7);
          });

          test(
            'then it gets its size and two of the outputs, "a" and "b": the third waits.',
            () {
              expect(
                [
                  for (final event in watch.events)
                    if (event.kind == TerminalEventKind.size)
                      'size ${event.cols} × ${event.rows}'
                    else
                      '${event.kind.name} ${event.bytes!.lengthInBytes}',
                ],
                ['size 200 × 120', 'output 3000', 'output 3000'],
              );
              expect(watch.text, '${'a' * 3000}${'b' * 3000}');
            },
          );

          test('then hc gets credit for those two\'s 6,000 bytes alone.', () {
            expect(credit, 6000);
          });
        },
      );

      group(
        'when the app watches it in a view of 200 × 120, draws none, then says it drew the two it got,',
        () {
          late TerminalWatch watch;
          late int? credit;

          setUp(() async {
            watch = TerminalWatch.sized(
              (view) => watchTerminal(
                gateway,
                't1',
                view: view,
                sizes: sizes,
                window: 4000,
              ),
            )..size(200, 120);
            addTearDown(watch.close);
            await until(() => watch.outputs.length >= 2, what: 'two outputs');
            watch.draw();
            await until(() => watch.outputs.length >= 3, what: 'the third');
            credit = await creditOn(7);
          });

          test('then the third comes after them, "c".', () {
            expect(watch.text, '${'a' * 3000}${'b' * 3000}${'c' * 3000}');
          });

          test('then hc gets credit for all 9,000 bytes.', () {
            expect(credit, 9000);
          });
        },
      );

      test(
        'when the app watches it in a view of 200 × 120 and closes that view, '
        'then hc is sent CLOSE on channel 7, and on 8, its sizer\'s: no viewer of it is left.',
        () async {
          final watch = TerminalWatch.sized(
            (view) => watchTerminal(
              gateway,
              't1',
              view: view,
              sizes: sizes,
              window: 4000,
            ),
          )..size(200, 120);
          await until(() => watch.outputs.isNotEmpty, what: 'an output');
          await untilDone(watch.close(), 'hc to let the viewer go');

          expect(core.subscribers.single.closes, [7, 8]);
        },
      );
    },
  );
}
