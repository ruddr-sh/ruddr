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

/// A time you opened a chat's state (S87; `ruddr savings`): each time
/// the app tells the state seen as it opens (`state.seen`, `opened`),
/// one row;
/// a second within a minute for the same chat counts once, the first's
/// row taking the items it read. Kept a year, then trimmed. It holds no
/// message's text.
abstract class StateOpen
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  StateOpen._({
    this.id,
    required this.chatId,
    required this.at,
    required this.items,
    this.contextTokens,
  });

  factory StateOpen({
    int? id,
    required int chatId,
    required DateTime at,
    required int items,
    int? contextTokens,
  }) = _StateOpenImpl;

  factory StateOpen.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateOpen(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      items: jsonSerialization['items'] as int,
      contextTokens: jsonSerialization['contextTokens'] as int?,
    );
  }

  static final t = StateOpenTable();

  static const db = StateOpenRepository._();

  @override
  int? id;

  int chatId;

  /// When it opened, by the server's clock, in UTC.
  DateTime at;

  /// How many of its items you read in it: those it showed with
  /// something new since you last read them.
  int items;

  /// The chat's context tokens then, as its row reads them from its
  /// transcript: what a question to its agent, instead, would have had
  /// it read again. Null when its row had none.
  int? contextTokens;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [StateOpen]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  StateOpen copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    int? items,
    int? contextTokens,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateOpen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'items': items,
      if (contextTokens != null) 'contextTokens': contextTokens,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateOpen',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'items': items,
      if (contextTokens != null) 'contextTokens': contextTokens,
    };
  }

  static StateOpenInclude include() {
    return StateOpenInclude._();
  }

  static StateOpenIncludeList includeList({
    _is.WhereExpressionBuilder<StateOpenTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    StateOpenInclude? include,
  }) {
    return StateOpenIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateOpenImpl extends StateOpen {
  _StateOpenImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required int items,
    int? contextTokens,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         items: items,
         contextTokens: contextTokens,
       );

  /// Returns a shallow copy of this [StateOpen]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  StateOpen copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    int? items,
    Object? contextTokens = _Undefined,
  }) {
    return StateOpen(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      items: items ?? this.items,
      contextTokens: contextTokens is int? ? contextTokens : this.contextTokens,
    );
  }
}

class StateOpenUpdateTable extends _is.UpdateTable<StateOpenTable> {
  StateOpenUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<int, int> items(int value) => _is.ColumnValue(
    table.items,
    value,
  );

  _is.ColumnValue<int, int> contextTokens(int? value) => _is.ColumnValue(
    table.contextTokens,
    value,
  );
}

class StateOpenTable extends _is.Table<int?> {
  StateOpenTable({super.tableRelation}) : super(tableName: 'state_open') {
    updateTable = StateOpenUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    items = _is.ColumnInt(
      'items',
      this,
    );
    contextTokens = _is.ColumnInt(
      'contextTokens',
      this,
    );
  }

  late final StateOpenUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// When it opened, by the server's clock, in UTC.
  late final _is.ColumnDateTime at;

  /// How many of its items you read in it: those it showed with
  /// something new since you last read them.
  late final _is.ColumnInt items;

  /// The chat's context tokens then, as its row reads them from its
  /// transcript: what a question to its agent, instead, would have had
  /// it read again. Null when its row had none.
  late final _is.ColumnInt contextTokens;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    items,
    contextTokens,
  ];
}

class StateOpenInclude extends _is.IncludeObject {
  StateOpenInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => StateOpen.t;
}

class StateOpenIncludeList extends _is.IncludeList {
  StateOpenIncludeList._({
    _is.WhereExpressionBuilder<StateOpenTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(StateOpen.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => StateOpen.t;
}

class StateOpenRepository {
  const StateOpenRepository._();

  /// Returns a list of [StateOpen]s matching the given query parameters.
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
  Future<List<StateOpen>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateOpenTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<StateOpen>(
      where: where?.call(StateOpen.t),
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [StateOpen]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `StateOpen.t`.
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
  _ida.Stream<List<StateOpen>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateOpenTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<StateOpen>(
      where: where?.call(StateOpen.t),
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [StateOpen] matching the given query parameters.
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
  Future<StateOpen?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateOpenTable>? where,
    int? offset,
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<StateOpen>(
      where: where?.call(StateOpen.t),
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [StateOpen] by its [id] or null if no such row exists.
  Future<StateOpen?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<StateOpen>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [StateOpen]s in the list and returns the inserted rows.
  ///
  /// The returned [StateOpen]s will have their `id` fields set.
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
  Future<List<StateOpen>> insert(
    _is.DatabaseSession session,
    List<StateOpen> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<StateOpen>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [StateOpen] and returns the inserted row.
  ///
  /// The returned [StateOpen] will have its `id` field set.
  Future<StateOpen> insertRow(
    _is.DatabaseSession session,
    StateOpen row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<StateOpen>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [StateOpen]s in the list and returns the resulting rows.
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
  /// The returned [StateOpen]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateOpen>> upsert(
    _is.DatabaseSession session,
    List<StateOpen> rows, {
    required _is.ColumnSelections<StateOpenTable> conflictColumns,
    _is.ColumnSelections<StateOpenTable>? updateColumns,
    _is.WhereExpressionBuilder<StateOpenTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<StateOpen>(
      rows,
      conflictColumns: conflictColumns(StateOpen.t),
      updateColumns: updateColumns?.call(StateOpen.t),
      updateWhere: updateWhere?.call(StateOpen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [StateOpen] and returns the resulting row.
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
  /// The returned [StateOpen] will have its `id` field set.
  Future<StateOpen?> upsertRow(
    _is.DatabaseSession session,
    StateOpen row, {
    required _is.ColumnSelections<StateOpenTable> conflictColumns,
    _is.ColumnSelections<StateOpenTable>? updateColumns,
    _is.WhereExpressionBuilder<StateOpenTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<StateOpen>(
      row,
      conflictColumns: conflictColumns(StateOpen.t),
      updateColumns: updateColumns?.call(StateOpen.t),
      updateWhere: updateWhere?.call(StateOpen.t),
      transaction: transaction,
    );
  }

  /// Updates all [StateOpen]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateOpen>> update(
    _is.DatabaseSession session,
    List<StateOpen> rows, {
    _is.ColumnSelections<StateOpenTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<StateOpen>(
      rows,
      columns: columns?.call(StateOpen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [StateOpen]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<StateOpen> updateRow(
    _is.DatabaseSession session,
    StateOpen row, {
    _is.ColumnSelections<StateOpenTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<StateOpen>(
      row,
      columns: columns?.call(StateOpen.t),
      transaction: transaction,
    );
  }

  /// Updates a single [StateOpen] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<StateOpen?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<StateOpenUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<StateOpen>(
      id,
      columnValues: columnValues(StateOpen.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [StateOpen]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateOpen>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<StateOpenUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<StateOpenTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<StateOpen>(
      columnValues: columnValues(StateOpen.t.updateTable),
      where: where(StateOpen.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [StateOpen]s in the list and returns the deleted rows.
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
  Future<List<StateOpen>> delete(
    _is.DatabaseSession session,
    List<StateOpen> rows, {
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<StateOpen>(
      rows,
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [StateOpen].
  Future<StateOpen> deleteRow(
    _is.DatabaseSession session,
    StateOpen row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<StateOpen>(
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
  Future<List<StateOpen>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateOpenTable> where,
    _is.OrderByBuilder<StateOpenTable>? orderBy,
    _is.OrderByListBuilder<StateOpenTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<StateOpen>(
      where: where(StateOpen.t),
      orderBy: orderBy?.call(StateOpen.t),
      orderByList: orderByList?.call(StateOpen.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateOpenTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<StateOpen>(
      where: where?.call(StateOpen.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [StateOpen] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateOpenTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<StateOpen>(
      where: where(StateOpen.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
