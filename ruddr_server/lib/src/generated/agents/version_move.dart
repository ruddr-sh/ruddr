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

/// One move of a chat's agent onto a newer Claude Code or Codex (S147;
/// agents.md, Onto a new Claude Code or Codex), kept as its record's
/// version move goes: begun once it starts, over once it settled or was
/// kept failed. Its chat's line comes from it once it's over: "Now on
/// Claude Code 2.1.330", or "Couldn't move to Claude Code 2.1.330" with
/// why. The move itself is its agent's record's (AgentRecord.versionMoves).
abstract class VersionMove
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  VersionMove._({
    this.id,
    required this.chatId,
    required this.version,
    this.terminal,
    required this.startedAt,
    this.at,
    this.failure,
  });

  factory VersionMove({
    int? id,
    required int chatId,
    required String version,
    String? terminal,
    required DateTime startedAt,
    DateTime? at,
    String? failure,
  }) = _VersionMoveImpl;

  factory VersionMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return VersionMove(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      version: jsonSerialization['version'] as String,
      terminal: jsonSerialization['terminal'] as String?,
      startedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['startedAt'],
      ),
      at: jsonSerialization['at'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      failure: jsonSerialization['failure'] as String?,
    );
  }

  static final t = VersionMoveTable();

  static const db = VersionMoveRepository._();

  @override
  int? id;

  int chatId;

  /// The version its line names: the one its move launched, as its new
  /// terminal's label has it, until that terminal's own transcript names
  /// its own, then that one; the one it moves to while it's under way, and
  /// the one it couldn't move to, for one kept failed.
  String version;

  /// The terminal it came back on, by its hc address, whose own version
  /// the line takes once it's read; null while it's under way, and for one
  /// kept failed.
  String? terminal;

  /// When it began, its old terminal stopped for it, by the fleet's clock,
  /// in UTC, as its record keeps it.
  DateTime startedAt;

  /// When its agent came back on it, or couldn't, in UTC: the line's time.
  /// Null while it's under way.
  DateTime? at;

  /// Why its agent couldn't come back; null for one that came back, and
  /// while it's under way.
  String? failure;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [VersionMove]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  VersionMove copyWith({
    int? id,
    int? chatId,
    String? version,
    String? terminal,
    DateTime? startedAt,
    DateTime? at = const _is.$UndefinedDateTime(),
    String? failure,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'VersionMove',
      if (id != null) 'id': id,
      'chatId': chatId,
      'version': version,
      if (terminal != null) 'terminal': terminal,
      'startedAt': startedAt.toJson(),
      if (at != null) 'at': at?.toJson(),
      if (failure != null) 'failure': failure,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'VersionMove',
      if (id != null) 'id': id,
      'chatId': chatId,
      'version': version,
      if (terminal != null) 'terminal': terminal,
      'startedAt': startedAt.toJson(),
      if (at != null) 'at': at?.toJson(),
      if (failure != null) 'failure': failure,
    };
  }

  static VersionMoveInclude include() {
    return VersionMoveInclude._();
  }

  static VersionMoveIncludeList includeList({
    _is.WhereExpressionBuilder<VersionMoveTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    VersionMoveInclude? include,
  }) {
    return VersionMoveIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _VersionMoveImpl extends VersionMove {
  _VersionMoveImpl({
    int? id,
    required int chatId,
    required String version,
    String? terminal,
    required DateTime startedAt,
    DateTime? at,
    String? failure,
  }) : super._(
         id: id,
         chatId: chatId,
         version: version,
         terminal: terminal,
         startedAt: startedAt,
         at: at,
         failure: failure,
       );

  /// Returns a shallow copy of this [VersionMove]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  VersionMove copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? version,
    Object? terminal = _Undefined,
    DateTime? startedAt,
    DateTime? at = const _is.$UndefinedDateTime(),
    Object? failure = _Undefined,
  }) {
    return VersionMove(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      version: version ?? this.version,
      terminal: terminal is String? ? terminal : this.terminal,
      startedAt: startedAt ?? this.startedAt,
      at: at is _is.UndefinedSentinel ? this.at : at,
      failure: failure is String? ? failure : this.failure,
    );
  }
}

class VersionMoveUpdateTable extends _is.UpdateTable<VersionMoveTable> {
  VersionMoveUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> version(String value) => _is.ColumnValue(
    table.version,
    value,
  );

  _is.ColumnValue<String, String> terminal(String? value) => _is.ColumnValue(
    table.terminal,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> startedAt(DateTime value) =>
      _is.ColumnValue(
        table.startedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> at(DateTime? value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> failure(String? value) => _is.ColumnValue(
    table.failure,
    value,
  );
}

class VersionMoveTable extends _is.Table<int?> {
  VersionMoveTable({super.tableRelation}) : super(tableName: 'version_move') {
    updateTable = VersionMoveUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    version = _is.ColumnString(
      'version',
      this,
    );
    terminal = _is.ColumnString(
      'terminal',
      this,
    );
    startedAt = _is.ColumnDateTime(
      'startedAt',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    failure = _is.ColumnString(
      'failure',
      this,
    );
  }

  late final VersionMoveUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// The version its line names: the one its move launched, as its new
  /// terminal's label has it, until that terminal's own transcript names
  /// its own, then that one; the one it moves to while it's under way, and
  /// the one it couldn't move to, for one kept failed.
  late final _is.ColumnString version;

  /// The terminal it came back on, by its hc address, whose own version
  /// the line takes once it's read; null while it's under way, and for one
  /// kept failed.
  late final _is.ColumnString terminal;

  /// When it began, its old terminal stopped for it, by the fleet's clock,
  /// in UTC, as its record keeps it.
  late final _is.ColumnDateTime startedAt;

  /// When its agent came back on it, or couldn't, in UTC: the line's time.
  /// Null while it's under way.
  late final _is.ColumnDateTime at;

  /// Why its agent couldn't come back; null for one that came back, and
  /// while it's under way.
  late final _is.ColumnString failure;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    version,
    terminal,
    startedAt,
    at,
    failure,
  ];
}

class VersionMoveInclude extends _is.IncludeObject {
  VersionMoveInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => VersionMove.t;
}

class VersionMoveIncludeList extends _is.IncludeList {
  VersionMoveIncludeList._({
    _is.WhereExpressionBuilder<VersionMoveTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(VersionMove.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => VersionMove.t;
}

class VersionMoveRepository {
  const VersionMoveRepository._();

  /// Returns a list of [VersionMove]s matching the given query parameters.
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
  Future<List<VersionMove>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<VersionMoveTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<VersionMove>(
      where: where?.call(VersionMove.t),
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [VersionMove]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `VersionMove.t`.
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
  _ida.Stream<List<VersionMove>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<VersionMoveTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<VersionMove>(
      where: where?.call(VersionMove.t),
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [VersionMove] matching the given query parameters.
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
  Future<VersionMove?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<VersionMoveTable>? where,
    int? offset,
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<VersionMove>(
      where: where?.call(VersionMove.t),
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [VersionMove] by its [id] or null if no such row exists.
  Future<VersionMove?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<VersionMove>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [VersionMove]s in the list and returns the inserted rows.
  ///
  /// The returned [VersionMove]s will have their `id` fields set.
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
  Future<List<VersionMove>> insert(
    _is.DatabaseSession session,
    List<VersionMove> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<VersionMove>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [VersionMove] and returns the inserted row.
  ///
  /// The returned [VersionMove] will have its `id` field set.
  Future<VersionMove> insertRow(
    _is.DatabaseSession session,
    VersionMove row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<VersionMove>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [VersionMove]s in the list and returns the resulting rows.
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
  /// The returned [VersionMove]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<VersionMove>> upsert(
    _is.DatabaseSession session,
    List<VersionMove> rows, {
    required _is.ColumnSelections<VersionMoveTable> conflictColumns,
    _is.ColumnSelections<VersionMoveTable>? updateColumns,
    _is.WhereExpressionBuilder<VersionMoveTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<VersionMove>(
      rows,
      conflictColumns: conflictColumns(VersionMove.t),
      updateColumns: updateColumns?.call(VersionMove.t),
      updateWhere: updateWhere?.call(VersionMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [VersionMove] and returns the resulting row.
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
  /// The returned [VersionMove] will have its `id` field set.
  Future<VersionMove?> upsertRow(
    _is.DatabaseSession session,
    VersionMove row, {
    required _is.ColumnSelections<VersionMoveTable> conflictColumns,
    _is.ColumnSelections<VersionMoveTable>? updateColumns,
    _is.WhereExpressionBuilder<VersionMoveTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<VersionMove>(
      row,
      conflictColumns: conflictColumns(VersionMove.t),
      updateColumns: updateColumns?.call(VersionMove.t),
      updateWhere: updateWhere?.call(VersionMove.t),
      transaction: transaction,
    );
  }

  /// Updates all [VersionMove]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<VersionMove>> update(
    _is.DatabaseSession session,
    List<VersionMove> rows, {
    _is.ColumnSelections<VersionMoveTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<VersionMove>(
      rows,
      columns: columns?.call(VersionMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [VersionMove]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<VersionMove> updateRow(
    _is.DatabaseSession session,
    VersionMove row, {
    _is.ColumnSelections<VersionMoveTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<VersionMove>(
      row,
      columns: columns?.call(VersionMove.t),
      transaction: transaction,
    );
  }

  /// Updates a single [VersionMove] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<VersionMove?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<VersionMoveUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<VersionMove>(
      id,
      columnValues: columnValues(VersionMove.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [VersionMove]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<VersionMove>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<VersionMoveUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<VersionMoveTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<VersionMove>(
      columnValues: columnValues(VersionMove.t.updateTable),
      where: where(VersionMove.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [VersionMove]s in the list and returns the deleted rows.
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
  Future<List<VersionMove>> delete(
    _is.DatabaseSession session,
    List<VersionMove> rows, {
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<VersionMove>(
      rows,
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [VersionMove].
  Future<VersionMove> deleteRow(
    _is.DatabaseSession session,
    VersionMove row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<VersionMove>(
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
  Future<List<VersionMove>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<VersionMoveTable> where,
    _is.OrderByBuilder<VersionMoveTable>? orderBy,
    _is.OrderByListBuilder<VersionMoveTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<VersionMove>(
      where: where(VersionMove.t),
      orderBy: orderBy?.call(VersionMove.t),
      orderByList: orderByList?.call(VersionMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<VersionMoveTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<VersionMove>(
      where: where?.call(VersionMove.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [VersionMove] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<VersionMoveTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<VersionMove>(
      where: where(VersionMove.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
