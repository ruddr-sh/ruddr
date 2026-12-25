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

/// Whether the agents a Pause all holds resume by themselves once this PC
/// has restarted, as you last left the sheet's switch (S700; shell.md, A
/// handbrake, not a button; handbrake/p3 A): its one row, written as you
/// turn it; none while you haven't, on.
abstract class PauseAllChoice
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PauseAllChoice._({
    this.id,
    required this.resumesAfterRestart,
  });

  factory PauseAllChoice({
    int? id,
    required bool resumesAfterRestart,
  }) = _PauseAllChoiceImpl;

  factory PauseAllChoice.fromJson(Map<String, dynamic> jsonSerialization) {
    return PauseAllChoice(
      id: jsonSerialization['id'] as int?,
      resumesAfterRestart: _is.BoolJsonExtension.fromJson(
        jsonSerialization['resumesAfterRestart'],
      ),
    );
  }

  static final t = PauseAllChoiceTable();

  static const db = PauseAllChoiceRepository._();

  @override
  int? id;

  bool resumesAfterRestart;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PauseAllChoice]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PauseAllChoice copyWith({
    int? id,
    bool? resumesAfterRestart,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PauseAllChoice',
      if (id != null) 'id': id,
      'resumesAfterRestart': resumesAfterRestart,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PauseAllChoiceInclude include() {
    return PauseAllChoiceInclude._();
  }

  static PauseAllChoiceIncludeList includeList({
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    PauseAllChoiceInclude? include,
  }) {
    return PauseAllChoiceIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PauseAllChoiceImpl extends PauseAllChoice {
  _PauseAllChoiceImpl({
    int? id,
    required bool resumesAfterRestart,
  }) : super._(
         id: id,
         resumesAfterRestart: resumesAfterRestart,
       );

  /// Returns a shallow copy of this [PauseAllChoice]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PauseAllChoice copyWith({
    Object? id = _Undefined,
    bool? resumesAfterRestart,
  }) {
    return PauseAllChoice(
      id: id is int? ? id : this.id,
      resumesAfterRestart: resumesAfterRestart ?? this.resumesAfterRestart,
    );
  }
}

class PauseAllChoiceUpdateTable extends _is.UpdateTable<PauseAllChoiceTable> {
  PauseAllChoiceUpdateTable(super.table);

  _is.ColumnValue<bool, bool> resumesAfterRestart(bool value) =>
      _is.ColumnValue(
        table.resumesAfterRestart,
        value,
      );
}

class PauseAllChoiceTable extends _is.Table<int?> {
  PauseAllChoiceTable({super.tableRelation})
    : super(tableName: 'pause_all_choice') {
    updateTable = PauseAllChoiceUpdateTable(this);
    resumesAfterRestart = _is.ColumnBool(
      'resumesAfterRestart',
      this,
    );
  }

  late final PauseAllChoiceUpdateTable updateTable;

  late final _is.ColumnBool resumesAfterRestart;

  @override
  List<_is.Column> get columns => [
    id,
    resumesAfterRestart,
  ];
}

class PauseAllChoiceInclude extends _is.IncludeObject {
  PauseAllChoiceInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PauseAllChoice.t;
}

class PauseAllChoiceIncludeList extends _is.IncludeList {
  PauseAllChoiceIncludeList._({
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PauseAllChoice.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PauseAllChoice.t;
}

class PauseAllChoiceRepository {
  const PauseAllChoiceRepository._();

  /// Returns a list of [PauseAllChoice]s matching the given query parameters.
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
  Future<List<PauseAllChoice>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PauseAllChoice>(
      where: where?.call(PauseAllChoice.t),
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PauseAllChoice]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PauseAllChoice.t`.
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
  _ida.Stream<List<PauseAllChoice>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PauseAllChoice>(
      where: where?.call(PauseAllChoice.t),
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PauseAllChoice] matching the given query parameters.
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
  Future<PauseAllChoice?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? where,
    int? offset,
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PauseAllChoice>(
      where: where?.call(PauseAllChoice.t),
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PauseAllChoice] by its [id] or null if no such row exists.
  Future<PauseAllChoice?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PauseAllChoice>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PauseAllChoice]s in the list and returns the inserted rows.
  ///
  /// The returned [PauseAllChoice]s will have their `id` fields set.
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
  Future<List<PauseAllChoice>> insert(
    _is.DatabaseSession session,
    List<PauseAllChoice> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PauseAllChoice>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PauseAllChoice] and returns the inserted row.
  ///
  /// The returned [PauseAllChoice] will have its `id` field set.
  Future<PauseAllChoice> insertRow(
    _is.DatabaseSession session,
    PauseAllChoice row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PauseAllChoice>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PauseAllChoice]s in the list and returns the resulting rows.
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
  /// The returned [PauseAllChoice]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PauseAllChoice>> upsert(
    _is.DatabaseSession session,
    List<PauseAllChoice> rows, {
    required _is.ColumnSelections<PauseAllChoiceTable> conflictColumns,
    _is.ColumnSelections<PauseAllChoiceTable>? updateColumns,
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PauseAllChoice>(
      rows,
      conflictColumns: conflictColumns(PauseAllChoice.t),
      updateColumns: updateColumns?.call(PauseAllChoice.t),
      updateWhere: updateWhere?.call(PauseAllChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PauseAllChoice] and returns the resulting row.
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
  /// The returned [PauseAllChoice] will have its `id` field set.
  Future<PauseAllChoice?> upsertRow(
    _is.DatabaseSession session,
    PauseAllChoice row, {
    required _is.ColumnSelections<PauseAllChoiceTable> conflictColumns,
    _is.ColumnSelections<PauseAllChoiceTable>? updateColumns,
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PauseAllChoice>(
      row,
      conflictColumns: conflictColumns(PauseAllChoice.t),
      updateColumns: updateColumns?.call(PauseAllChoice.t),
      updateWhere: updateWhere?.call(PauseAllChoice.t),
      transaction: transaction,
    );
  }

  /// Updates all [PauseAllChoice]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PauseAllChoice>> update(
    _is.DatabaseSession session,
    List<PauseAllChoice> rows, {
    _is.ColumnSelections<PauseAllChoiceTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PauseAllChoice>(
      rows,
      columns: columns?.call(PauseAllChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PauseAllChoice]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PauseAllChoice> updateRow(
    _is.DatabaseSession session,
    PauseAllChoice row, {
    _is.ColumnSelections<PauseAllChoiceTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PauseAllChoice>(
      row,
      columns: columns?.call(PauseAllChoice.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PauseAllChoice] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PauseAllChoice?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PauseAllChoiceUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PauseAllChoice>(
      id,
      columnValues: columnValues(PauseAllChoice.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PauseAllChoice]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PauseAllChoice>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PauseAllChoiceUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PauseAllChoiceTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PauseAllChoice>(
      columnValues: columnValues(PauseAllChoice.t.updateTable),
      where: where(PauseAllChoice.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PauseAllChoice]s in the list and returns the deleted rows.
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
  Future<List<PauseAllChoice>> delete(
    _is.DatabaseSession session,
    List<PauseAllChoice> rows, {
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PauseAllChoice>(
      rows,
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PauseAllChoice].
  Future<PauseAllChoice> deleteRow(
    _is.DatabaseSession session,
    PauseAllChoice row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PauseAllChoice>(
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
  Future<List<PauseAllChoice>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PauseAllChoiceTable> where,
    _is.OrderByBuilder<PauseAllChoiceTable>? orderBy,
    _is.OrderByListBuilder<PauseAllChoiceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PauseAllChoice>(
      where: where(PauseAllChoice.t),
      orderBy: orderBy?.call(PauseAllChoice.t),
      orderByList: orderByList?.call(PauseAllChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PauseAllChoiceTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PauseAllChoice>(
      where: where?.call(PauseAllChoice.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PauseAllChoice] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PauseAllChoiceTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PauseAllChoice>(
      where: where(PauseAllChoice.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
