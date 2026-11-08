import 'package:ruddr_server/src/hc/mirror.dart';
import 'package:ruddr_server/src/hc/notification.dart';
import 'package:ruddr_server/src/hc/terminal.dart';
import 'package:test/test.dart';

import 'support/fake_core.dart' show terminalRecord;

/// A terminal's labels as the server launched and hooked it before the
/// rename to Ruddr, once the gateway labelled it into the scope.
const fromBeforeTheRename = {
  'app': 'ruddr',
  'command.agent': 'claude',
  'command.chat': '7',
  'command.session': 's-1',
  'command.transcript': '/work/s-1.jsonl',
  'command.s.s-1': '{"path":"/work/s-1.jsonl","source":"startup","at":1}',
};

void main() {
  group(
    'Given a terminal launched before the rename, with only command.* labels,',
    () {
      late HcTerminal terminal;

      setUpAll(() {
        terminal = HcTerminal.fromJson(
          terminalRecord('t1', labels: fromBeforeTheRename),
        );
      });

      test('when the server reads it, '
          'then each label reads under its ruddr.* name, with its value.', () {
        expect(terminal.labels, {
          'app': 'ruddr',
          'ruddr.agent': 'claude',
          'ruddr.chat': '7',
          'ruddr.session': 's-1',
          'ruddr.transcript': '/work/s-1.jsonl',
          'ruddr.s.s-1': '{"path":"/work/s-1.jsonl","source":"startup","at":1}',
        });
      });

      test('when the server reads it, '
          'then it knows hc holds each of them under its command.* name.', () {
        expect(
          {for (final key in terminal.labels.keys) key: heldAs(terminal, key)},
          {
            'app': 'app',
            'ruddr.agent': 'command.agent',
            'ruddr.chat': 'command.chat',
            'ruddr.session': 'command.session',
            'ruddr.transcript': 'command.transcript',
            'ruddr.s.s-1': 'command.s.s-1',
          },
        );
      });
    },
  );

  group(
    'Given a terminal from before the rename whose agent cleared into a session the new hook labelled,',
    () {
      late HcTerminal terminal;

      setUpAll(() {
        terminal = HcTerminal.fromJson(
          terminalRecord(
            't1',
            labels: {
              ...fromBeforeTheRename,
              'ruddr.session': 's-2',
              'ruddr.transcript': '/work/s-2.jsonl',
              'ruddr.s.s-2':
                  '{"path":"/work/s-2.jsonl","source":"clear","at":2}',
            },
          ),
        );
      });

      test('when the server reads it, '
          'then its session and transcript are the new hook\'s.', () {
        expect(
          (
            terminal.labels['ruddr.session'],
            terminal.labels['ruddr.transcript'],
          ),
          ('s-2', '/work/s-2.jsonl'),
        );
      });

      test(
        'when the server reads it, '
        'then it holds both sessions, the one from before and the new one.',
        () {
          expect(
            [
              for (final key in terminal.labels.keys)
                if (key.startsWith('ruddr.s.')) key,
            ],
            unorderedEquals(['ruddr.s.s-1', 'ruddr.s.s-2']),
          );
        },
      );

      test(
        'when the server reads it, '
        'then the labels the new hook wrote are held under their own names.',
        () {
          expect(
            [
              heldAs(terminal, 'ruddr.session'),
              heldAs(terminal, 'ruddr.transcript'),
              heldAs(terminal, 'ruddr.s.s-2'),
              heldAs(terminal, 'ruddr.s.s-1'),
            ],
            [
              'ruddr.session',
              'ruddr.transcript',
              'ruddr.s.s-2',
              'command.s.s-1',
            ],
          );
        },
      );
    },
  );

  test('Given a mirror holding a terminal from before the rename, '
      'when a labels event brings a hook\'s command.ack, '
      'then the mirror reads it as ruddr.ack, held under command.ack.', () {
    final mirror = HcMirror({'app': 'ruddr'});
    mirror.replace(3, [
      HcTerminal.fromJson(terminalRecord('t1', labels: fromBeforeTheRename)),
    ]);

    mirror.apply(
      HcEvent(
        seq: 4,
        type: 'labels',
        terminal: 't1',
        data: {
          'labels': {...fromBeforeTheRename, 'command.ack.a1': 'allow'},
        },
      ),
    );

    final terminal = mirror.terminals['t1']!;
    expect(
      (terminal.labels['ruddr.ack.a1'], heldAs(terminal, 'ruddr.ack.a1')),
      ('allow', 'command.ack.a1'),
    );
  });
}
