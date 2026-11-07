import '../../hc/support/fake_core.dart';

/// Terminals on a [FakeHcCore]: `terminal.run`, `send`, `interrupt`, `kill`,
/// `rm` and `get` act on them and push the events a core would.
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

  /// Runs after the created event and before `terminal.run` answers.
  void Function(String terminal)? onRun;

  /// Runs before `terminal.send` answers.
  void Function()? onSend;

  /// Runs after `terminal.interrupt` answers.
  void Function(String terminal)? onInterrupt;

  /// The seq of the next event this fake pushes.
  int get seq => core.seq;

  /// Pushes an event for [terminal] at the next seq.
  void push(String terminal, String type, Object? data) {
    core.seq++;
    core.push(event(core.seq, type, terminal, data));
  }

  /// Pushes a status event saying [state] for [terminal].
  void status(String terminal, String state, {String? kind}) {
    final status = {'state': state, 'kind': ?kind};
    records[terminal]!['status'] = status;
    records[terminal]!['reported'] = true;
    push(terminal, 'status', {
      'status': status,
      'records': <String, Object?>{},
      'reported': true,
    });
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
        };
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
        return {'turn': records[terminal]!['turn'], 'status': 'idle'};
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
    }
    throw FakeHcError('unknown_method', method);
  }
}
