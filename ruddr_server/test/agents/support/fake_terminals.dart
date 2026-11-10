import 'dart:async';

import '../../hc/support/fake_core.dart';

/// Terminals on a [FakeHcCore]: `terminal.run`, `send`, `interrupt`, `kill`,
/// `rm`, `get`, `label`, `read` and `keys` act on them and push the events a
/// core would.
final class FakeTerminals {
  FakeTerminals(this.core) {
    core.onCall = _onCall;
  }

  final FakeHcCore core;
  final records = <String, Map<String, Object?>>{};
  var _next = 1;

  /// The error kind `terminal.send` answers with, such as `blocked`.
  String? refuseSend;

  /// The error kind `terminal.run` answers with, such as `spawn_failed`.
  String? refuseRun;

  /// The process the next `terminal.run` gives its terminal, once; else
  /// the record's own.
  int? nextPid;

  /// Runs after the created event and before `terminal.run` answers.
  void Function(String terminal)? onRun;

  /// Runs before `terminal.send` answers.
  void Function()? onSend;

  /// Runs before `terminal.send` answers, after [onSend], with what it
  /// typed; its answer waits for what this returns.
  FutureOr<void> Function(String terminal, String text)? answeringSend;

  /// Runs as `terminal.keys` presses its keys, before it answers, with
  /// them; its answer waits for what this returns.
  FutureOr<void> Function(String terminal, List<String> keys)? onKeys;

  /// Runs as `terminal.read` reads a screen, before it answers.
  void Function(String terminal)? onRead;

  /// Runs after `terminal.interrupt` answers.
  void Function(String terminal)? onInterrupt;

  /// Runs after `terminal.label` set its labels, before it answers, with
  /// the labels it was asked to set.
  void Function(String terminal, Map<String, String> labels)? onLabel;

  /// What `terminal.read` answers, by terminal.
  final screens = <String, String>{};

  /// The keys `terminal.keys` pressed, in order, as their terminal and
  /// names: `t1 enter`.
  final pressed = <String>[];

  /// The seq of the next event this fake pushes.
  int get seq => core.seq;

  /// Pushes an event for [terminal] at the next seq.
  void push(String terminal, String type, Object? data) {
    core.seq++;
    core.push(event(core.seq, type, terminal, data));
  }

  /// Pushes a status event saying [state] for [terminal], with its [kind]
  /// and [msg]. With [turn], a `turn` event first, as hc's counter moves
  /// when the status leaves `working`.
  void status(
    String terminal,
    String state, {
    String? kind,
    String? msg,
    int? turn,
  }) {
    final record = records[terminal]!;
    if (turn != null) {
      record['turn'] = turn;
      push(terminal, 'turn', {'turn': turn, 'state': state});
    }
    final status = {'state': state, 'kind': ?kind, 'msg': ?msg};
    if ((record['status'] as Map?)?['state'] != state) {
      record['status_ms'] = DateTime.now().millisecondsSinceEpoch;
    }
    record['status'] = status;
    record['reported'] = true;
    push(terminal, 'status', {
      'status': status,
      'records': <String, Object?>{},
      'reported': true,
    });
  }

  /// Sets [labels] on [terminal] as `hc label` does, an empty value removing
  /// one, and pushes the `labels` event.
  void label(String terminal, Map<String, String> labels) {
    final record = records[terminal]!;
    final now = {...(record['labels'] as Map).cast<String, String>()};
    for (final MapEntry(:key, :value) in labels.entries) {
      if (value.isEmpty) {
        now.remove(key);
      } else {
        now[key] = value;
      }
    }
    record['labels'] = now;
    push(terminal, 'labels', {'labels': now});
  }

  Object? _onCall(String method, Map<String, Object?> params) {
    final terminal = params['terminal'] as String?;
    switch (method) {
      case 'terminal.run':
        if (refuseRun != null) throw FakeHcError(refuseRun!, 'refused');
        final address = 't${_next++}';
        final record = {
          ...terminalRecord(
            address,
            labels: (params['labels'] as Map).cast<String, String>(),
          ),
          'argv': params['argv'],
          'cwd': params['cwd'],
          'created_ms': DateTime.now().millisecondsSinceEpoch,
          'pid': ?nextPid,
        };
        nextPid = null;
        records[address] = record;
        core.terminals = records.values.toList();
        push(address, 'created', record);
        onRun?.call(address);
        return record;
      case 'terminal.send':
        if (refuseSend != null) {
          throw FakeHcError(refuseSend!, 'refused: $refuseSend');
        }
        onSend?.call();
        final sent = {'turn': records[terminal]!['turn'], 'status': 'idle'};
        if (answeringSend?.call(terminal!, params['text'] as String)
            case final Future<void> answering) {
          return answering.then((_) => sent);
        }
        return sent;
      case 'terminal.interrupt':
        Future<void>.delayed(Duration.zero, () => onInterrupt?.call(terminal!));
        return {'key': 'esc', 'outcome': 'stopped'};
      case 'terminal.kill':
        final record = records[terminal]!
          ..['state'] = 'finished'
          ..['reason'] = 'killed'
          ..['signal'] = 1;
        push(terminal!, 'finished', {
          'exit_code': null,
          'finished_ms': DateTime.now().millisecondsSinceEpoch,
          'reason': 'killed',
          'signal': 1,
        });
        return record;
      case 'terminal.rm':
        records.remove(terminal);
        core.terminals = records.values.toList();
        push(terminal!, 'removed', <String, Object?>{});
        return {'removed': terminal};
      case 'terminal.get':
        final record = records[terminal];
        if (record == null) throw FakeHcError('not_found', 'no $terminal');
        return record;
      case 'terminal.label':
        if (!records.containsKey(terminal)) {
          throw FakeHcError('not_found', 'no $terminal');
        }
        final labels = (params['labels'] as Map).cast<String, String>();
        label(terminal!, labels);
        onLabel?.call(terminal, labels);
        return records[terminal];
      case 'terminal.read':
        if (!records.containsKey(terminal)) {
          throw FakeHcError('not_found', 'no $terminal');
        }
        onRead?.call(terminal!);
        return {
          'text': screens[terminal] ?? '',
          'complete': true,
          'how': 'screen',
        };
      case 'terminal.keys':
        final record = records[terminal];
        if (record == null) throw FakeHcError('not_found', 'no $terminal');
        final keys = (params['keys'] as List).cast<String>();
        pressed.add([terminal!, ...keys].join(' '));
        final answer = {
          'turn': record['turn'],
          'status': (record['status'] as Map?)?['state'],
        };
        if (onKeys?.call(terminal, keys) case final Future<void> pressing) {
          return pressing.then((_) => answer);
        }
        return answer;
    }
    throw FakeHcError('unknown_method', method);
  }
}
