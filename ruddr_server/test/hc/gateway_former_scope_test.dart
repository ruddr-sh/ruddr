import 'package:ruddr_server/src/hc/gateway.dart';
import 'package:ruddr_server/src/hc/mirror.dart';
import 'package:test/test.dart';

import 'support/fake_core.dart';
import 'support/waits.dart';

void main() {
  group(
    'Given a core holding t1 and a finished t2 the server launched before the rename, labelled app=command, and t3 labelled app=ruddr,',
    () {
      late FakeHcCore core;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        core
          ..seq = 5
          ..terminals = [
            terminalRecord(
              't1',
              labels: {'app': 'command', 'command.chat': '1'},
            ),
            terminalRecord(
              't2',
              labels: {'app': 'command', 'command.chat': '2'},
              state: 'finished',
            ),
            terminalRecord('t3', labels: {'app': 'ruddr', 'ruddr.chat': '3'}),
          ];
        // hc's terminal.label: the labels it sets, the others as they were.
        core.onCall = (method, params) {
          final record = core.terminals.firstWhere(
            (terminal) => terminal['address'] == params['terminal'],
          );
          record['labels'] = {
            ...(record['labels'] as Map).cast<String, String>(),
            ...(params['labels'] as Map).cast<String, String>(),
          };
          return record;
        };
      });

      group('when the gateway connects,', () {
        late HcGateway gateway;

        setUpAll(() async {
          gateway = HcGateway(socketPath: core.socketPath);
          final resync = next<HcResync>(gateway);
          gateway.start();
          await resync;
        });

        tearDownAll(() => gateway.stop());

        test(
          'then before it subscribed it labelled t1 and t2 app=ruddr, and no other label.',
          () {
            expect(
              [
                for (final (method, params) in core.calls)
                  if (method == 'terminal.label')
                    [params['terminal'], params['labels']]
                  else
                    method,
              ],
              [
                'terminal.list',
                [
                  't1',
                  {'app': 'ruddr'},
                ],
                [
                  't2',
                  {'app': 'ruddr'},
                ],
                'events.subscribe',
              ],
            );
          },
        );

        test(
          'then it listed the terminals labelled app=command, finished ones too.',
          () {
            final (method, params) = core.calls.first;
            expect(
              [method, params],
              [
                'terminal.list',
                {
                  'all': true,
                  'labels': {'app': 'command'},
                },
              ],
            );
          },
        );

        test(
          'then its mirror holds all three, each with the chat it had.',
          () {
            expect(
              {
                for (final terminal in gateway.terminals.values)
                  terminal.address: terminal.labels['ruddr.chat'],
              },
              {'t1': '1', 't2': '2', 't3': '3'},
            );
          },
        );
      });
    },
  );

  group(
    'Given a core where t1, launched before the rename, was removed after the list,',
    () {
      late FakeHcCore core;

      setUpAll(() async {
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        core
          ..seq = 5
          ..terminals = [
            terminalRecord('t1', labels: {'app': 'command'}),
            terminalRecord('t2', labels: {'app': 'ruddr'}),
          ];
        core.onCall = (method, params) =>
            throw FakeHcError('not_found', 'no ${params['terminal']}');
      });

      test('when the gateway connects, '
          'then it subscribes all the same.', () async {
        final gateway = HcGateway(socketPath: core.socketPath);
        addTearDown(gateway.stop);
        final resync = next<HcResync>(gateway);

        gateway.start();

        expect((await resync).terminals.keys, ['t2']);
      });
    },
  );
}
