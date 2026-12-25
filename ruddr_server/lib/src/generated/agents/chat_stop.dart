/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:serverpod/serverpod.dart' as _is;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/agent_stop.dart' as _idkavrtn;
import '../chats/interruption_cause.dart' as _ip0x67ji;

/// One stop of a chat's agent (S747; chat.md): from when it began until it
/// went on, so that its line stands in its chat on every device, and after
/// a restart. Its record's store writes it with the move that begins or
/// ends it (ChatStops), as a compaction's is; where a stop stands is its
/// record's alone. One that turned into another before its agent went on, as
/// an error whose program then exited, is one stop, by its last reason. A
/// clean end, its program's own exit with code 0, is over as it comes. Any
/// other over at once leaves no row. A row with no content.
abstract class ChatStop
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatStop._({
    this.id,
    required this.chatId,
    this.kind,
    this.cause,
    this.model,
    required this.agentKind,
    this.startLimitSeconds,
    required this.at,
    this.wentAt,
  });

  factory ChatStop({
    int? id,
    required int chatId,
    _idkavrtn.AgentStop? kind,
    _ip0x67ji.InterruptionCause? cause,
    String? model,
    required _i36msw6e.AgentKind agentKind,
    int? startLimitSeconds,
    required DateTime at,
    DateTime? wentAt,
  }) = _ChatStopImpl;

  factory ChatStop.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatStop(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      kind: jsonSerialization['kind'] == null
          ? null
          : _idkavrtn.AgentStop.fromJson((jsonSerialization['kind'] as String)),
      cause: jsonSerialization['cause'] == null
          ? null
          : _ip0x67ji.InterruptionCause.fromJson(
              (jsonSerialization['cause'] as String),
            ),
      model: jsonSerialization['model'] as String?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      startLimitSeconds: jsonSerialization['startLimitSeconds'] as int?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      wentAt: jsonSerialization['wentAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wentAt']),
    );
  }

  static final t = ChatStopTable();

  static const db = ChatStopRepository._();

  @override
  int? id;

  int chatId;

  /// Why it stopped, as its chat's row said it; null for one its [cause]
  /// says.
  _idkavrtn.AgentStop? kind;

  /// The interruption that waited for you, for a model its plan leaves
  /// out (S506); null for a stop of its [kind]. A lost connection's or a
  /// capacity's has its run's line instead (ChatLostConnection).
  _ip0x67ji.InterruptionCause? cause;

  /// That model, as the agent names it; null where it named none.
  String? model;

  /// The agent that stopped, which its chat may have moved from since
  /// (S650).
  _i36msw6e.AgentKind agentKind;

  /// How long its start was given, in seconds, for one that told nothing
  /// (S677); null otherwise.
  int? startLimitSeconds;

  /// When it began, in UTC: its line's time.
  DateTime at;

  /// When its agent went on, or its stop was over otherwise, in UTC, as a
  /// clean end is when it ended; null while it stands, its card its row's.
  DateTime? wentAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatStop]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatStop copyWith({
    int? id,
    int? chatId,
    _idkavrtn.AgentStop? kind,
    _ip0x67ji.InterruptionCause? cause,
    String? model,
    _i36msw6e.AgentKind? agentKind,
    int? startLimitSeconds,
    DateTime? at,
    DateTime? wentAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatStop',
      if (id != null) 'id': id,
      'chatId': chatId,
      if (kind != null) 'kind': kind?.toJson(),
      if (cause != null) 'cause': cause?.toJson(),
      if (model != null) 'model': model,
      'agentKind': agentKind.toJson(),
      if (startLimitSeconds != null) 'startLimitSeconds': startLimitSeconds,
      'at': at.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChatStopInclude include() {
    return ChatStopInclude._();
  }

  static ChatStopIncludeList includeList({
    _is.WhereExpressionBuilder<ChatStopTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    ChatStopInclude? include,
  }) {
    return ChatStopIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatStopImpl extends ChatStop {
  _ChatStopImpl({
    int? id,
    required int chatId,
    _idkavrtn.AgentStop? kind,
    _ip0x67ji.InterruptionCause? cause,
    String? model,
    required _i36msw6e.AgentKind agentKind,
    int? startLimitSeconds,
    required DateTime at,
    DateTime? wentAt,
  }) : super._(
         id: id,
         chatId: chatId,
         kind: kind,
         cause: cause,
         model: model,
         agentKind: agentKind,
         startLimitSeconds: startLimitSeconds,
         at: at,
         wentAt: wentAt,
       );

  /// Returns a shallow copy of this [ChatStop]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatStop copyWith({
    Object? id = _Undefined,
    int? chatId,
    Object? kind = _Undefined,
    Object? cause = _Undefined,
    Object? model = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    Object? startLimitSeconds = _Undefined,
    DateTime? at,
    DateTime? wentAt = const _is.$UndefinedDateTime(),
  }) {
    return ChatStop(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      kind: kind is _idkavrtn.AgentStop? ? kind : this.kind,
      cause: cause is _ip0x67ji.InterruptionCause? ? cause : this.cause,
      model: model is String? ? model : this.model,
      agentKind: agentKind ?? this.agentKind,
      startLimitSeconds: startLimitSeconds is int?
          ? startLimitSeconds
          : this.startLimitSeconds,
      at: at ?? this.at,
      wentAt: wentAt is _is.UndefinedSentinel ? this.wentAt : wentAt,
    );
  }
}

class ChatStopUpdateTable extends _is.UpdateTable<ChatStopTable> {
  ChatStopUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_idkavrtn.AgentStop, _idkavrtn.AgentStop> kind(
    _idkavrtn.AgentStop? value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<_ip0x67ji.InterruptionCause, _ip0x67ji.InterruptionCause>
  cause(_ip0x67ji.InterruptionCause? value) => _is.ColumnValue(
    table.cause,
    value,
  );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> agentKind(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.agentKind,
    value,
  );

  _is.ColumnValue<int, int> startLimitSeconds(int? value) => _is.ColumnValue(
    table.startLimitSeconds,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> wentAt(DateTime? value) =>
      _is.ColumnValue(
        table.wentAt,
        value,
      );
}

class ChatStopTable extends _is.Table<int?> {
  ChatStopTable({super.tableRelation}) : super(tableName: 'chat_stop') {
    updateTable = ChatStopUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    cause = _is.ColumnEnum(
      'cause',
      this,
      _is.EnumSerialization.byName,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    agentKind = _is.ColumnEnum(
      'agentKind',
      this,
      _is.EnumSerialization.byName,
    );
    startLimitSeconds = _is.ColumnInt(
      'startLimitSeconds',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    wentAt = _is.ColumnDateTime(
      'wentAt',
      this,
    );
  }

  late final ChatStopUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// Why it stopped, as its chat's row said it; null for one its [cause]
  /// says.
  late final _is.ColumnEnum<_idkavrtn.AgentStop> kind;

  /// The interruption that waited for you, for a model its plan leaves
  /// out (S506); null for a stop of its [kind]. A lost connection's or a
  /// capacity's has its run's line instead (ChatLostConnection).
  late final _is.ColumnEnum<_ip0x67ji.InterruptionCause> cause;

  /// That model, as the agent names it; null where it named none.
  late final _is.ColumnString model;

  /// The agent that stopped, which its chat may have moved from since
  /// (S650).
  late final _is.ColumnEnum<_i36msw6e.AgentKind> agentKind;

  /// How long its start was given, in seconds, for one that told nothing
  /// (S677); null otherwise.
  late final _is.ColumnInt startLimitSeconds;

  /// When it began, in UTC: its line's time.
  late final _is.ColumnDateTime at;

  /// When its agent went on, or its stop was over otherwise, in UTC, as a
  /// clean end is when it ended; null while it stands, its card its row's.
  late final _is.ColumnDateTime wentAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    kind,
    cause,
    model,
    agentKind,
    startLimitSeconds,
    at,
    wentAt,
  ];
}

class ChatStopInclude extends _is.IncludeObject {
  ChatStopInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatStop.t;
}

class ChatStopIncludeList extends _is.IncludeList {
  ChatStopIncludeList._({
    _is.WhereExpressionBuilder<ChatStopTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatStop.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatStop.t;
}

class ChatStopRepository {
  const ChatStopRepository._();

  /// Returns a list of [ChatStop]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<ChatStop>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatStopTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatStop>(
      where: where?.call(ChatStop.t),
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatStop]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `ChatStop.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<ChatStop>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatStopTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatStop>(
      where: where?.call(ChatStop.t),
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatStop] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<ChatStop?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatStopTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatStop>(
      where: where?.call(ChatStop.t),
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatStop] by its [id] or null if no such row exists.
  Future<ChatStop?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatStop>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatStop]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatStop]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatStop>> insert(
    _is.DatabaseSession session,
    List<ChatStop> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatStop>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatStop] and returns the inserted row.
  ///
  /// The returned [ChatStop] will have its `id` field set.
  Future<ChatStop> insertRow(
    _is.DatabaseSession session,
    ChatStop row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatStop>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatStop]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [ChatStop]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatStop>> upsert(
    _is.DatabaseSession session,
    List<ChatStop> rows, {
    required _is.ColumnSelections<ChatStopTable> conflictColumns,
    _is.ColumnSelections<ChatStopTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatStopTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatStop>(
      rows,
      conflictColumns: conflictColumns(ChatStop.t),
      updateColumns: updateColumns?.call(ChatStop.t),
      updateWhere: updateWhere?.call(ChatStop.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatStop] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [ChatStop] will have its `id` field set.
  Future<ChatStop?> upsertRow(
    _is.DatabaseSession session,
    ChatStop row, {
    required _is.ColumnSelections<ChatStopTable> conflictColumns,
    _is.ColumnSelections<ChatStopTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatStopTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatStop>(
      row,
      conflictColumns: conflictColumns(ChatStop.t),
      updateColumns: updateColumns?.call(ChatStop.t),
      updateWhere: updateWhere?.call(ChatStop.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatStop]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatStop>> update(
    _is.DatabaseSession session,
    List<ChatStop> rows, {
    _is.ColumnSelections<ChatStopTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatStop>(
      rows,
      columns: columns?.call(ChatStop.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatStop]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatStop> updateRow(
    _is.DatabaseSession session,
    ChatStop row, {
    _is.ColumnSelections<ChatStopTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatStop>(
      row,
      columns: columns?.call(ChatStop.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatStop] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatStop?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatStopUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatStop>(
      id,
      columnValues: columnValues(ChatStop.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatStop]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatStop>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatStopUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatStopTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatStop>(
      columnValues: columnValues(ChatStop.t.updateTable),
      where: where(ChatStop.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatStop]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatStop>> delete(
    _is.DatabaseSession session,
    List<ChatStop> rows, {
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatStop>(
      rows,
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatStop].
  Future<ChatStop> deleteRow(
    _is.DatabaseSession session,
    ChatStop row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatStop>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatStop>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatStopTable> where,
    _is.OrderByBuilder<ChatStopTable>? orderBy,
    _is.OrderByListBuilder<ChatStopTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatStop>(
      where: where(ChatStop.t),
      orderBy: orderBy?.call(ChatStop.t),
      orderByList: orderByList?.call(ChatStop.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatStopTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatStop>(
      where: where?.call(ChatStop.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatStop] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatStopTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatStop>(
      where: where(ChatStop.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
