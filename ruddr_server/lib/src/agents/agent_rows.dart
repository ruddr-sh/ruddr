import 'dart:async';
import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'agent_machine.dart';

/// A chat row's writes of its agent's state (S167, stage (a) of S156's
/// wiring): today's writers still say what its columns become, and each
/// write makes the record they make ([AgentMachine.recordOf]) and writes
/// that record's projection ([AgentMachine.rowOf]) as the columns, the
/// record beside them in the same row write, and a row of its log
/// ([AgentLog]), all in one transaction. Every write of a chat's state
/// columns comes through one of these, the service's, and what the
/// service keeps of a row's state is what was written.
///
/// A chat's state writes go one at a time, each reading its row as it is
/// before it writes, so each record is made of the columns as they are
/// once it's written, whatever else writes them meanwhile.
final class AgentRows {
  /// Writes at the times [_now] tells, and logs a row whose columns aren't
  /// its record's projection to [_log].
  AgentRows(this._now, this._log);

  final DateTime Function() _now;
  final void Function(String message)? _log;

  /// Each chat's state write under way, the next waiting for it.
  final _writes = <int, Future<void>>{};

  /// Completes once each state write under way now is done.
  Future<void> get idle => Future.wait(_writes.values.toList());

  /// The columns its record is made of: its state's, and its session's,
  /// which says whether it has one to resume.
  static const stateColumns = {
    'hcAddress',
    'endedAt',
    'launchUnanswered',
    'pausing',
    'pausedAt',
    'resuming',
    'relaunching',
    'inPauseAll',
    'comingIn',
    'freshing',
    'archivedAt',
    'interruption',
    'pickModel',
    'pickEffort',
    'takesRole',
    'compactsForRole',
    'sessionId',
  };

  /// [chat]'s state columns, each time as the database keeps it, to the
  /// millisecond.
  static AgentColumns columnsOf(Chat chat) => AgentColumns(
    hcAddress: chat.hcAddress,
    endedAt: _stored(chat.endedAt),
    launchUnanswered: chat.launchUnanswered,
    pausing: chat.pausing,
    pausedAt: _stored(chat.pausedAt),
    resuming: chat.resuming,
    relaunching: chat.relaunching,
    inPauseAll: chat.inPauseAll,
    comingIn: chat.comingIn,
    freshing: chat.freshing,
    archivedAt: _stored(chat.archivedAt),
    interruption: chat.interruption,
    pick: switch ((chat.pickModel, chat.pickEffort)) {
      (final String model, final String effort) => RunsOn(
        model: model,
        effort: effort,
      ),
      _ => null,
    },
    takesRole: switch (chat.takesRole) {
      final TakenRole taken => RoleChoice(taken.role),
      null => null,
    },
    compactsForRole: _stored(chat.compactsForRole),
  );

  /// [chat] with [columns]' state columns, each of [only] when it's given,
  /// where they hold other than it does: a time at the same moment, or a
  /// column that holds the same, stays as [chat] has it.
  static Chat withColumns(
    Chat chat,
    AgentColumns columns, {
    Set<String>? only,
  }) {
    final mine = columnsOf(chat).toJson();
    final theirs = columns.toJson();
    bool takes(String name, [String? key]) =>
        (only == null || only.contains(name)) &&
        jsonEncode(mine[key ?? name]) != jsonEncode(theirs[key ?? name]);
    final pick = takes('pickModel', 'pick') || takes('pickEffort', 'pick');
    return chat.copyWith(
      hcAddress: takes('hcAddress') ? columns.hcAddress : chat.hcAddress,
      endedAt: takes('endedAt') ? columns.endedAt : chat.endedAt,
      launchUnanswered: takes('launchUnanswered')
          ? columns.launchUnanswered
          : chat.launchUnanswered,
      pausing: takes('pausing') ? columns.pausing : chat.pausing,
      pausedAt: takes('pausedAt') ? columns.pausedAt : chat.pausedAt,
      resuming: takes('resuming') ? columns.resuming : chat.resuming,
      relaunching: takes('relaunching')
          ? columns.relaunching
          : chat.relaunching,
      inPauseAll: takes('inPauseAll') ? columns.inPauseAll : chat.inPauseAll,
      comingIn: takes('comingIn') ? columns.comingIn : chat.comingIn,
      freshing: takes('freshing') ? columns.freshing : chat.freshing,
      archivedAt: takes('archivedAt') ? columns.archivedAt : chat.archivedAt,
      interruption: takes('interruption')
          ? columns.interruption
          : chat.interruption,
      pickModel: pick ? columns.pick?.model : chat.pickModel,
      pickEffort: pick ? columns.pick?.effort : chat.pickEffort,
      takesRole: takes('takesRole')
          ? switch (columns.takesRole) {
              final RoleChoice choice => TakenRole(role: choice.role),
              null => null,
            }
          : chat.takesRole,
      compactsForRole: takes('compactsForRole')
          ? columns.compactsForRole
          : chat.compactsForRole,
    );
  }

  /// [into] with [stored]'s state columns among [columns], as a write of
  /// them stored them: what the service keeps of a write. Only a column
  /// [into] still holds as the write asked it, [asked]'s ([into]'s when
  /// not given), takes it: one it holds otherwise since, as a later
  /// write's own kept first, stays.
  static Chat withWritten(
    Chat into,
    Chat stored,
    List<Column> Function(ChatTable t) columns, {
    Chat? asked,
  }) {
    final mine = columnsOf(into).toJson();
    final wrote = columnsOf(asked ?? into).toJson();
    String key(String name) =>
        name == 'pickModel' || name == 'pickEffort' ? 'pick' : name;
    return withColumns(
      into,
      columnsOf(stored),
      only: {
        for (final name in _stateOf(columns(Chat.t)))
          if (jsonEncode(mine[key(name)]) == jsonEncode(wrote[key(name)])) name,
      },
    );
  }

  /// The record [chat]'s state columns make, since [at] for [cause].
  static AgentRecord recordOf(
    Chat chat, {
    required DateTime at,
    required Cause cause,
  }) => AgentMachine.recordOf(
    columnsOf(chat),
    kind: chat.agentKind,
    session: chat.sessionId != null,
    at: at,
    cause: cause,
  );

  /// The record [chat]'s row holds, or null for none yet.
  static AgentRecord? storedOf(Chat chat) => switch (chat.agentRecord) {
    final String json => AgentRecord.fromJson(
      (jsonDecode(json) as Map).cast(),
    ),
    null => null,
  };

  /// [chat] as its record has it: its state columns its record's
  /// projection; as it is with none.
  static Chat projected(Chat chat) => switch (storedOf(chat)) {
    final AgentRecord record => withColumns(chat, AgentMachine.rowOf(record)),
    null => chat,
  };

  /// Where [record] stands, as its log names it.
  static String stateOf(AgentRecord record) =>
      record.stand.toJson()['state']! as String;

  /// Writes [row]'s [columns] of its chat's row, as `Chat.db.updateRow`
  /// does, and returns the row as stored. With a state column among them,
  /// after the chat's state write before it, in one transaction: its row
  /// as it is, read; the record its state columns make once [row]'s are
  /// in, and that record's projection as those columns, in the same row
  /// write; then the log's row of [move], asked by [cause]. Only [columns]
  /// and the record are written: a write of other columns meanwhile
  /// stands.
  Future<Chat> write(
    Session db,
    Chat row, {
    required List<Column> Function(ChatTable t) columns,
    required String move,
    required Cause cause,
  }) {
    final written = columns(Chat.t);
    if (!written.any((it) => stateColumns.contains(it.columnName))) {
      return Chat.db.updateRow(db, row, columns: (_) => written);
    }
    return _inTurn(
      row.id!,
      () => db.db.transaction(
        (tx) => _write(db, row, written, move: move, cause: cause, tx: tx),
      ),
    );
  }

  /// Writes each of [rows]'s [columns] as [write] does, all in one
  /// transaction: all of them stored, or none. Each chat's state writes
  /// before it go first, and those after it wait for it. Returns the rows
  /// as stored.
  Future<List<Chat>> writeAll(
    Session db,
    List<Chat> rows, {
    required List<Column> Function(ChatTable t) columns,
    required String move,
    required Cause cause,
  }) {
    final written = columns(Chat.t);
    final ids = [for (final it in rows) it.id!]..sort();
    Future<List<Chat>> inTurns(int index) => index == ids.length
        ? db.db.transaction(
            (tx) async => [
              for (final row in rows)
                await _write(
                  db,
                  row,
                  written,
                  move: move,
                  cause: cause,
                  tx: tx,
                ),
            ],
          )
        : _inTurn(ids[index], () => inTurns(index + 1));
    return inTurns(0);
  }

  /// Inserts [row], a new chat's, with the record its state columns make
  /// and that record's projection as them, and its log's first row,
  /// [move]'s, in one transaction. Returns the row as stored.
  Future<Chat> insert(
    Session db,
    Chat row, {
    required String move,
    required Cause cause,
  }) {
    final at = _now().toUtc();
    final record = _checked(row, recordOf(row, at: at, cause: cause));
    return db.db.transaction((tx) async {
      final stored = await Chat.db.insertRow(
        db,
        withColumns(
          row,
          AgentMachine.rowOf(record),
        ).copyWith(agentRecord: jsonEncode(record.toJson())),
        transaction: tx,
      );
      await AgentLog.db.insertRow(
        db,
        AgentLog(
          chatId: stored.id!,
          move: move,
          who: cause.who.name,
          why: cause.why,
          at: at,
          toState: stateOf(record),
        ),
        transaction: tx,
      );
      return stored;
    });
  }

  /// Stores [record], its machine's move of chat [chat]'s record (S168),
  /// with its projection as its state columns and [logs] as its log's
  /// rows, in one transaction: all of it, or none. [chat] gives the rest
  /// of its row, which isn't written, but its [also]: what the move brings
  /// beside its state, as a launch's model and role. Returns the row as
  /// stored.
  Future<Chat> store(
    Session db,
    Chat chat,
    AgentRecord record,
    List<MoveLog> logs, {
    List<Column> Function(ChatTable t)? also,
  }) => db.db.transaction((tx) async {
    final stored = await Chat.db.updateRow(
      db,
      withColumns(
        chat,
        AgentMachine.rowOf(record),
      ).copyWith(agentRecord: jsonEncode(record.toJson())),
      columns: (t) => [
        ..._stateColumnsOf(t),
        t.agentRecord,
        ...?also?.call(t),
      ],
      transaction: tx,
    );
    for (final log in logs) {
      await AgentLog.db.insertRow(db, logRow(chat.id!, log), transaction: tx);
    }
    return stored;
  });

  /// Inserts [row], a new chat's, with [record], its machine's first move
  /// (S168), its projection as its state columns, and [logs] as its log's
  /// first rows, in one transaction. Returns the row as stored.
  Future<Chat> insertFirst(
    Session db,
    Chat row,
    AgentRecord record,
    List<MoveLog> logs,
  ) => db.db.transaction((tx) async {
    final stored = await Chat.db.insertRow(
      db,
      withColumns(
        row,
        AgentMachine.rowOf(record),
      ).copyWith(agentRecord: jsonEncode(record.toJson())),
      transaction: tx,
    );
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

  /// The migration's, as the server starts: each of [rows] with no record
  /// yet gets the one its columns make, and its log's row; one whose
  /// columns were written around its record, as by hand, gets theirs
  /// again. Each such row's record, its projection as its columns, and its
  /// log's row go in one transaction, a row at a time: a start cut short
  /// fills the rest at the next. Returns the rows as they are now, each as
  /// its record has it.
  Future<List<Chat>> fill(Session db, List<Chat> rows) async {
    final at = _now().toUtc();
    final filled = <int, Chat>{};
    for (final chat in rows) {
      if (filled.containsKey(chat.id)) continue;
      final stored = storedOf(chat);
      final String move;
      final Cause cause;
      if (stored == null) {
        move = 'migrated';
        cause = const Cause(Asker.server, 'its row, from before its record');
      } else if (AgentMachine.rowOf(stored) != columnsOf(chat)) {
        _log?.call(
          'chat ${chat.id}\'s record was behind its columns '
          '${columnsOf(chat)}: made again from them',
        );
        move = 'refilled';
        cause = const Cause(Asker.server, 'its row, written around its record');
      } else {
        continue;
      }
      final record = _checked(chat, recordOf(chat, at: at, cause: cause));
      try {
        filled[chat.id!] = await _fillOne(
          db,
          chat,
          record,
          stored,
          move: move,
          cause: cause,
          at: at,
        );
      } on Object catch (error) {
        // Its columns stand as they are, and its record, made from them,
        // holds in memory: its next move's write, or the next start,
        // stores it. Till then it moves as any other (S168).
        _log?.call('could not give chat ${chat.id} its record: $error');
        filled[chat.id!] = chat.copyWith(
          agentRecord: jsonEncode(record.toJson()),
        );
      }
    }
    return [for (final chat in rows) projected(filled[chat.id] ?? chat)];
  }

  /// [chat]'s [record], its projection as its columns, and its log's row
  /// of [move], in one transaction.
  Future<Chat> _fillOne(
    Session db,
    Chat chat,
    AgentRecord record,
    AgentRecord? stored, {
    required String move,
    required Cause cause,
    required DateTime at,
  }) => db.db.transaction((tx) async {
    final kept = await Chat.db.updateRow(
      db,
      withColumns(
        chat,
        AgentMachine.rowOf(record),
      ).copyWith(agentRecord: jsonEncode(record.toJson())),
      columns: (t) => [..._stateColumnsOf(t), t.agentRecord],
      transaction: tx,
    );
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
    return kept;
  });

  /// Runs [step] once [chatId]'s state write before it is done, and holds
  /// the next until it is.
  Future<T> _inTurn<T>(int chatId, Future<T> Function() step) {
    final before = _writes[chatId] ?? Future<void>.value();
    final result = before.then((_) => step());
    final done = result.then<void>((_) {}, onError: (Object _) {});
    _writes[chatId] = done;
    unawaited(
      done.whenComplete(() {
        if (identical(_writes[chatId], done)) _writes.remove(chatId);
      }),
    );
    return result;
  }

  Future<Chat> _write(
    Session db,
    Chat row,
    List<Column> written, {
    required String move,
    required Cause cause,
    required Transaction tx,
  }) async {
    final before = await Chat.db.findById(db, row.id!, transaction: tx);
    if (before == null) {
      // Gone: the update finds no row, as it would have.
      return Chat.db.updateRow(
        db,
        row,
        columns: (_) => written,
        transaction: tx,
      );
    }
    final at = _now().toUtc();
    final names = {for (final it in written) it.columnName};
    final after = _merged(before, row, names);
    final record = _next(before, after, at: at, cause: cause);
    final stored = await Chat.db.updateRow(
      db,
      withColumns(
        row,
        AgentMachine.rowOf(record),
        only: names,
      ).copyWith(agentRecord: jsonEncode(record.toJson())),
      columns: (t) => [...written, t.agentRecord],
      transaction: tx,
    );
    await AgentLog.db.insertRow(
      db,
      AgentLog(
        chatId: before.id!,
        move: move,
        who: cause.who.name,
        why: cause.why,
        at: at,
        fromState: stateOf(
          storedOf(before) ?? recordOf(before, at: at, cause: cause),
        ),
        toState: stateOf(record),
      ),
      transaction: tx,
    );
    return stored;
  }

  /// [before] with [row]'s columns [names] in.
  static Chat _merged(Chat before, Chat row, Set<String> names) {
    T of<T>(String name, T Function(Chat chat) column) =>
        column(names.contains(name) ? row : before);
    return before.copyWith(
      hcAddress: of('hcAddress', (it) => it.hcAddress),
      endedAt: of('endedAt', (it) => it.endedAt),
      launchUnanswered: of('launchUnanswered', (it) => it.launchUnanswered),
      pausing: of('pausing', (it) => it.pausing),
      pausedAt: of('pausedAt', (it) => it.pausedAt),
      resuming: of('resuming', (it) => it.resuming),
      relaunching: of('relaunching', (it) => it.relaunching),
      inPauseAll: of('inPauseAll', (it) => it.inPauseAll),
      comingIn: of('comingIn', (it) => it.comingIn),
      freshing: of('freshing', (it) => it.freshing),
      archivedAt: of('archivedAt', (it) => it.archivedAt),
      interruption: of('interruption', (it) => it.interruption),
      pickModel: of('pickModel', (it) => it.pickModel),
      pickEffort: of('pickEffort', (it) => it.pickEffort),
      takesRole: of('takesRole', (it) => it.takesRole),
      compactsForRole: of('compactsForRole', (it) => it.compactsForRole),
      sessionId: of('sessionId', (it) => it.sessionId),
    );
  }

  /// The record [after]'s columns make: since [before]'s record's own time
  /// and cause while it stands where it stood.
  AgentRecord _next(
    Chat before,
    Chat after, {
    required DateTime at,
    required Cause cause,
  }) {
    final record = _checked(after, recordOf(after, at: at, cause: cause));
    final was = storedOf(before);
    if (was != null && AgentMachine.rowOf(was) != columnsOf(before)) {
      // A write of its state went around its record: this one puts it
      // right.
      _log?.call(
        'chat ${before.id}\'s record was behind its columns '
        '${columnsOf(before)}',
      );
    }
    if (was == null ||
        jsonEncode(was.stand.toJson()) != jsonEncode(record.stand.toJson())) {
      return record;
    }
    return record.copyWith(since: was.since, cause: was.cause);
  }

  /// [record], once its projection is [chat]'s columns: each combination
  /// today's writers reach is. One that isn't is logged, and fails a test;
  /// its projection is what's written.
  AgentRecord _checked(Chat chat, AgentRecord record) {
    final columns = columnsOf(chat);
    final projected = AgentMachine.rowOf(record);
    if (projected != columns) {
      final message =
          'chat ${chat.id}\'s columns $columns aren\'t its record\'s '
          'projection $projected';
      _log?.call(message);
      assert(false, message);
    }
    return record;
  }

  /// The state columns' names among [columns], but its session's, which
  /// the record isn't the source of.
  static Set<String> _stateOf(List<Column> columns) => {
    for (final it in columns)
      if (stateColumns.contains(it.columnName) && it.columnName != 'sessionId')
        it.columnName,
  };

  /// The state columns the projection gives.
  static List<Column> _stateColumnsOf(ChatTable t) => [
    t.hcAddress,
    t.endedAt,
    t.launchUnanswered,
    t.pausing,
    t.pausedAt,
    t.resuming,
    t.relaunching,
    t.inPauseAll,
    t.comingIn,
    t.freshing,
    t.archivedAt,
    t.interruption,
    t.pickModel,
    t.pickEffort,
    t.takesRole,
    t.compactsForRole,
  ];

  /// [at] as the database keeps it: in UTC, to the millisecond.
  static DateTime? _stored(DateTime? at) => at == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          at.millisecondsSinceEpoch,
          isUtc: true,
        );
}
