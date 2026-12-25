import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// A chat row's agent's state as its stored record gives it (S170): the
/// projection of the record its row keeps, what its state columns held
/// before they went. Only a row read from the database has its record:
/// the service's own rows read theirs through `AgentService.rowOf`.
extension StoredState on Chat {
  /// Its stored record's projection; throws for a row with none.
  AgentColumns get agentState => AgentMachine.rowOf(AgentRows.storedOf(this)!);
}

/// A state with some of it changed, as a test writes a row's state by
/// hand between two servers (S170).
extension StateWith on AgentColumns {
  /// This state, with each one given in its place.
  AgentColumns copyWith({
    DateTime? endedAt,
    DateTime? pausedAt,
    bool? relaunching,
    bool? resuming,
    bool? inPauseAll,
  }) => AgentColumns(
    hcAddress: hcAddress,
    endedAt: endedAt ?? this.endedAt,
    launchUnanswered: launchUnanswered,
    pausing: pausing,
    pausedAt: pausedAt ?? this.pausedAt,
    resuming: resuming ?? this.resuming,
    relaunching: relaunching ?? this.relaunching,
    inPauseAll: inPauseAll ?? this.inPauseAll,
    comingIn: comingIn,
    freshing: freshing,
    archivedAt: archivedAt,
    interruption: interruption,
    pick: pick,
    takesRole: takesRole,
    compactsForRole: compactsForRole,
  );
}

/// [row] with the record [state] makes, as a row's state columns made it
/// before they went (S167, S170): what a test seeds a chat's state with,
/// as of now, on the session [row] holds.
Chat withState(Chat row, AgentColumns state) {
  final now = DateTime.now().toUtc();
  final record = AgentMachine.recordOf(
    state,
    kind: row.agentKind,
    session: row.sessionId != null,
    at: DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch,
      isUtc: true,
    ),
    cause: const Cause(Asker.server, 'its row, seeded'),
  );
  return row.copyWith(agentRecord: jsonEncode(record.toJson()));
}

/// [row] with one more ask on its stored record, [ask] given the id it
/// takes, as a test writes a record by hand between two servers (S207):
/// one a server before S207 left open, as chats 9 and 30 held theirs.
Chat withAskAdded(Chat row, AskRec Function(int id) ask) {
  final stored = AgentRows.storedOf(row)!;
  return row.copyWith(
    agentRecord: jsonEncode(
      stored
          .copyWith(
            nextId: stored.nextId + 1,
            asks: [...stored.asks, ask(stored.nextId)],
          )
          .toJson(),
    ),
  );
}

/// [row] with one more compaction on its stored record, [compaction] given
/// the id it takes, as a test writes a record by hand between two servers:
/// one whose history its server didn't write (S713).
Chat withCompactionAdded(Chat row, CompactionRec Function(int id) compaction) {
  final stored = AgentRows.storedOf(row)!;
  return row.copyWith(
    agentRecord: jsonEncode(
      stored
          .copyWith(
            nextId: stored.nextId + 1,
            compactions: [...stored.compactions, compaction(stored.nextId)],
          )
          .toJson(),
    ),
  );
}
