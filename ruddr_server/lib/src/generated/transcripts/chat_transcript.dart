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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../transcripts/transcript_part.dart' as _i3wa47jm;

/// One transcript a chat's agent wrote (SPEC §9.1): a session it started,
/// resumed, cleared into or compacted, from its `ruddr.s.<session>` label.
abstract class ChatTranscript
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatTranscript._({
    this.id,
    required this.chatId,
    required this.sessionId,
    required this.path,
    required this.source,
    required this.at,
    this.agent,
    this.parts,
  });

  factory ChatTranscript({
    int? id,
    required int chatId,
    required String sessionId,
    required String path,
    required String source,
    required DateTime at,
    _i36msw6e.AgentKind? agent,
    List<_i3wa47jm.TranscriptPart>? parts,
  }) = _ChatTranscriptImpl;

  factory ChatTranscript.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatTranscript(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      sessionId: jsonSerialization['sessionId'] as String,
      path: jsonSerialization['path'] as String,
      source: jsonSerialization['source'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      agent: jsonSerialization['agent'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['agent'] as String),
            ),
      parts: jsonSerialization['parts'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_i3wa47jm.TranscriptPart>>(
              jsonSerialization['parts'],
            ),
    );
  }

  static final t = ChatTranscriptTable();

  static const db = ChatTranscriptRepository._();

  @override
  int? id;

  int chatId;

  String sessionId;

  String path;

  /// startup, resume, clear or compact, as the hook saw it.
  String source;

  /// When the hook last labelled it; the chat's transcripts go in this
  /// order, the newest last.
  DateTime at;

  /// The agent that wrote it, its terminal's as its row was made (S648):
  /// each reader of its lines reads them as that agent's. None on a row
  /// made before rows named theirs, which reads as its chat's agent.
  _i36msw6e.AgentKind? agent;

  /// Its parts, oldest first, where its session went on after another of
  /// its chat's transcripts (S648): the chat shows each in its place among
  /// them by its time, as what was said came. None for a transcript shown
  /// whole in its own place, by [at].
  List<_i3wa47jm.TranscriptPart>? parts;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatTranscript]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatTranscript copyWith({
    int? id,
    int? chatId,
    String? sessionId,
    String? path,
    String? source,
    DateTime? at,
    _i36msw6e.AgentKind? agent,
    List<_i3wa47jm.TranscriptPart>? parts =
        const _is.$UndefinedList<_i3wa47jm.TranscriptPart>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatTranscript',
      if (id != null) 'id': id,
      'chatId': chatId,
      'sessionId': sessionId,
      'path': path,
      'source': source,
      'at': at.toJson(),
      if (agent != null) 'agent': agent?.toJson(),
      if (parts != null) 'parts': parts?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatTranscript',
      if (id != null) 'id': id,
      'chatId': chatId,
      'sessionId': sessionId,
      'path': path,
      'source': source,
      'at': at.toJson(),
    };
  }

  static ChatTranscriptInclude include() {
    return ChatTranscriptInclude._();
  }

  static ChatTranscriptIncludeList includeList({
    _is.WhereExpressionBuilder<ChatTranscriptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    ChatTranscriptInclude? include,
  }) {
    return ChatTranscriptIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatTranscriptImpl extends ChatTranscript {
  _ChatTranscriptImpl({
    int? id,
    required int chatId,
    required String sessionId,
    required String path,
    required String source,
    required DateTime at,
    _i36msw6e.AgentKind? agent,
    List<_i3wa47jm.TranscriptPart>? parts,
  }) : super._(
         id: id,
         chatId: chatId,
         sessionId: sessionId,
         path: path,
         source: source,
         at: at,
         agent: agent,
         parts: parts,
       );

  /// Returns a shallow copy of this [ChatTranscript]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatTranscript copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? sessionId,
    String? path,
    String? source,
    DateTime? at,
    Object? agent = _Undefined,
    List<_i3wa47jm.TranscriptPart>? parts =
        const _is.$UndefinedList<_i3wa47jm.TranscriptPart>(),
  }) {
    return ChatTranscript(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      sessionId: sessionId ?? this.sessionId,
      path: path ?? this.path,
      source: source ?? this.source,
      at: at ?? this.at,
      agent: agent is _i36msw6e.AgentKind? ? agent : this.agent,
      parts: parts is _is.UndefinedSentinel
          ? this.parts?.map((e0) => e0.copyWith()).toList()
          : parts,
    );
  }
}

class ChatTranscriptUpdateTable extends _is.UpdateTable<ChatTranscriptTable> {
  ChatTranscriptUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> sessionId(String value) => _is.ColumnValue(
    table.sessionId,
    value,
  );

  _is.ColumnValue<String, String> path(String value) => _is.ColumnValue(
    table.path,
    value,
  );

  _is.ColumnValue<String, String> source(String value) => _is.ColumnValue(
    table.source,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> agent(
    _i36msw6e.AgentKind? value,
  ) => _is.ColumnValue(
    table.agent,
    value,
  );

  _is.ColumnValue<
    List<_i3wa47jm.TranscriptPart>,
    List<_i3wa47jm.TranscriptPart>
  >
  parts(List<_i3wa47jm.TranscriptPart>? value) => _is.ColumnValue(
    table.parts,
    value,
  );
}

class ChatTranscriptTable extends _is.Table<int?> {
  ChatTranscriptTable({super.tableRelation})
    : super(tableName: 'chat_transcript') {
    updateTable = ChatTranscriptUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    sessionId = _is.ColumnString(
      'sessionId',
      this,
    );
    path = _is.ColumnString(
      'path',
      this,
    );
    source = _is.ColumnString(
      'source',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    agent = _is.ColumnEnum(
      'agent',
      this,
      _is.EnumSerialization.byName,
    );
    parts = _is.ColumnSerializable<List<_i3wa47jm.TranscriptPart>>(
      'parts',
      this,
    );
  }

  late final ChatTranscriptUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnString sessionId;

  late final _is.ColumnString path;

  /// startup, resume, clear or compact, as the hook saw it.
  late final _is.ColumnString source;

  /// When the hook last labelled it; the chat's transcripts go in this
  /// order, the newest last.
  late final _is.ColumnDateTime at;

  /// The agent that wrote it, its terminal's as its row was made (S648):
  /// each reader of its lines reads them as that agent's. None on a row
  /// made before rows named theirs, which reads as its chat's agent.
  late final _is.ColumnEnum<_i36msw6e.AgentKind> agent;

  /// Its parts, oldest first, where its session went on after another of
  /// its chat's transcripts (S648): the chat shows each in its place among
  /// them by its time, as what was said came. None for a transcript shown
  /// whole in its own place, by [at].
  late final _is.ColumnSerializable<List<_i3wa47jm.TranscriptPart>> parts;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    sessionId,
    path,
    source,
    at,
    agent,
    parts,
  ];
}

class ChatTranscriptInclude extends _is.IncludeObject {
  ChatTranscriptInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatTranscript.t;
}

class ChatTranscriptIncludeList extends _is.IncludeList {
  ChatTranscriptIncludeList._({
    _is.WhereExpressionBuilder<ChatTranscriptTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatTranscript.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatTranscript.t;
}

class ChatTranscriptRepository {
  const ChatTranscriptRepository._();

  /// Returns a list of [ChatTranscript]s matching the given query parameters.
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
  Future<List<ChatTranscript>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTranscriptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatTranscript>(
      where: where?.call(ChatTranscript.t),
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatTranscript]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatTranscript.t`.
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
  _ida.Stream<List<ChatTranscript>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTranscriptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatTranscript>(
      where: where?.call(ChatTranscript.t),
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatTranscript] matching the given query parameters.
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
  Future<ChatTranscript?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTranscriptTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatTranscript>(
      where: where?.call(ChatTranscript.t),
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatTranscript] by its [id] or null if no such row exists.
  Future<ChatTranscript?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatTranscript>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatTranscript]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatTranscript]s will have their `id` fields set.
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
  Future<List<ChatTranscript>> insert(
    _is.DatabaseSession session,
    List<ChatTranscript> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatTranscript>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatTranscript] and returns the inserted row.
  ///
  /// The returned [ChatTranscript] will have its `id` field set.
  Future<ChatTranscript> insertRow(
    _is.DatabaseSession session,
    ChatTranscript row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatTranscript>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatTranscript]s in the list and returns the resulting rows.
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
  /// The returned [ChatTranscript]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatTranscript>> upsert(
    _is.DatabaseSession session,
    List<ChatTranscript> rows, {
    required _is.ColumnSelections<ChatTranscriptTable> conflictColumns,
    _is.ColumnSelections<ChatTranscriptTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatTranscriptTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatTranscript>(
      rows,
      conflictColumns: conflictColumns(ChatTranscript.t),
      updateColumns: updateColumns?.call(ChatTranscript.t),
      updateWhere: updateWhere?.call(ChatTranscript.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatTranscript] and returns the resulting row.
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
  /// The returned [ChatTranscript] will have its `id` field set.
  Future<ChatTranscript?> upsertRow(
    _is.DatabaseSession session,
    ChatTranscript row, {
    required _is.ColumnSelections<ChatTranscriptTable> conflictColumns,
    _is.ColumnSelections<ChatTranscriptTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatTranscriptTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatTranscript>(
      row,
      conflictColumns: conflictColumns(ChatTranscript.t),
      updateColumns: updateColumns?.call(ChatTranscript.t),
      updateWhere: updateWhere?.call(ChatTranscript.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatTranscript]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatTranscript>> update(
    _is.DatabaseSession session,
    List<ChatTranscript> rows, {
    _is.ColumnSelections<ChatTranscriptTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatTranscript>(
      rows,
      columns: columns?.call(ChatTranscript.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatTranscript]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatTranscript> updateRow(
    _is.DatabaseSession session,
    ChatTranscript row, {
    _is.ColumnSelections<ChatTranscriptTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatTranscript>(
      row,
      columns: columns?.call(ChatTranscript.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatTranscript] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatTranscript?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatTranscriptUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatTranscript>(
      id,
      columnValues: columnValues(ChatTranscript.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatTranscript]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatTranscript>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatTranscriptUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatTranscriptTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatTranscript>(
      columnValues: columnValues(ChatTranscript.t.updateTable),
      where: where(ChatTranscript.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatTranscript]s in the list and returns the deleted rows.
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
  Future<List<ChatTranscript>> delete(
    _is.DatabaseSession session,
    List<ChatTranscript> rows, {
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatTranscript>(
      rows,
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatTranscript].
  Future<ChatTranscript> deleteRow(
    _is.DatabaseSession session,
    ChatTranscript row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatTranscript>(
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
  Future<List<ChatTranscript>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatTranscriptTable> where,
    _is.OrderByBuilder<ChatTranscriptTable>? orderBy,
    _is.OrderByListBuilder<ChatTranscriptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatTranscript>(
      where: where(ChatTranscript.t),
      orderBy: orderBy?.call(ChatTranscript.t),
      orderByList: orderByList?.call(ChatTranscript.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatTranscriptTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatTranscript>(
      where: where?.call(ChatTranscript.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatTranscript] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatTranscriptTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatTranscript>(
      where: where(ChatTranscript.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
