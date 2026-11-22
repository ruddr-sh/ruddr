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
import '../reviews/work_row.dart' as _id1jn0x8;

/// A project's work as Code's Work last listed it (S159; review-speed/p1,
/// 4): its rows, kept as each is read, so a watch sends them at once, a
/// restart's first too, and reads them again behind them.
abstract class WorkKept
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  WorkKept._({
    this.id,
    required this.projectId,
    required this.rows,
  });

  factory WorkKept({
    int? id,
    required int projectId,
    required List<_id1jn0x8.WorkRow> rows,
  }) = _WorkKeptImpl;

  factory WorkKept.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkKept(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      rows: _i9eg9cwp.Protocol().deserialize<List<_id1jn0x8.WorkRow>>(
        jsonSerialization['rows'],
      ),
    );
  }

  static final t = WorkKeptTable();

  static const db = WorkKeptRepository._();

  @override
  int? id;

  /// The project's row.
  int projectId;

  /// Its rows, in no order the app keeps.
  List<_id1jn0x8.WorkRow> rows;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [WorkKept]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorkKept copyWith({
    int? id,
    int? projectId,
    List<_id1jn0x8.WorkRow>? rows,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkKept',
      if (id != null) 'id': id,
      'projectId': projectId,
      'rows': rows.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static WorkKeptInclude include() {
    return WorkKeptInclude._();
  }

  static WorkKeptIncludeList includeList({
    _is.WhereExpressionBuilder<WorkKeptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    WorkKeptInclude? include,
  }) {
    return WorkKeptIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorkKeptImpl extends WorkKept {
  _WorkKeptImpl({
    int? id,
    required int projectId,
    required List<_id1jn0x8.WorkRow> rows,
  }) : super._(
         id: id,
         projectId: projectId,
         rows: rows,
       );

  /// Returns a shallow copy of this [WorkKept]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WorkKept copyWith({
    Object? id = _Undefined,
    int? projectId,
    List<_id1jn0x8.WorkRow>? rows,
  }) {
    return WorkKept(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      rows: rows ?? this.rows.map((e0) => e0.copyWith()).toList(),
    );
  }
}

class WorkKeptUpdateTable extends _is.UpdateTable<WorkKeptTable> {
  WorkKeptUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<List<_id1jn0x8.WorkRow>, List<_id1jn0x8.WorkRow>> rows(
    List<_id1jn0x8.WorkRow> value,
  ) => _is.ColumnValue(
    table.rows,
    value,
  );
}

class WorkKeptTable extends _is.Table<int?> {
  WorkKeptTable({super.tableRelation}) : super(tableName: 'work_kept') {
    updateTable = WorkKeptUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    rows = _is.ColumnSerializable<List<_id1jn0x8.WorkRow>>(
      'rows',
      this,
    );
  }

  late final WorkKeptUpdateTable updateTable;

  /// The project's row.
  late final _is.ColumnInt projectId;

  /// Its rows, in no order the app keeps.
  late final _is.ColumnSerializable<List<_id1jn0x8.WorkRow>> rows;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    rows,
  ];
}

class WorkKeptInclude extends _is.IncludeObject {
  WorkKeptInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => WorkKept.t;
}

class WorkKeptIncludeList extends _is.IncludeList {
  WorkKeptIncludeList._({
    _is.WhereExpressionBuilder<WorkKeptTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(WorkKept.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => WorkKept.t;
}

class WorkKeptRepository {
  const WorkKeptRepository._();

  /// Returns a list of [WorkKept]s matching the given query parameters.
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
  Future<List<WorkKept>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkKeptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<WorkKept>(
      where: where?.call(WorkKept.t),
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [WorkKept]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `WorkKept.t`.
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
  _ida.Stream<List<WorkKept>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkKeptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<WorkKept>(
      where: where?.call(WorkKept.t),
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [WorkKept] matching the given query parameters.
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
  Future<WorkKept?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkKeptTable>? where,
    int? offset,
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<WorkKept>(
      where: where?.call(WorkKept.t),
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [WorkKept] by its [id] or null if no such row exists.
  Future<WorkKept?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<WorkKept>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [WorkKept]s in the list and returns the inserted rows.
  ///
  /// The returned [WorkKept]s will have their `id` fields set.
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
  Future<List<WorkKept>> insert(
    _is.DatabaseSession session,
    List<WorkKept> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<WorkKept>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [WorkKept] and returns the inserted row.
  ///
  /// The returned [WorkKept] will have its `id` field set.
  Future<WorkKept> insertRow(
    _is.DatabaseSession session,
    WorkKept row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<WorkKept>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [WorkKept]s in the list and returns the resulting rows.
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
  /// The returned [WorkKept]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkKept>> upsert(
    _is.DatabaseSession session,
    List<WorkKept> rows, {
    required _is.ColumnSelections<WorkKeptTable> conflictColumns,
    _is.ColumnSelections<WorkKeptTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkKeptTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<WorkKept>(
      rows,
      conflictColumns: conflictColumns(WorkKept.t),
      updateColumns: updateColumns?.call(WorkKept.t),
      updateWhere: updateWhere?.call(WorkKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [WorkKept] and returns the resulting row.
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
  /// The returned [WorkKept] will have its `id` field set.
  Future<WorkKept?> upsertRow(
    _is.DatabaseSession session,
    WorkKept row, {
    required _is.ColumnSelections<WorkKeptTable> conflictColumns,
    _is.ColumnSelections<WorkKeptTable>? updateColumns,
    _is.WhereExpressionBuilder<WorkKeptTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<WorkKept>(
      row,
      conflictColumns: conflictColumns(WorkKept.t),
      updateColumns: updateColumns?.call(WorkKept.t),
      updateWhere: updateWhere?.call(WorkKept.t),
      transaction: transaction,
    );
  }

  /// Updates all [WorkKept]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkKept>> update(
    _is.DatabaseSession session,
    List<WorkKept> rows, {
    _is.ColumnSelections<WorkKeptTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<WorkKept>(
      rows,
      columns: columns?.call(WorkKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [WorkKept]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<WorkKept> updateRow(
    _is.DatabaseSession session,
    WorkKept row, {
    _is.ColumnSelections<WorkKeptTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<WorkKept>(
      row,
      columns: columns?.call(WorkKept.t),
      transaction: transaction,
    );
  }

  /// Updates a single [WorkKept] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<WorkKept?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<WorkKeptUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<WorkKept>(
      id,
      columnValues: columnValues(WorkKept.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [WorkKept]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WorkKept>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<WorkKeptUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<WorkKeptTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<WorkKept>(
      columnValues: columnValues(WorkKept.t.updateTable),
      where: where(WorkKept.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [WorkKept]s in the list and returns the deleted rows.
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
  Future<List<WorkKept>> delete(
    _is.DatabaseSession session,
    List<WorkKept> rows, {
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<WorkKept>(
      rows,
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [WorkKept].
  Future<WorkKept> deleteRow(
    _is.DatabaseSession session,
    WorkKept row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<WorkKept>(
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
  Future<List<WorkKept>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkKeptTable> where,
    _is.OrderByBuilder<WorkKeptTable>? orderBy,
    _is.OrderByListBuilder<WorkKeptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<WorkKept>(
      where: where(WorkKept.t),
      orderBy: orderBy?.call(WorkKept.t),
      orderByList: orderByList?.call(WorkKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WorkKeptTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<WorkKept>(
      where: where?.call(WorkKept.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [WorkKept] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WorkKeptTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<WorkKept>(
      where: where(WorkKept.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
