import 'dart:async';
import 'dart:collection';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_moves.dart' show AgentMovedEvent;
import 'package:ruddr_server/src/agents/agent_service.dart';

/// What a chats world's server did, each line with its time, kept for a
/// test that fails (S627): the server's log, hc_client's among it, and
/// what each take of hc's snapshot found and what came of it. Each
/// snapshot names, for each record, the terminals it held and what hc
/// showed of each, one live in the record that hc shows ended being the
/// end the server asks for there and then; each move a record took comes
/// as its write ends. Its last [keep] lines (mechanics only).
final class WorldLog {
  WorldLog({this.keep = 4000});

  /// How many of its last lines it keeps.
  final int keep;

  final _lines = ListQueue<String>();

  /// Keeps [line], with the time it came.
  void add(String line) {
    _lines.add('${DateTime.now().toIso8601String()} $line');
    while (_lines.length > keep) {
      _lines.removeFirst();
    }
  }

  /// Its lines, oldest first, a line each, under a heading.
  String get text => [
    'The world\'s server, as it went (S627):',
    ..._lines,
  ].join('\n');

  /// Follows [gateway]'s snapshots, once [agents], which took each one
  /// first, asked what it asks of them, and [agents]' moves as their
  /// writes end. Done once [close] is.
  void follow(HcGateway gateway, AgentService agents) {
    _changes = gateway.changes.listen((change) {
      if (change is! HcResync) return;
      final shown = change.terminals;
      add(
        'hc\'s snapshot: ${shown.isEmpty ? 'no terminals' : [for (final terminal in shown.values) _hcOf(terminal)].join(', ')}',
      );
      for (final MapEntry(key: chatId, value: record)
          in agents.records.entries) {
        final live = record.liveTerminal;
        final there = live == null ? null : shown[live.address];
        if (record.terminals.isEmpty) {
          add('chat $chatId\'s record holds no terminal');
          continue;
        }
        add(
          'chat $chatId\'s record holds ${[for (final terminal in record.terminals) '${terminal.address} ${terminal.phase.name}'].join(', ')}; '
          'hc shows ${[for (final terminal in record.terminals) shown[terminal.address] == null ? '${terminal.address} none' : _hcOf(shown[terminal.address]!)].join(', ')}'
          '${there != null && !there.live ? '; its end asked: ${there.lost ? 'lost' : 'ended'}' : ''}',
        );
      }
    });
    _moves = agents.moved.listen(
      (event) => add(
        'chat ${event.chatId} took ${event.move.name}, its write ended: its terminals ${[for (final terminal in event.moved.record.terminals) '${terminal.address} ${terminal.phase.name}'].join(', ')}',
      ),
    );
  }

  /// [terminal] as hc shows it: its address, its state, and why it ended,
  /// lost or not, for one that did.
  static String _hcOf(HcTerminal terminal) => terminal.live
      ? '${terminal.address} live'
      : '${terminal.address} ${terminal.state} (${terminal.reason ?? 'no reason'}'
            '${terminal.lost ? ', lost' : ''})';

  StreamSubscription<HcChange>? _changes;
  StreamSubscription<AgentMovedEvent>? _moves;

  /// Stops following.
  Future<void> close() async {
    await _changes?.cancel();
    await _moves?.cancel();
  }
}
