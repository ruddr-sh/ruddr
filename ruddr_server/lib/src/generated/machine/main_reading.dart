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
import '../machine/usage_window.dart' as _iig8yivk;

/// Main's windows as last read (S315; subscriptions.md, Each
/// subscription's windows): Claude's stored login's, which has no
/// ClaudeSubscription row, so this is its record. The newest of its
/// account's reading and its chats' status lines, a model's own week from
/// the newest that has one, written as they change and read back at the
/// server's start, so a restart shows what showed before it until a newer
/// reading. One row at most.
abstract class MainReading
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  MainReading._({
    this.id,
    required this.windows,
    required this.readAt,
  });

  factory MainReading({
    int? id,
    required List<_iig8yivk.UsageWindow> windows,
    required DateTime readAt,
  }) = _MainReadingImpl;

  factory MainReading.fromJson(Map<String, dynamic> jsonSerialization) {
    return MainReading(
      id: jsonSerialization['id'] as int?,
      windows: _i9eg9cwp.Protocol().deserialize<List<_iig8yivk.UsageWindow>>(
        jsonSerialization['windows'],
      ),
      readAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
    );
  }

  static final t = MainReadingTable();

  static const db = MainReadingRepository._();

  @override
  int? id;

  /// Its windows, each with when it was read.
  List<_iig8yivk.UsageWindow> windows;

  /// When they were read: the newest of their sources'.
  DateTime readAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [MainReading]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  MainReading copyWith({
    int? id,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MainReading',
      if (id != null) 'id': id,
      'windows': windows.toJson(valueToJson: (v) => v.toJson()),
      'readAt': readAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static MainReadingInclude include() {
    return MainReadingInclude._();
  }

  static MainReadingIncludeList includeList({
    _is.WhereExpressionBuilder<MainReadingTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    MainReadingInclude? include,
  }) {
    return MainReadingIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MainReadingImpl extends MainReading {
  _MainReadingImpl({
    int? id,
    required List<_iig8yivk.UsageWindow> windows,
    required DateTime readAt,
  }) : super._(
         id: id,
         windows: windows,
         readAt: readAt,
       );

  /// Returns a shallow copy of this [MainReading]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  MainReading copyWith({
    Object? id = _Undefined,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
  }) {
    return MainReading(
      id: id is int? ? id : this.id,
      windows: windows ?? this.windows.map((e0) => e0.copyWith()).toList(),
      readAt: readAt ?? this.readAt,
    );
  }
}

class MainReadingUpdateTable extends _is.UpdateTable<MainReadingTable> {
  MainReadingUpdateTable(super.table);

  _is.ColumnValue<List<_iig8yivk.UsageWindow>, List<_iig8yivk.UsageWindow>>
  windows(List<_iig8yivk.UsageWindow> value) => _is.ColumnValue(
    table.windows,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> readAt(DateTime value) => _is.ColumnValue(
    table.readAt,
    value,
  );
}

class MainReadingTable extends _is.Table<int?> {
  MainReadingTable({super.tableRelation}) : super(tableName: 'main_reading') {
    updateTable = MainReadingUpdateTable(this);
    windows = _is.ColumnSerializable<List<_iig8yivk.UsageWindow>>(
      'windows',
      this,
    );
    readAt = _is.ColumnDateTime(
      'readAt',
      this,
    );
  }

  late final MainReadingUpdateTable updateTable;

  /// Its windows, each with when it was read.
  late final _is.ColumnSerializable<List<_iig8yivk.UsageWindow>> windows;

  /// When they were read: the newest of their sources'.
  late final _is.ColumnDateTime readAt;

  @override
  List<_is.Column> get columns => [
    id,
    windows,
    readAt,
  ];
}

class MainReadingInclude extends _is.IncludeObject {
  MainReadingInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => MainReading.t;
}

class MainReadingIncludeList extends _is.IncludeList {
  MainReadingIncludeList._({
    _is.WhereExpressionBuilder<MainReadingTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(MainReading.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => MainReading.t;
}

class MainReadingRepository {
  const MainReadingRepository._();

  /// Returns a list of [MainReading]s matching the given query parameters.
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
  Future<List<MainReading>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MainReadingTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<MainReading>(
      where: where?.call(MainReading.t),
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [MainReading]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `MainReading.t`.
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
  _ida.Stream<List<MainReading>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MainReadingTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<MainReading>(
      where: where?.call(MainReading.t),
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [MainReading] matching the given query parameters.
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
  Future<MainReading?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MainReadingTable>? where,
    int? offset,
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<MainReading>(
      where: where?.call(MainReading.t),
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [MainReading] by its [id] or null if no such row exists.
  Future<MainReading?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<MainReading>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [MainReading]s in the list and returns the inserted rows.
  ///
  /// The returned [MainReading]s will have their `id` fields set.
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
  Future<List<MainReading>> insert(
    _is.DatabaseSession session,
    List<MainReading> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<MainReading>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [MainReading] and returns the inserted row.
  ///
  /// The returned [MainReading] will have its `id` field set.
  Future<MainReading> insertRow(
    _is.DatabaseSession session,
    MainReading row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<MainReading>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [MainReading]s in the list and returns the resulting rows.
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
  /// The returned [MainReading]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MainReading>> upsert(
    _is.DatabaseSession session,
    List<MainReading> rows, {
    required _is.ColumnSelections<MainReadingTable> conflictColumns,
    _is.ColumnSelections<MainReadingTable>? updateColumns,
    _is.WhereExpressionBuilder<MainReadingTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<MainReading>(
      rows,
      conflictColumns: conflictColumns(MainReading.t),
      updateColumns: updateColumns?.call(MainReading.t),
      updateWhere: updateWhere?.call(MainReading.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [MainReading] and returns the resulting row.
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
  /// The returned [MainReading] will have its `id` field set.
  Future<MainReading?> upsertRow(
    _is.DatabaseSession session,
    MainReading row, {
    required _is.ColumnSelections<MainReadingTable> conflictColumns,
    _is.ColumnSelections<MainReadingTable>? updateColumns,
    _is.WhereExpressionBuilder<MainReadingTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<MainReading>(
      row,
      conflictColumns: conflictColumns(MainReading.t),
      updateColumns: updateColumns?.call(MainReading.t),
      updateWhere: updateWhere?.call(MainReading.t),
      transaction: transaction,
    );
  }

  /// Updates all [MainReading]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MainReading>> update(
    _is.DatabaseSession session,
    List<MainReading> rows, {
    _is.ColumnSelections<MainReadingTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<MainReading>(
      rows,
      columns: columns?.call(MainReading.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [MainReading]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<MainReading> updateRow(
    _is.DatabaseSession session,
    MainReading row, {
    _is.ColumnSelections<MainReadingTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<MainReading>(
      row,
      columns: columns?.call(MainReading.t),
      transaction: transaction,
    );
  }

  /// Updates a single [MainReading] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<MainReading?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<MainReadingUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<MainReading>(
      id,
      columnValues: columnValues(MainReading.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [MainReading]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MainReading>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<MainReadingUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<MainReadingTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<MainReading>(
      columnValues: columnValues(MainReading.t.updateTable),
      where: where(MainReading.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [MainReading]s in the list and returns the deleted rows.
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
  Future<List<MainReading>> delete(
    _is.DatabaseSession session,
    List<MainReading> rows, {
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<MainReading>(
      rows,
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [MainReading].
  Future<MainReading> deleteRow(
    _is.DatabaseSession session,
    MainReading row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<MainReading>(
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
  Future<List<MainReading>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MainReadingTable> where,
    _is.OrderByBuilder<MainReadingTable>? orderBy,
    _is.OrderByListBuilder<MainReadingTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<MainReading>(
      where: where(MainReading.t),
      orderBy: orderBy?.call(MainReading.t),
      orderByList: orderByList?.call(MainReading.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MainReadingTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<MainReading>(
      where: where?.call(MainReading.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [MainReading] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MainReadingTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<MainReading>(
      where: where(MainReading.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
