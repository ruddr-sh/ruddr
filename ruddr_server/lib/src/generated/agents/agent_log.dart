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

/// One row of an agent's log (S156, S167): a move that wrote its chat's
/// state, with who asked it and why, when, and where the agent stood
/// before and after it, as its record reads ([AgentStand]: `starting`,
/// `running`, `pausing` and the rest). Kept while its chat is, and gone
/// with what else is kept beside a chat you delete. Server-only: no device
/// reads it. Written many at a time, within a second or so of their moves
/// (S811; AgentRows): a server that crashes loses the last second's.
abstract class AgentLog
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  AgentLog._({
    this.id,
    required this.chatId,
    required this.move,
    required this.who,
    required this.why,
    required this.at,
    this.fromState,
    required this.toState,
  });

  factory AgentLog({
    int? id,
    required int chatId,
    required String move,
    required String who,
    required String why,
    required DateTime at,
    String? fromState,
    required String toState,
  }) = _AgentLogImpl;

  factory AgentLog.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentLog(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      move: jsonSerialization['move'] as String,
      who: jsonSerialization['who'] as String,
      why: jsonSerialization['why'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      fromState: jsonSerialization['fromState'] as String?,
      toState: jsonSerialization['toState'] as String,
    );
  }

  static final t = AgentLogTable();

  static const db = AgentLogRepository._();

  @override
  int? id;

  int chatId;

  /// The move, as `pause` or `launched`.
  String move;

  /// Who asked it ([Asker]): `you`, `server`, `agent` or `hc`.
  String who;

  /// Why, in a few words.
  String why;

  /// When, in UTC.
  DateTime at;

  /// Where it stood before: null for its first move.
  String? fromState;

  /// Where it stood after.
  String toState;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AgentLog]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AgentLog copyWith({
    int? id,
    int? chatId,
    String? move,
    String? who,
    String? why,
    DateTime? at,
    String? fromState,
    String? toState,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentLog',
      if (id != null) 'id': id,
      'chatId': chatId,
      'move': move,
      'who': who,
      'why': why,
      'at': at.toJson(),
      if (fromState != null) 'fromState': fromState,
      'toState': toState,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AgentLogInclude include() {
    return AgentLogInclude._();
  }

  static AgentLogIncludeList includeList({
    _is.WhereExpressionBuilder<AgentLogTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    AgentLogInclude? include,
  }) {
    return AgentLogIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentLogImpl extends AgentLog {
  _AgentLogImpl({
    int? id,
    required int chatId,
    required String move,
    required String who,
    required String why,
    required DateTime at,
    String? fromState,
    required String toState,
  }) : super._(
         id: id,
         chatId: chatId,
         move: move,
         who: who,
         why: why,
         at: at,
         fromState: fromState,
         toState: toState,
       );

  /// Returns a shallow copy of this [AgentLog]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AgentLog copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? move,
    String? who,
    String? why,
    DateTime? at,
    Object? fromState = _Undefined,
    String? toState,
  }) {
    return AgentLog(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      move: move ?? this.move,
      who: who ?? this.who,
      why: why ?? this.why,
      at: at ?? this.at,
      fromState: fromState is String? ? fromState : this.fromState,
      toState: toState ?? this.toState,
    );
  }
}

class AgentLogUpdateTable extends _is.UpdateTable<AgentLogTable> {
  AgentLogUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> move(String value) => _is.ColumnValue(
    table.move,
    value,
  );

  _is.ColumnValue<String, String> who(String value) => _is.ColumnValue(
    table.who,
    value,
  );

  _is.ColumnValue<String, String> why(String value) => _is.ColumnValue(
    table.why,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> fromState(String? value) => _is.ColumnValue(
    table.fromState,
    value,
  );

  _is.ColumnValue<String, String> toState(String value) => _is.ColumnValue(
    table.toState,
    value,
  );
}

class AgentLogTable extends _is.Table<int?> {
  AgentLogTable({super.tableRelation}) : super(tableName: 'agent_log') {
    updateTable = AgentLogUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    move = _is.ColumnString(
      'move',
      this,
    );
    who = _is.ColumnString(
      'who',
      this,
    );
    why = _is.ColumnString(
      'why',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    fromState = _is.ColumnString(
      'fromState',
      this,
    );
    toState = _is.ColumnString(
      'toState',
      this,
    );
  }

  late final AgentLogUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// The move, as `pause` or `launched`.
  late final _is.ColumnString move;

  /// Who asked it ([Asker]): `you`, `server`, `agent` or `hc`.
  late final _is.ColumnString who;

  /// Why, in a few words.
  late final _is.ColumnString why;

  /// When, in UTC.
  late final _is.ColumnDateTime at;

  /// Where it stood before: null for its first move.
  late final _is.ColumnString fromState;

  /// Where it stood after.
  late final _is.ColumnString toState;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    move,
    who,
    why,
    at,
    fromState,
    toState,
  ];
}

class AgentLogInclude extends _is.IncludeObject {
  AgentLogInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => AgentLog.t;
}

class AgentLogIncludeList extends _is.IncludeList {
  AgentLogIncludeList._({
    _is.WhereExpressionBuilder<AgentLogTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AgentLog.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AgentLog.t;
}

class AgentLogRepository {
  const AgentLogRepository._();

  /// Returns a list of [AgentLog]s matching the given query parameters.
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
  Future<List<AgentLog>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentLogTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AgentLog>(
      where: where?.call(AgentLog.t),
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [AgentLog]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `AgentLog.t`.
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
  _ida.Stream<List<AgentLog>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentLogTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<AgentLog>(
      where: where?.call(AgentLog.t),
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [AgentLog] matching the given query parameters.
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
  Future<AgentLog?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentLogTable>? where,
    int? offset,
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AgentLog>(
      where: where?.call(AgentLog.t),
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AgentLog] by its [id] or null if no such row exists.
  Future<AgentLog?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AgentLog>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AgentLog]s in the list and returns the inserted rows.
  ///
  /// The returned [AgentLog]s will have their `id` fields set.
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
  Future<List<AgentLog>> insert(
    _is.DatabaseSession session,
    List<AgentLog> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AgentLog>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AgentLog] and returns the inserted row.
  ///
  /// The returned [AgentLog] will have its `id` field set.
  Future<AgentLog> insertRow(
    _is.DatabaseSession session,
    AgentLog row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AgentLog>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [AgentLog]s in the list and returns the resulting rows.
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
  /// The returned [AgentLog]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AgentLog>> upsert(
    _is.DatabaseSession session,
    List<AgentLog> rows, {
    required _is.ColumnSelections<AgentLogTable> conflictColumns,
    _is.ColumnSelections<AgentLogTable>? updateColumns,
    _is.WhereExpressionBuilder<AgentLogTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AgentLog>(
      rows,
      conflictColumns: conflictColumns(AgentLog.t),
      updateColumns: updateColumns?.call(AgentLog.t),
      updateWhere: updateWhere?.call(AgentLog.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AgentLog] and returns the resulting row.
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
  /// The returned [AgentLog] will have its `id` field set.
  Future<AgentLog?> upsertRow(
    _is.DatabaseSession session,
    AgentLog row, {
    required _is.ColumnSelections<AgentLogTable> conflictColumns,
    _is.ColumnSelections<AgentLogTable>? updateColumns,
    _is.WhereExpressionBuilder<AgentLogTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AgentLog>(
      row,
      conflictColumns: conflictColumns(AgentLog.t),
      updateColumns: updateColumns?.call(AgentLog.t),
      updateWhere: updateWhere?.call(AgentLog.t),
      transaction: transaction,
    );
  }

  /// Updates all [AgentLog]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AgentLog>> update(
    _is.DatabaseSession session,
    List<AgentLog> rows, {
    _is.ColumnSelections<AgentLogTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AgentLog>(
      rows,
      columns: columns?.call(AgentLog.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AgentLog]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AgentLog> updateRow(
    _is.DatabaseSession session,
    AgentLog row, {
    _is.ColumnSelections<AgentLogTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AgentLog>(
      row,
      columns: columns?.call(AgentLog.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AgentLog] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AgentLog?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AgentLogUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AgentLog>(
      id,
      columnValues: columnValues(AgentLog.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AgentLog]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AgentLog>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AgentLogUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<AgentLogTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AgentLog>(
      columnValues: columnValues(AgentLog.t.updateTable),
      where: where(AgentLog.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AgentLog]s in the list and returns the deleted rows.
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
  Future<List<AgentLog>> delete(
    _is.DatabaseSession session,
    List<AgentLog> rows, {
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AgentLog>(
      rows,
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AgentLog].
  Future<AgentLog> deleteRow(
    _is.DatabaseSession session,
    AgentLog row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AgentLog>(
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
  Future<List<AgentLog>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AgentLogTable> where,
    _is.OrderByBuilder<AgentLogTable>? orderBy,
    _is.OrderByListBuilder<AgentLogTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AgentLog>(
      where: where(AgentLog.t),
      orderBy: orderBy?.call(AgentLog.t),
      orderByList: orderByList?.call(AgentLog.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentLogTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AgentLog>(
      where: where?.call(AgentLog.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AgentLog] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AgentLogTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AgentLog>(
      where: where(AgentLog.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
