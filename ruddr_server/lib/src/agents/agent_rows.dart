import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'agent_machine.dart';

/// A chat row's writes of its agent's state (S167, S168): each move of its
/// record ([AgentMoves]) stored in its row's `agentRecord`, with its log's
/// rows ([AgentLog]), in one transaction. The record is the agent's state
/// alone: the row's state columns went (S170), and readers read the
/// record's projection ([AgentMachine.rowOf]).
final class AgentRows {
  /// Writes at the times [_now] tells, and logs what it couldn't write to
  /// [_log].
  AgentRows(this._now, this._log);

  final DateTime Function() _now;
  final void Function(String message)? _log;

  /// The record [chat]'s row holds, or null for none yet.
  static AgentRecord? storedOf(Chat chat) => switch (chat.agentRecord) {
    final String json => AgentRecord.fromJson(
      (jsonDecode(json) as Map).cast(),
    ),
    null => null,
  };

  /// Where [record] stands, as its log names it.
  static String stateOf(AgentRecord record) =>
      record.stand.toJson()['state']! as String;

  /// Stores [record], its machine's move of chat [chat]'s record (S168),
  /// with [logs] as its log's rows, in one transaction: all of it, or
  /// none. [chat] gives the rest of its row, which isn't written, but its
  /// [also]: what the move brings beside its state, as a launch's model
  /// and role. A record stored is what its row holds of its state: the
  /// columns S170's migration packed of it go, if a failed fill left them
  /// ([fill]). [history] writes what it moved of its compactions' history
  /// in the same transaction (CompactionLog), and [sends] what it proved
  /// of the app's sends (S307; SendOnce.writesOf). Returns the row as
  /// stored.
  Future<Chat> store(
    Session db,
    Chat chat,
    AgentRecord record,
    List<MoveLog> logs, {
    List<Column> Function(ChatTable t)? also,
    Future<void> Function(Transaction tx)? history,
    Future<void> Function(Transaction tx)? sends,
  }) => db.db.transaction((tx) async {
    final stored = await Chat.db.updateRow(
      db,
      chat.copyWith(
        agentRecord: jsonEncode(record.toJson()),
        columnsBefore: null,
      ),
      columns: (t) => [t.agentRecord, t.columnsBefore, ...?also?.call(t)],
      transaction: tx,
    );
    for (final log in logs) {
      await AgentLog.db.insertRow(db, logRow(chat.id!, log), transaction: tx);
    }
    await history?.call(tx);
    await sends?.call(tx);
    return stored;
  });

  /// Inserts [row], a new chat's, with [record], its machine's first move
  /// (S168), and [logs] as its log's first rows, in one transaction. With
  /// [folderOf], its folder is the one [folderOf] makes for its id, a
  /// chat's in no project (S353), in the same transaction: one it can't
  /// make leaves no row. Returns the row as stored.
  Future<Chat> insertFirst(
    Session db,
    Chat row,
    AgentRecord record,
    List<MoveLog> logs, {
    Future<String> Function(int chatId)? folderOf,
  }) => db.db.transaction((tx) async {
    var stored = await Chat.db.insertRow(
      db,
      row.copyWith(agentRecord: jsonEncode(record.toJson())),
      transaction: tx,
    );
    if (folderOf != null) {
      stored = await Chat.db.updateRow(
        db,
        stored.copyWith(cwd: await folderOf(stored.id!)),
        columns: (t) => [t.cwd],
        transaction: tx,
      );
    }
    for (final log in logs) {
      await AgentLog.db.insertRow(db, logRow(stored.id!, log), transaction: tx);
    }
    return stored;
  });

  /// [log] as chat [chatId]'s log's row.
  static AgentLog logRow(int chatId, MoveLog log) => AgentLog(
    chatId: chatId,
    move: log.move,
    who: log.cause.who.name,
    why: log.cause.why,
    at: log.at.toUtc(),
    fromState: log.from?.name,
    toState: log.to.name,
  );

  /// The state columns S170's migration packed of [chat]'s row
  /// ([Chat.columnsBefore]), each time as the database kept it, to the
  /// millisecond; null for none.
  static AgentColumns? columnsBeforeOf(Chat chat) {
    final json = chat.columnsBefore;
    if (json == null) return null;
    final c = ChatColumnsBefore.fromJson((jsonDecode(json) as Map).cast());
    return AgentColumns(
      hcAddress: c.hcAddress,
      endedAt: _stored(c.endedAt),
      launchUnanswered: c.launchUnanswered ?? false,
      pausing: c.pausing ?? false,
      pausedAt: _stored(c.pausedAt),
      resuming: c.resuming ?? false,
      relaunching: c.relaunching ?? false,
      inPauseAll: c.inPauseAll ?? false,
      comingIn: c.comingIn,
      freshing: c.freshing ?? false,
      archivedAt: _stored(c.archivedAt),
      interruption: c.interruption,
      pick: switch ((c.pickModel, c.pickEffort)) {
        (final String model, final String effort) => RunsOn(
          model: model,
          effort: effort,
        ),
        _ => null,
      },
      takesRole: switch (c.takesRole) {
        final TakenRole taken => RoleChoice(taken.role),
        null => null,
      },
      compactsForRole: _stored(c.compactsForRole),
    );
  }

  /// [at] as the database keeps it: UTC, to the millisecond.
  static DateTime? _stored(DateTime? at) => at == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          at.millisecondsSinceEpoch,
          isUtc: true,
        );

  /// As the server starts: each of [rows] gets its record, and its log's
  /// row, in one transaction, a row at a time, as S167's start gave it
  /// (S170):
  /// - one whose state columns S170's migration packed
  ///   ([Chat.columnsBefore]) keeps its record when its projection is
  ///   them; else, with none, as a backup restored from before its record,
  ///   or one behind them, its record is made from them. Either way they
  ///   go.
  /// - one with no record and none packed gets an Ended one, which names
  ///   no terminal: your message resumes it on its row's session (S111),
  ///   as any ended chat's.
  ///
  /// Returns the rows as they are now, each with its record.
  Future<List<Chat>> fill(Session db, List<Chat> rows) async {
    final at = _now().toUtc();
    return [for (final chat in rows) await _filled(db, chat, at)];
  }

  Future<Chat> _filled(Session db, Chat chat, DateTime at) async {
    final stored = storedOf(chat);
    final columns = columnsBeforeOf(chat);
    if (columns == null) {
      if (stored != null) return chat;
      const cause = Cause(Asker.server, 'its row, from before its record');
      return _fillOne(
        db,
        chat,
        AgentMachine.recordOf(
          AgentColumns(endedAt: at),
          kind: chat.agentKind,
          session: false,
          at: at,
          cause: cause,
        ),
        stored,
        move: 'migrated',
        cause: cause,
        at: at,
      );
    }
    if (stored != null && AgentMachine.rowOf(stored) == columns) {
      return _fillOne(db, chat, stored, stored, at: at);
    }
    final String move;
    final Cause cause;
    if (stored == null) {
      move = 'migrated';
      cause = const Cause(Asker.server, 'its row, from before its record');
    } else {
      _log?.call(
        'chat ${chat.id}\'s record was behind its columns $columns: made '
        'again from them',
      );
      move = 'refilled';
      cause = const Cause(Asker.server, 'its row, written around its record');
    }
    final record = AgentMachine.recordOf(
      columns,
      kind: chat.agentKind,
      session: chat.sessionId != null,
      at: at,
      cause: cause,
    );
    final projected = AgentMachine.rowOf(record);
    if (projected != columns) {
      final message =
          'chat ${chat.id}\'s columns $columns aren\'t its record\'s '
          'projection $projected';
      _log?.call(message);
      assert(false, message);
    }
    return _fillOne(
      db,
      chat,
      record,
      stored,
      move: move,
      cause: cause,
      at: at,
    );
  }

  /// [chat]'s [record], its packed columns gone, and, for a [move], its
  /// log's row from [stored], in one transaction. One that fails is
  /// logged, and its record holds in memory: its next move's write, or the
  /// next start, stores it.
  Future<Chat> _fillOne(
    Session db,
    Chat chat,
    AgentRecord record,
    AgentRecord? stored, {
    String? move,
    Cause? cause,
    required DateTime at,
  }) async {
    final filled = chat.copyWith(
      agentRecord: jsonEncode(record.toJson()),
      columnsBefore: null,
    );
    try {
      return await db.db.transaction((tx) async {
        final kept = await Chat.db.updateRow(
          db,
          filled,
          columns: (t) => [t.agentRecord, t.columnsBefore],
          transaction: tx,
        );
        if (move != null && cause != null) {
          await AgentLog.db.insertRow(
            db,
            AgentLog(
              chatId: chat.id!,
              move: move,
              who: cause.who.name,
              why: cause.why,
              at: at,
              fromState: stored == null ? null : stateOf(stored),
              toState: stateOf(record),
            ),
            transaction: tx,
          );
        }
        return kept;
      });
    } on Object catch (error) {
      _log?.call('could not give chat ${chat.id} its record: $error');
      return filled;
    }
  }
}
