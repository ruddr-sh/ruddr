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

/// A goal of a chat's that its agent met, and that only its agent's own store
/// says so of (S534; goals.md, The thread tells each step), as Codex's where
/// its script prints no answer of its goal tool's: its line in the chat's
/// thread, from the server's records, as that store holds the latest goal
/// alone. One its transcript says met has no row: its own line draws it.
abstract class MetGoal
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  MetGoal._({
    this.id,
    required this.chatId,
    required this.metAt,
    required this.at,
    this.durationMs,
    this.tokens,
  });

  factory MetGoal({
    int? id,
    required int chatId,
    required DateTime metAt,
    required DateTime at,
    int? durationMs,
    int? tokens,
  }) = _MetGoalImpl;

  factory MetGoal.fromJson(Map<String, dynamic> jsonSerialization) {
    return MetGoal(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      metAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['metAt']),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      durationMs: jsonSerialization['durationMs'] as int?,
      tokens: jsonSerialization['tokens'] as int?,
    );
  }

  static final t = MetGoalTable();

  static const db = MetGoalRepository._();

  @override
  int? id;

  int chatId;

  /// When its store says it was met, in UTC, which tells it from the chat's
  /// others.
  DateTime metAt;

  /// Its line's time, in UTC: the end of the turn that met it, or [metAt].
  DateTime at;

  /// How long its agent worked toward it, and its tokens, as its store
  /// counted them; null for what it doesn't tell.
  int? durationMs;

  int? tokens;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [MetGoal]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  MetGoal copyWith({
    int? id,
    int? chatId,
    DateTime? metAt,
    DateTime? at,
    int? durationMs,
    int? tokens,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MetGoal',
      if (id != null) 'id': id,
      'chatId': chatId,
      'metAt': metAt.toJson(),
      'at': at.toJson(),
      if (durationMs != null) 'durationMs': durationMs,
      if (tokens != null) 'tokens': tokens,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static MetGoalInclude include() {
    return MetGoalInclude._();
  }

  static MetGoalIncludeList includeList({
    _is.WhereExpressionBuilder<MetGoalTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    MetGoalInclude? include,
  }) {
    return MetGoalIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MetGoalImpl extends MetGoal {
  _MetGoalImpl({
    int? id,
    required int chatId,
    required DateTime metAt,
    required DateTime at,
    int? durationMs,
    int? tokens,
  }) : super._(
         id: id,
         chatId: chatId,
         metAt: metAt,
         at: at,
         durationMs: durationMs,
         tokens: tokens,
       );

  /// Returns a shallow copy of this [MetGoal]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  MetGoal copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? metAt,
    DateTime? at,
    Object? durationMs = _Undefined,
    Object? tokens = _Undefined,
  }) {
    return MetGoal(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      metAt: metAt ?? this.metAt,
      at: at ?? this.at,
      durationMs: durationMs is int? ? durationMs : this.durationMs,
      tokens: tokens is int? ? tokens : this.tokens,
    );
  }
}

class MetGoalUpdateTable extends _is.UpdateTable<MetGoalTable> {
  MetGoalUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> metAt(DateTime value) => _is.ColumnValue(
    table.metAt,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<int, int> durationMs(int? value) => _is.ColumnValue(
    table.durationMs,
    value,
  );

  _is.ColumnValue<int, int> tokens(int? value) => _is.ColumnValue(
    table.tokens,
    value,
  );
}

class MetGoalTable extends _is.Table<int?> {
  MetGoalTable({super.tableRelation}) : super(tableName: 'met_goal') {
    updateTable = MetGoalUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    metAt = _is.ColumnDateTime(
      'metAt',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    durationMs = _is.ColumnInt(
      'durationMs',
      this,
    );
    tokens = _is.ColumnInt(
      'tokens',
      this,
    );
  }

  late final MetGoalUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// When its store says it was met, in UTC, which tells it from the chat's
  /// others.
  late final _is.ColumnDateTime metAt;

  /// Its line's time, in UTC: the end of the turn that met it, or [metAt].
  late final _is.ColumnDateTime at;

  /// How long its agent worked toward it, and its tokens, as its store
  /// counted them; null for what it doesn't tell.
  late final _is.ColumnInt durationMs;

  late final _is.ColumnInt tokens;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    metAt,
    at,
    durationMs,
    tokens,
  ];
}

class MetGoalInclude extends _is.IncludeObject {
  MetGoalInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => MetGoal.t;
}

class MetGoalIncludeList extends _is.IncludeList {
  MetGoalIncludeList._({
    _is.WhereExpressionBuilder<MetGoalTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(MetGoal.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => MetGoal.t;
}

class MetGoalRepository {
  const MetGoalRepository._();

  /// Returns a list of [MetGoal]s matching the given query parameters.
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
  Future<List<MetGoal>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MetGoalTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<MetGoal>(
      where: where?.call(MetGoal.t),
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [MetGoal]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `MetGoal.t`.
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
  _ida.Stream<List<MetGoal>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MetGoalTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<MetGoal>(
      where: where?.call(MetGoal.t),
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [MetGoal] matching the given query parameters.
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
  Future<MetGoal?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MetGoalTable>? where,
    int? offset,
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<MetGoal>(
      where: where?.call(MetGoal.t),
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [MetGoal] by its [id] or null if no such row exists.
  Future<MetGoal?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<MetGoal>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [MetGoal]s in the list and returns the inserted rows.
  ///
  /// The returned [MetGoal]s will have their `id` fields set.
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
  Future<List<MetGoal>> insert(
    _is.DatabaseSession session,
    List<MetGoal> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<MetGoal>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [MetGoal] and returns the inserted row.
  ///
  /// The returned [MetGoal] will have its `id` field set.
  Future<MetGoal> insertRow(
    _is.DatabaseSession session,
    MetGoal row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<MetGoal>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [MetGoal]s in the list and returns the resulting rows.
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
  /// The returned [MetGoal]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MetGoal>> upsert(
    _is.DatabaseSession session,
    List<MetGoal> rows, {
    required _is.ColumnSelections<MetGoalTable> conflictColumns,
    _is.ColumnSelections<MetGoalTable>? updateColumns,
    _is.WhereExpressionBuilder<MetGoalTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<MetGoal>(
      rows,
      conflictColumns: conflictColumns(MetGoal.t),
      updateColumns: updateColumns?.call(MetGoal.t),
      updateWhere: updateWhere?.call(MetGoal.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [MetGoal] and returns the resulting row.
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
  /// The returned [MetGoal] will have its `id` field set.
  Future<MetGoal?> upsertRow(
    _is.DatabaseSession session,
    MetGoal row, {
    required _is.ColumnSelections<MetGoalTable> conflictColumns,
    _is.ColumnSelections<MetGoalTable>? updateColumns,
    _is.WhereExpressionBuilder<MetGoalTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<MetGoal>(
      row,
      conflictColumns: conflictColumns(MetGoal.t),
      updateColumns: updateColumns?.call(MetGoal.t),
      updateWhere: updateWhere?.call(MetGoal.t),
      transaction: transaction,
    );
  }

  /// Updates all [MetGoal]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MetGoal>> update(
    _is.DatabaseSession session,
    List<MetGoal> rows, {
    _is.ColumnSelections<MetGoalTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<MetGoal>(
      rows,
      columns: columns?.call(MetGoal.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [MetGoal]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<MetGoal> updateRow(
    _is.DatabaseSession session,
    MetGoal row, {
    _is.ColumnSelections<MetGoalTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<MetGoal>(
      row,
      columns: columns?.call(MetGoal.t),
      transaction: transaction,
    );
  }

  /// Updates a single [MetGoal] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<MetGoal?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<MetGoalUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<MetGoal>(
      id,
      columnValues: columnValues(MetGoal.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [MetGoal]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MetGoal>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<MetGoalUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<MetGoalTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<MetGoal>(
      columnValues: columnValues(MetGoal.t.updateTable),
      where: where(MetGoal.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [MetGoal]s in the list and returns the deleted rows.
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
  Future<List<MetGoal>> delete(
    _is.DatabaseSession session,
    List<MetGoal> rows, {
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<MetGoal>(
      rows,
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [MetGoal].
  Future<MetGoal> deleteRow(
    _is.DatabaseSession session,
    MetGoal row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<MetGoal>(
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
  Future<List<MetGoal>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MetGoalTable> where,
    _is.OrderByBuilder<MetGoalTable>? orderBy,
    _is.OrderByListBuilder<MetGoalTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<MetGoal>(
      where: where(MetGoal.t),
      orderBy: orderBy?.call(MetGoal.t),
      orderByList: orderByList?.call(MetGoal.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MetGoalTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<MetGoal>(
      where: where?.call(MetGoal.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [MetGoal] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MetGoalTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<MetGoal>(
      where: where(MetGoal.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
