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

/// When you last closed a chat's State panel (S367; state.md, Today and
/// Next: a dashed line marks it, so what's right of it came since you
/// looked), on either device: the time the app gave, one row per chat for
/// every device. It never moves back.
abstract class StateClosed
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  StateClosed._({
    this.id,
    required this.chatId,
    required this.closedAt,
  });

  factory StateClosed({
    int? id,
    required int chatId,
    required DateTime closedAt,
  }) = _StateClosedImpl;

  factory StateClosed.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateClosed(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      closedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['closedAt'],
      ),
    );
  }

  static final t = StateClosedTable();

  static const db = StateClosedRepository._();

  @override
  int? id;

  int chatId;

  DateTime closedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [StateClosed]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  StateClosed copyWith({
    int? id,
    int? chatId,
    DateTime? closedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateClosed',
      if (id != null) 'id': id,
      'chatId': chatId,
      'closedAt': closedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static StateClosedInclude include() {
    return StateClosedInclude._();
  }

  static StateClosedIncludeList includeList({
    _is.WhereExpressionBuilder<StateClosedTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    StateClosedInclude? include,
  }) {
    return StateClosedIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateClosedImpl extends StateClosed {
  _StateClosedImpl({
    int? id,
    required int chatId,
    required DateTime closedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         closedAt: closedAt,
       );

  /// Returns a shallow copy of this [StateClosed]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  StateClosed copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? closedAt,
  }) {
    return StateClosed(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      closedAt: closedAt ?? this.closedAt,
    );
  }
}

class StateClosedUpdateTable extends _is.UpdateTable<StateClosedTable> {
  StateClosedUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> closedAt(DateTime value) =>
      _is.ColumnValue(
        table.closedAt,
        value,
      );
}

class StateClosedTable extends _is.Table<int?> {
  StateClosedTable({super.tableRelation}) : super(tableName: 'state_closed') {
    updateTable = StateClosedUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    closedAt = _is.ColumnDateTime(
      'closedAt',
      this,
    );
  }

  late final StateClosedUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnDateTime closedAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    closedAt,
  ];
}

class StateClosedInclude extends _is.IncludeObject {
  StateClosedInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => StateClosed.t;
}

class StateClosedIncludeList extends _is.IncludeList {
  StateClosedIncludeList._({
    _is.WhereExpressionBuilder<StateClosedTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(StateClosed.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => StateClosed.t;
}

class StateClosedRepository {
  const StateClosedRepository._();

  /// Returns a list of [StateClosed]s matching the given query parameters.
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
  Future<List<StateClosed>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateClosedTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<StateClosed>(
      where: where?.call(StateClosed.t),
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [StateClosed]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `StateClosed.t`.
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
  _ida.Stream<List<StateClosed>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateClosedTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<StateClosed>(
      where: where?.call(StateClosed.t),
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [StateClosed] matching the given query parameters.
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
  Future<StateClosed?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateClosedTable>? where,
    int? offset,
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<StateClosed>(
      where: where?.call(StateClosed.t),
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [StateClosed] by its [id] or null if no such row exists.
  Future<StateClosed?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<StateClosed>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [StateClosed]s in the list and returns the inserted rows.
  ///
  /// The returned [StateClosed]s will have their `id` fields set.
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
  Future<List<StateClosed>> insert(
    _is.DatabaseSession session,
    List<StateClosed> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<StateClosed>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [StateClosed] and returns the inserted row.
  ///
  /// The returned [StateClosed] will have its `id` field set.
  Future<StateClosed> insertRow(
    _is.DatabaseSession session,
    StateClosed row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<StateClosed>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [StateClosed]s in the list and returns the resulting rows.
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
  /// The returned [StateClosed]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateClosed>> upsert(
    _is.DatabaseSession session,
    List<StateClosed> rows, {
    required _is.ColumnSelections<StateClosedTable> conflictColumns,
    _is.ColumnSelections<StateClosedTable>? updateColumns,
    _is.WhereExpressionBuilder<StateClosedTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<StateClosed>(
      rows,
      conflictColumns: conflictColumns(StateClosed.t),
      updateColumns: updateColumns?.call(StateClosed.t),
      updateWhere: updateWhere?.call(StateClosed.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [StateClosed] and returns the resulting row.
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
  /// The returned [StateClosed] will have its `id` field set.
  Future<StateClosed?> upsertRow(
    _is.DatabaseSession session,
    StateClosed row, {
    required _is.ColumnSelections<StateClosedTable> conflictColumns,
    _is.ColumnSelections<StateClosedTable>? updateColumns,
    _is.WhereExpressionBuilder<StateClosedTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<StateClosed>(
      row,
      conflictColumns: conflictColumns(StateClosed.t),
      updateColumns: updateColumns?.call(StateClosed.t),
      updateWhere: updateWhere?.call(StateClosed.t),
      transaction: transaction,
    );
  }

  /// Updates all [StateClosed]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateClosed>> update(
    _is.DatabaseSession session,
    List<StateClosed> rows, {
    _is.ColumnSelections<StateClosedTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<StateClosed>(
      rows,
      columns: columns?.call(StateClosed.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [StateClosed]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<StateClosed> updateRow(
    _is.DatabaseSession session,
    StateClosed row, {
    _is.ColumnSelections<StateClosedTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<StateClosed>(
      row,
      columns: columns?.call(StateClosed.t),
      transaction: transaction,
    );
  }

  /// Updates a single [StateClosed] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<StateClosed?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<StateClosedUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<StateClosed>(
      id,
      columnValues: columnValues(StateClosed.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [StateClosed]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateClosed>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<StateClosedUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<StateClosedTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<StateClosed>(
      columnValues: columnValues(StateClosed.t.updateTable),
      where: where(StateClosed.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [StateClosed]s in the list and returns the deleted rows.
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
  Future<List<StateClosed>> delete(
    _is.DatabaseSession session,
    List<StateClosed> rows, {
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<StateClosed>(
      rows,
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [StateClosed].
  Future<StateClosed> deleteRow(
    _is.DatabaseSession session,
    StateClosed row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<StateClosed>(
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
  Future<List<StateClosed>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateClosedTable> where,
    _is.OrderByBuilder<StateClosedTable>? orderBy,
    _is.OrderByListBuilder<StateClosedTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<StateClosed>(
      where: where(StateClosed.t),
      orderBy: orderBy?.call(StateClosed.t),
      orderByList: orderByList?.call(StateClosed.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateClosedTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<StateClosed>(
      where: where?.call(StateClosed.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [StateClosed] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateClosedTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<StateClosed>(
      where: where(StateClosed.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
