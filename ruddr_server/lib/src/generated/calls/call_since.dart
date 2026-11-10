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

/// When the server first made calls (S51), its one row written at that
/// start: what came before it never calls.
abstract class CallSince
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  CallSince._({
    this.id,
    required this.at,
  });

  factory CallSince({
    int? id,
    required DateTime at,
  }) = _CallSinceImpl;

  factory CallSince.fromJson(Map<String, dynamic> jsonSerialization) {
    return CallSince(
      id: jsonSerialization['id'] as int?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  static final t = CallSinceTable();

  static const db = CallSinceRepository._();

  @override
  int? id;

  DateTime at;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [CallSince]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  CallSince copyWith({
    int? id,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CallSince',
      if (id != null) 'id': id,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CallSince',
      if (id != null) 'id': id,
      'at': at.toJson(),
    };
  }

  static CallSinceInclude include() {
    return CallSinceInclude._();
  }

  static CallSinceIncludeList includeList({
    _is.WhereExpressionBuilder<CallSinceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    CallSinceInclude? include,
  }) {
    return CallSinceIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CallSinceImpl extends CallSince {
  _CallSinceImpl({
    int? id,
    required DateTime at,
  }) : super._(
         id: id,
         at: at,
       );

  /// Returns a shallow copy of this [CallSince]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  CallSince copyWith({
    Object? id = _Undefined,
    DateTime? at,
  }) {
    return CallSince(
      id: id is int? ? id : this.id,
      at: at ?? this.at,
    );
  }
}

class CallSinceUpdateTable extends _is.UpdateTable<CallSinceTable> {
  CallSinceUpdateTable(super.table);

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );
}

class CallSinceTable extends _is.Table<int?> {
  CallSinceTable({super.tableRelation}) : super(tableName: 'call_since') {
    updateTable = CallSinceUpdateTable(this);
    at = _is.ColumnDateTime(
      'at',
      this,
    );
  }

  late final CallSinceUpdateTable updateTable;

  late final _is.ColumnDateTime at;

  @override
  List<_is.Column> get columns => [
    id,
    at,
  ];
}

class CallSinceInclude extends _is.IncludeObject {
  CallSinceInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => CallSince.t;
}

class CallSinceIncludeList extends _is.IncludeList {
  CallSinceIncludeList._({
    _is.WhereExpressionBuilder<CallSinceTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(CallSince.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => CallSince.t;
}

class CallSinceRepository {
  const CallSinceRepository._();

  /// Returns a list of [CallSince]s matching the given query parameters.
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
  Future<List<CallSince>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallSinceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<CallSince>(
      where: where?.call(CallSince.t),
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [CallSince]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `CallSince.t`.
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
  _ida.Stream<List<CallSince>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallSinceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<CallSince>(
      where: where?.call(CallSince.t),
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [CallSince] matching the given query parameters.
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
  Future<CallSince?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallSinceTable>? where,
    int? offset,
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<CallSince>(
      where: where?.call(CallSince.t),
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [CallSince] by its [id] or null if no such row exists.
  Future<CallSince?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<CallSince>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [CallSince]s in the list and returns the inserted rows.
  ///
  /// The returned [CallSince]s will have their `id` fields set.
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
  Future<List<CallSince>> insert(
    _is.DatabaseSession session,
    List<CallSince> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<CallSince>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [CallSince] and returns the inserted row.
  ///
  /// The returned [CallSince] will have its `id` field set.
  Future<CallSince> insertRow(
    _is.DatabaseSession session,
    CallSince row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<CallSince>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [CallSince]s in the list and returns the resulting rows.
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
  /// The returned [CallSince]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<CallSince>> upsert(
    _is.DatabaseSession session,
    List<CallSince> rows, {
    required _is.ColumnSelections<CallSinceTable> conflictColumns,
    _is.ColumnSelections<CallSinceTable>? updateColumns,
    _is.WhereExpressionBuilder<CallSinceTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<CallSince>(
      rows,
      conflictColumns: conflictColumns(CallSince.t),
      updateColumns: updateColumns?.call(CallSince.t),
      updateWhere: updateWhere?.call(CallSince.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [CallSince] and returns the resulting row.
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
  /// The returned [CallSince] will have its `id` field set.
  Future<CallSince?> upsertRow(
    _is.DatabaseSession session,
    CallSince row, {
    required _is.ColumnSelections<CallSinceTable> conflictColumns,
    _is.ColumnSelections<CallSinceTable>? updateColumns,
    _is.WhereExpressionBuilder<CallSinceTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<CallSince>(
      row,
      conflictColumns: conflictColumns(CallSince.t),
      updateColumns: updateColumns?.call(CallSince.t),
      updateWhere: updateWhere?.call(CallSince.t),
      transaction: transaction,
    );
  }

  /// Updates all [CallSince]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<CallSince>> update(
    _is.DatabaseSession session,
    List<CallSince> rows, {
    _is.ColumnSelections<CallSinceTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<CallSince>(
      rows,
      columns: columns?.call(CallSince.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [CallSince]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<CallSince> updateRow(
    _is.DatabaseSession session,
    CallSince row, {
    _is.ColumnSelections<CallSinceTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<CallSince>(
      row,
      columns: columns?.call(CallSince.t),
      transaction: transaction,
    );
  }

  /// Updates a single [CallSince] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<CallSince?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<CallSinceUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<CallSince>(
      id,
      columnValues: columnValues(CallSince.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [CallSince]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<CallSince>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<CallSinceUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<CallSinceTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<CallSince>(
      columnValues: columnValues(CallSince.t.updateTable),
      where: where(CallSince.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [CallSince]s in the list and returns the deleted rows.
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
  Future<List<CallSince>> delete(
    _is.DatabaseSession session,
    List<CallSince> rows, {
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<CallSince>(
      rows,
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [CallSince].
  Future<CallSince> deleteRow(
    _is.DatabaseSession session,
    CallSince row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<CallSince>(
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
  Future<List<CallSince>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CallSinceTable> where,
    _is.OrderByBuilder<CallSinceTable>? orderBy,
    _is.OrderByListBuilder<CallSinceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<CallSince>(
      where: where(CallSince.t),
      orderBy: orderBy?.call(CallSince.t),
      orderByList: orderByList?.call(CallSince.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallSinceTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<CallSince>(
      where: where?.call(CallSince.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [CallSince] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CallSinceTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<CallSince>(
      where: where(CallSince.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
