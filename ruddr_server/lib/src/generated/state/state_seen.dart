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

/// When you last read a chat's state whole (quiet.md, Since you looked;
/// design page 8, Mark all read): the time of the newest version the app
/// showed you, as its stream gave it, one row per chat for every device.
/// Every item's versions up to it count as read. It never moves back.
abstract class StateSeen
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  StateSeen._({
    this.id,
    required this.chatId,
    required this.seenAt,
  });

  factory StateSeen({
    int? id,
    required int chatId,
    required DateTime seenAt,
  }) = _StateSeenImpl;

  factory StateSeen.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateSeen(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      seenAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
    );
  }

  static final t = StateSeenTable();

  static const db = StateSeenRepository._();

  @override
  int? id;

  int chatId;

  DateTime seenAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [StateSeen]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  StateSeen copyWith({
    int? id,
    int? chatId,
    DateTime? seenAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateSeen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'seenAt': seenAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateSeen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'seenAt': seenAt.toJson(),
    };
  }

  static StateSeenInclude include() {
    return StateSeenInclude._();
  }

  static StateSeenIncludeList includeList({
    _is.WhereExpressionBuilder<StateSeenTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    StateSeenInclude? include,
  }) {
    return StateSeenIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateSeenImpl extends StateSeen {
  _StateSeenImpl({
    int? id,
    required int chatId,
    required DateTime seenAt,
  }) : super._(
         id: id,
         chatId: chatId,
         seenAt: seenAt,
       );

  /// Returns a shallow copy of this [StateSeen]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  StateSeen copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? seenAt,
  }) {
    return StateSeen(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      seenAt: seenAt ?? this.seenAt,
    );
  }
}

class StateSeenUpdateTable extends _is.UpdateTable<StateSeenTable> {
  StateSeenUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> seenAt(DateTime value) => _is.ColumnValue(
    table.seenAt,
    value,
  );
}

class StateSeenTable extends _is.Table<int?> {
  StateSeenTable({super.tableRelation}) : super(tableName: 'state_seen') {
    updateTable = StateSeenUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    seenAt = _is.ColumnDateTime(
      'seenAt',
      this,
    );
  }

  late final StateSeenUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnDateTime seenAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    seenAt,
  ];
}

class StateSeenInclude extends _is.IncludeObject {
  StateSeenInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => StateSeen.t;
}

class StateSeenIncludeList extends _is.IncludeList {
  StateSeenIncludeList._({
    _is.WhereExpressionBuilder<StateSeenTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(StateSeen.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => StateSeen.t;
}

class StateSeenRepository {
  const StateSeenRepository._();

  /// Returns a list of [StateSeen]s matching the given query parameters.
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
  Future<List<StateSeen>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateSeenTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<StateSeen>(
      where: where?.call(StateSeen.t),
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [StateSeen]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `StateSeen.t`.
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
  _ida.Stream<List<StateSeen>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateSeenTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<StateSeen>(
      where: where?.call(StateSeen.t),
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [StateSeen] matching the given query parameters.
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
  Future<StateSeen?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateSeenTable>? where,
    int? offset,
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<StateSeen>(
      where: where?.call(StateSeen.t),
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [StateSeen] by its [id] or null if no such row exists.
  Future<StateSeen?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<StateSeen>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [StateSeen]s in the list and returns the inserted rows.
  ///
  /// The returned [StateSeen]s will have their `id` fields set.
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
  Future<List<StateSeen>> insert(
    _is.DatabaseSession session,
    List<StateSeen> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<StateSeen>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [StateSeen] and returns the inserted row.
  ///
  /// The returned [StateSeen] will have its `id` field set.
  Future<StateSeen> insertRow(
    _is.DatabaseSession session,
    StateSeen row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<StateSeen>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [StateSeen]s in the list and returns the resulting rows.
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
  /// The returned [StateSeen]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateSeen>> upsert(
    _is.DatabaseSession session,
    List<StateSeen> rows, {
    required _is.ColumnSelections<StateSeenTable> conflictColumns,
    _is.ColumnSelections<StateSeenTable>? updateColumns,
    _is.WhereExpressionBuilder<StateSeenTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<StateSeen>(
      rows,
      conflictColumns: conflictColumns(StateSeen.t),
      updateColumns: updateColumns?.call(StateSeen.t),
      updateWhere: updateWhere?.call(StateSeen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [StateSeen] and returns the resulting row.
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
  /// The returned [StateSeen] will have its `id` field set.
  Future<StateSeen?> upsertRow(
    _is.DatabaseSession session,
    StateSeen row, {
    required _is.ColumnSelections<StateSeenTable> conflictColumns,
    _is.ColumnSelections<StateSeenTable>? updateColumns,
    _is.WhereExpressionBuilder<StateSeenTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<StateSeen>(
      row,
      conflictColumns: conflictColumns(StateSeen.t),
      updateColumns: updateColumns?.call(StateSeen.t),
      updateWhere: updateWhere?.call(StateSeen.t),
      transaction: transaction,
    );
  }

  /// Updates all [StateSeen]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateSeen>> update(
    _is.DatabaseSession session,
    List<StateSeen> rows, {
    _is.ColumnSelections<StateSeenTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<StateSeen>(
      rows,
      columns: columns?.call(StateSeen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [StateSeen]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<StateSeen> updateRow(
    _is.DatabaseSession session,
    StateSeen row, {
    _is.ColumnSelections<StateSeenTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<StateSeen>(
      row,
      columns: columns?.call(StateSeen.t),
      transaction: transaction,
    );
  }

  /// Updates a single [StateSeen] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<StateSeen?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<StateSeenUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<StateSeen>(
      id,
      columnValues: columnValues(StateSeen.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [StateSeen]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateSeen>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<StateSeenUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<StateSeenTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<StateSeen>(
      columnValues: columnValues(StateSeen.t.updateTable),
      where: where(StateSeen.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [StateSeen]s in the list and returns the deleted rows.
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
  Future<List<StateSeen>> delete(
    _is.DatabaseSession session,
    List<StateSeen> rows, {
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<StateSeen>(
      rows,
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [StateSeen].
  Future<StateSeen> deleteRow(
    _is.DatabaseSession session,
    StateSeen row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<StateSeen>(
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
  Future<List<StateSeen>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateSeenTable> where,
    _is.OrderByBuilder<StateSeenTable>? orderBy,
    _is.OrderByListBuilder<StateSeenTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<StateSeen>(
      where: where(StateSeen.t),
      orderBy: orderBy?.call(StateSeen.t),
      orderByList: orderByList?.call(StateSeen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateSeenTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<StateSeen>(
      where: where?.call(StateSeen.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [StateSeen] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateSeenTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<StateSeen>(
      where: where(StateSeen.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
