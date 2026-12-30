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

/// The last number given to a table's rows (S978; NumberedRows), which
/// counts those deleted since: SQLite gives a deleted row's number to the
/// next one, and what still names the first by it would reach the second.
/// One row for each table whose rows are named past their own end.
abstract class RowNumber
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  RowNumber._({
    this.id,
    required this.name,
    required this.last,
  });

  factory RowNumber({
    int? id,
    required String name,
    required int last,
  }) = _RowNumberImpl;

  factory RowNumber.fromJson(Map<String, dynamic> jsonSerialization) {
    return RowNumber(
      id: jsonSerialization['id'] as int?,
      name: jsonSerialization['name'] as String,
      last: jsonSerialization['last'] as int,
    );
  }

  static final t = RowNumberTable();

  static const db = RowNumberRepository._();

  @override
  int? id;

  /// The table, by its name; a chat's threads, by their chat's id too.
  String name;

  /// The last number given: the next is one more.
  int last;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [RowNumber]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  RowNumber copyWith({
    int? id,
    String? name,
    int? last,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RowNumber',
      if (id != null) 'id': id,
      'name': name,
      'last': last,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static RowNumberInclude include() {
    return RowNumberInclude._();
  }

  static RowNumberIncludeList includeList({
    _is.WhereExpressionBuilder<RowNumberTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    RowNumberInclude? include,
  }) {
    return RowNumberIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RowNumberImpl extends RowNumber {
  _RowNumberImpl({
    int? id,
    required String name,
    required int last,
  }) : super._(
         id: id,
         name: name,
         last: last,
       );

  /// Returns a shallow copy of this [RowNumber]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  RowNumber copyWith({
    Object? id = _Undefined,
    String? name,
    int? last,
  }) {
    return RowNumber(
      id: id is int? ? id : this.id,
      name: name ?? this.name,
      last: last ?? this.last,
    );
  }
}

class RowNumberUpdateTable extends _is.UpdateTable<RowNumberTable> {
  RowNumberUpdateTable(super.table);

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<int, int> last(int value) => _is.ColumnValue(
    table.last,
    value,
  );
}

class RowNumberTable extends _is.Table<int?> {
  RowNumberTable({super.tableRelation}) : super(tableName: 'row_number') {
    updateTable = RowNumberUpdateTable(this);
    name = _is.ColumnString(
      'name',
      this,
    );
    last = _is.ColumnInt(
      'last',
      this,
    );
  }

  late final RowNumberUpdateTable updateTable;

  /// The table, by its name; a chat's threads, by their chat's id too.
  late final _is.ColumnString name;

  /// The last number given: the next is one more.
  late final _is.ColumnInt last;

  @override
  List<_is.Column> get columns => [
    id,
    name,
    last,
  ];
}

class RowNumberInclude extends _is.IncludeObject {
  RowNumberInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => RowNumber.t;
}

class RowNumberIncludeList extends _is.IncludeList {
  RowNumberIncludeList._({
    _is.WhereExpressionBuilder<RowNumberTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(RowNumber.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => RowNumber.t;
}

class RowNumberRepository {
  const RowNumberRepository._();

  /// Returns a list of [RowNumber]s matching the given query parameters.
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
  Future<List<RowNumber>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RowNumberTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<RowNumber>(
      where: where?.call(RowNumber.t),
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [RowNumber]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `RowNumber.t`.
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
  _ida.Stream<List<RowNumber>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RowNumberTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<RowNumber>(
      where: where?.call(RowNumber.t),
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [RowNumber] matching the given query parameters.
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
  Future<RowNumber?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RowNumberTable>? where,
    int? offset,
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<RowNumber>(
      where: where?.call(RowNumber.t),
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [RowNumber] by its [id] or null if no such row exists.
  Future<RowNumber?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<RowNumber>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [RowNumber]s in the list and returns the inserted rows.
  ///
  /// The returned [RowNumber]s will have their `id` fields set.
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
  Future<List<RowNumber>> insert(
    _is.DatabaseSession session,
    List<RowNumber> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<RowNumber>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [RowNumber] and returns the inserted row.
  ///
  /// The returned [RowNumber] will have its `id` field set.
  Future<RowNumber> insertRow(
    _is.DatabaseSession session,
    RowNumber row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<RowNumber>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [RowNumber]s in the list and returns the resulting rows.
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
  /// The returned [RowNumber]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RowNumber>> upsert(
    _is.DatabaseSession session,
    List<RowNumber> rows, {
    required _is.ColumnSelections<RowNumberTable> conflictColumns,
    _is.ColumnSelections<RowNumberTable>? updateColumns,
    _is.WhereExpressionBuilder<RowNumberTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<RowNumber>(
      rows,
      conflictColumns: conflictColumns(RowNumber.t),
      updateColumns: updateColumns?.call(RowNumber.t),
      updateWhere: updateWhere?.call(RowNumber.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [RowNumber] and returns the resulting row.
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
  /// The returned [RowNumber] will have its `id` field set.
  Future<RowNumber?> upsertRow(
    _is.DatabaseSession session,
    RowNumber row, {
    required _is.ColumnSelections<RowNumberTable> conflictColumns,
    _is.ColumnSelections<RowNumberTable>? updateColumns,
    _is.WhereExpressionBuilder<RowNumberTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<RowNumber>(
      row,
      conflictColumns: conflictColumns(RowNumber.t),
      updateColumns: updateColumns?.call(RowNumber.t),
      updateWhere: updateWhere?.call(RowNumber.t),
      transaction: transaction,
    );
  }

  /// Updates all [RowNumber]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RowNumber>> update(
    _is.DatabaseSession session,
    List<RowNumber> rows, {
    _is.ColumnSelections<RowNumberTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<RowNumber>(
      rows,
      columns: columns?.call(RowNumber.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [RowNumber]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<RowNumber> updateRow(
    _is.DatabaseSession session,
    RowNumber row, {
    _is.ColumnSelections<RowNumberTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<RowNumber>(
      row,
      columns: columns?.call(RowNumber.t),
      transaction: transaction,
    );
  }

  /// Updates a single [RowNumber] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<RowNumber?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<RowNumberUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<RowNumber>(
      id,
      columnValues: columnValues(RowNumber.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [RowNumber]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RowNumber>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<RowNumberUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<RowNumberTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<RowNumber>(
      columnValues: columnValues(RowNumber.t.updateTable),
      where: where(RowNumber.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [RowNumber]s in the list and returns the deleted rows.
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
  Future<List<RowNumber>> delete(
    _is.DatabaseSession session,
    List<RowNumber> rows, {
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<RowNumber>(
      rows,
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [RowNumber].
  Future<RowNumber> deleteRow(
    _is.DatabaseSession session,
    RowNumber row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<RowNumber>(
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
  Future<List<RowNumber>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RowNumberTable> where,
    _is.OrderByBuilder<RowNumberTable>? orderBy,
    _is.OrderByListBuilder<RowNumberTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<RowNumber>(
      where: where(RowNumber.t),
      orderBy: orderBy?.call(RowNumber.t),
      orderByList: orderByList?.call(RowNumber.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RowNumberTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<RowNumber>(
      where: where?.call(RowNumber.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [RowNumber] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RowNumberTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<RowNumber>(
      where: where(RowNumber.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
