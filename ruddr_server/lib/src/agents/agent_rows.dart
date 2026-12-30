import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../chats/beside_chats.dart';
import '../generated/protocol.dart';
import '../numbered_rows.dart';
import '../timing/own_writes.dart';
import '../timing/timed_database.dart' show WriterTurns;
import 'agent_machine.dart';
import 'agent_service.dart' show WithSession;

/// What a move of a chat's record writes ([AgentRows.store]): the chat's
/// row, whose rest isn't written but its [also], what the move brings beside
/// its state, as a launch's model and role; its [record], its machine's move
/// of it (S168), and its log's rows, [logs]; and what it proved of the app's
/// [sends] (S307; SendOnce.writesOf).
typedef RecordWrite = ({
  Chat chat,
  AgentRecord record,
  List<MoveLog> logs,
  List<Column> Function(ChatTable t)? also,
  Future<void> Function(Session db, Transaction tx)? sends,
});

/// A chat row's writes of its agent's state (S167, S168): each move of its
/// record ([AgentMoves]) stored in its row's `agentRecord`. The record is
/// the agent's state alone: the row's state columns went (S170), and
/// readers read the record's projection ([AgentMachine.rowOf]).
///
/// Its log's rows ([AgentLog]) go by themselves, many at a time, as what
/// the server writes for itself ([OwnWrites]; S811): nothing in the server
/// reads them, so no move waits for them. A stop writes them ([keepLog]); a
/// crash loses the last second's ([logWithin]).
final class AgentRows {
  /// Writes at the times [_now] tells, and logs what it couldn't write to
  /// [_log]; its log's rows in sessions of [_withSession], behind every
  /// other write as [writes] orders them.
  AgentRows(this._now, this._log, this._withSession, {OwnWrites? writes}) {
    _logging = OwnWrite(
      writes ?? OwnWrites(WriterTurns()),
      _writeLog,
      after: logAfter,
      within: logWithin,
    );
  }

  /// How long a log's row waits for others, and at most: what a crash
  /// loses.
  static const logAfter = Duration(milliseconds: 500);
  static const logWithin = Duration(seconds: 1);

  final DateTime Function() _now;
  final void Function(String message)? _log;
  final WithSession _withSession;

  /// The log's rows not written yet, in their order.
  var _logRows = <AgentLog>[];
  late final OwnWrite _logging;

  /// Has chat [chatId]'s log take [logs], once its record is stored.
  void _logged(int chatId, Iterable<MoveLog> logs) {
    if (logs.isEmpty) return;
    _logRows.addAll([for (final log in logs) logRow(chatId, log)]);
    _logging.owe();
  }

  /// Whether the last write of the log's rows failed, which is said once,
  /// however often they're tried again.
  var _logRefused = false;

  /// Writes the log's rows. None of a chat deleted meanwhile: its log went
  /// with it. Those that fail are owed again, so they go once the database
  /// takes them, or at a stop, with no move since.
  Future<void> _writeLog() async {
    final rows = _logRows;
    _logRows = [];
    try {
      await _withSession(
        (session) => BesideChats.write(session, rows, chat: AgentLog.t.chatId),
      );
      _logRefused = false;
    } on Object catch (error) {
      _logRows = [...rows, ..._logRows];
      _logging.owe();
      if (_logRefused) return;
      _logRefused = true;
      _log?.call(
        'could not keep ${rows.length} rows of the agents\' log, which wait: '
        '$error',
      );
    }
  }

  /// Writes the log's rows now, and returns once they're in: a stop's last,
  /// and what a test reads of them.
  Future<void> keepLog() => _logging.now();

  /// The record [chat]'s row holds, or null for none yet. Throws for one this
  /// version can't read ([AgentRecord.fromJson]).
  static AgentRecord? storedOf(Chat chat) => switch (chat.agentRecord) {
    final String json => AgentRecord.fromJson(
      (jsonDecode(json) as Map).cast(),
    ),
    null => null,
  };

  /// The chats whose rows [fill] couldn't read the state of, by their ids, as
  /// a newer version wrote it, each with what it couldn't read (S888).
  final unread = <int, Object>{};

  /// What stands for [chat]'s record while this version can't read it
  /// ([unread]): an agent at rest, ended [at], which names no terminal, in the
  /// archive where the record says its chat is.
  static AgentRecord standInFor(Chat chat, DateTime at) =>
      AgentMachine.recordOf(
        AgentColumns(endedAt: at, archivedAt: _archivedAt(chat)),
        kind: chat.agentKind,
        session: false,
        at: at,
        cause: const Cause(Asker.server, 'its record needs a newer Ruddr'),
      );

  /// When [chat]'s record, read or not, says it was archived.
  static DateTime? _archivedAt(Chat chat) {
    try {
      return switch (jsonDecode(chat.agentRecord ?? '{}')) {
        {'archivedAt': final String at} => DateTime.tryParse(at),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// Where [record] stands, as its log names it.
  static String stateOf(AgentRecord record) =>
      record.stand.toJson()['state']! as String;

  /// Stores [write], what a move of a chat's record writes: all of it, or
  /// none; with what [history] writes in it, what it moved of its
  /// compactions' history (CompactionLog). A record stored is
  /// what its row holds of its state: the columns S170's migration packed of
  /// it go, if a failed fill left them ([fill]). Returns the row as stored.
  Future<Chat> store(
    Session db,
    RecordWrite write, {
    Future<void> Function(Transaction tx)? history,
  }) async => (await storeAll(db, [write], history: history)).single;

  /// Stores [writes], each a chat's as [store] stores it, all of it, or none;
  /// and what [history] writes for them. One that writes its chat's row alone
  /// is one statement, so it holds the database's writer for one trip
  /// (S811); any other is one transaction. What
  /// a restart recovers of its agents goes so (S713), in as many trips to the
  /// database for many chats as for one, since each trip waits for a turn of
  /// the server's loop, busiest then; but one more for each that brings
  /// something beside its state, [RecordWrite.also] or [RecordWrite.sends].
  /// Returns the rows as stored, in their order.
  Future<List<Chat>> storeAll(
    Session db,
    List<RecordWrite> writes, {
    Future<void> Function(Transaction tx)? history,
  }) async {
    Future<List<Chat>> storeIn(Transaction? tx) async {
      final plain = [
        for (final write in writes)
          if (write.also == null) _rowOf(write),
      ];
      final stored = {
        for (final row in await Chat.db.update(
          db,
          plain,
          columns: (t) => [t.agentRecord, t.columnsBefore],
          transaction: tx,
        ))
          row.id: row,
      };
      if (stored.length != plain.length) {
        throw StateError(
          'a chat whose record moved is in the database no more',
        );
      }
      for (final write in writes) {
        if (write.also case final also?) {
          stored[write.chat.id] = await Chat.db.updateRow(
            db,
            _rowOf(write),
            columns: (t) => [t.agentRecord, t.columnsBefore, ...also(t)],
            transaction: tx,
          );
        }
      }
      if (tx != null) {
        await history?.call(tx);
        for (final write in writes) {
          await write.sends?.call(db, tx);
        }
      }
      return [for (final write in writes) stored[write.chat.id]!];
    }

    final rowAlone =
        history == null && writes.length == 1 && writes.single.sends == null;
    final stored = await (rowAlone
        ? storeIn(null)
        : db.db.transaction(storeIn));
    for (final write in writes) {
      _logged(write.chat.id!, write.logs);
    }
    return stored;
  }

  static Chat _rowOf(RecordWrite write) => write.chat.copyWith(
    agentRecord: jsonEncode(write.record.toJson()),
    columnsBefore: null,
  );

  /// Inserts [row], a new chat's, with [record], its machine's first move
  /// (S168), and [logs] as its log's first rows. With [folderOf], its folder
  /// is the one [folderOf] makes for its id, a chat's in no project (S353),
  /// in the same transaction: one it can't make leaves no row. Returns the
  /// row as stored.
  Future<Chat> insertFirst(
    Session db,
    Chat row,
    AgentRecord record,
    List<MoveLog> logs, {
    Future<String> Function(int chatId)? folderOf,
  }) async {
    final first = row.copyWith(agentRecord: jsonEncode(record.toJson()));
    final stored = folderOf == null
        ? await _insert(db, first)
        : await db.db.transaction((tx) async {
            final made = await _insert(db, first, tx);
            return Chat.db.updateRow(
              db,
              made.copyWith(cwd: await folderOf(made.id!)),
              columns: (t) => [t.cwd],
              transaction: tx,
            );
          });
    _logged(stored.id!, logs);
    return stored;
  }

  /// Inserts [row], a new chat's, under a number no chat had: its pictures,
  /// its rules and its threads are kept by it, and one whose start was refused
  /// goes, row first (S978).
  static Future<Chat> _insert(Session db, Chat row, [Transaction? tx]) =>
      NumberedRows.insertRow(
        db,
        row,
        numbered: (row, id) => row.copyWith(id: id),
        transaction: tx,
      );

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
  /// row, a row at a time, as S167's start gave it (S170):
  /// - one whose state columns S170's migration packed
  ///   ([Chat.columnsBefore]) keeps its record when its projection is
  ///   them; else, with none, as a backup restored from before its record,
  ///   or one behind them, its record is made from them. Either way they
  ///   go.
  /// - one with no record and none packed gets an Ended one, which names
  ///   no terminal: your message resumes it on its row's session (S111),
  ///   as any ended chat's.
  /// - one whose record this version can't read keeps it as it is, and holds up
  ///   no other ([unread]).
  ///
  /// Returns the rows as they are now, each with its record.
  Future<List<Chat>> fill(Session db, List<Chat> rows) async {
    final at = _now().toUtc();
    return [for (final chat in rows) await _filled(db, chat, at)];
  }

  Future<Chat> _filled(Session db, Chat chat, DateTime at) async {
    final AgentRecord? stored;
    final AgentColumns? columns;
    try {
      stored = storedOf(chat);
      columns = columnsBeforeOf(chat);
    } on Object catch (error) {
      unread[chat.id!] = error;
      return chat;
    }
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
  /// log's row from [stored]. One that fails is logged, and its record holds
  /// in memory: its next move's write, or the next start, stores it.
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
      final kept = await Chat.db.updateRow(
        db,
        filled,
        columns: (t) => [t.agentRecord, t.columnsBefore],
      );
      if (move != null && cause != null) {
        _logRows.add(
          AgentLog(
            chatId: chat.id!,
            move: move,
            who: cause.who.name,
            why: cause.why,
            at: at,
            fromState: stored == null ? null : stateOf(stored),
            toState: stateOf(record),
          ),
        );
        _logging.owe();
      }
      return kept;
    } on Object catch (error) {
      _log?.call('could not give chat ${chat.id} its record: $error');
      return filled;
    }
  }
}
