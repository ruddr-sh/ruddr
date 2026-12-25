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

/// A call of yours the app sent with its id that gives no agent a message
/// of its own to keep it by, as a message staged, an agent's answer you
/// report or a note posted as an issue (S714; SPEC §12.1, What you send
/// acts once): the same id again, across a restart too, is answered by
/// what this keeps, and does nothing. Kept a day, as a message's is
/// (SentMessage).
abstract class TakenCall
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  TakenCall._({
    this.id,
    required this.sendId,
    required this.at,
    this.answer,
  });

  factory TakenCall({
    int? id,
    required String sendId,
    required DateTime at,
    String? answer,
  }) = _TakenCallImpl;

  factory TakenCall.fromJson(Map<String, dynamic> jsonSerialization) {
    return TakenCall(
      id: jsonSerialization['id'] as int?,
      sendId: jsonSerialization['sendId'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      answer: jsonSerialization['answer'] as String?,
    );
  }

  static final t = TakenCallTable();

  static const db = TakenCallRepository._();

  @override
  int? id;

  /// The id the app gave the call.
  String sendId;

  /// When it was taken, in UTC.
  DateTime at;

  /// What it was answered, as JSON; null where the same id again needs none
  /// to answer, as an answer you reported, which was sent.
  String? answer;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [TakenCall]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  TakenCall copyWith({
    int? id,
    String? sendId,
    DateTime? at,
    String? answer,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TakenCall',
      if (id != null) 'id': id,
      'sendId': sendId,
      'at': at.toJson(),
      if (answer != null) 'answer': answer,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static TakenCallInclude include() {
    return TakenCallInclude._();
  }

  static TakenCallIncludeList includeList({
    _is.WhereExpressionBuilder<TakenCallTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    TakenCallInclude? include,
  }) {
    return TakenCallIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TakenCallImpl extends TakenCall {
  _TakenCallImpl({
    int? id,
    required String sendId,
    required DateTime at,
    String? answer,
  }) : super._(
         id: id,
         sendId: sendId,
         at: at,
         answer: answer,
       );

  /// Returns a shallow copy of this [TakenCall]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  TakenCall copyWith({
    Object? id = _Undefined,
    String? sendId,
    DateTime? at,
    Object? answer = _Undefined,
  }) {
    return TakenCall(
      id: id is int? ? id : this.id,
      sendId: sendId ?? this.sendId,
      at: at ?? this.at,
      answer: answer is String? ? answer : this.answer,
    );
  }
}

class TakenCallUpdateTable extends _is.UpdateTable<TakenCallTable> {
  TakenCallUpdateTable(super.table);

  _is.ColumnValue<String, String> sendId(String value) => _is.ColumnValue(
    table.sendId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> answer(String? value) => _is.ColumnValue(
    table.answer,
    value,
  );
}

class TakenCallTable extends _is.Table<int?> {
  TakenCallTable({super.tableRelation}) : super(tableName: 'taken_call') {
    updateTable = TakenCallUpdateTable(this);
    sendId = _is.ColumnString(
      'sendId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    answer = _is.ColumnString(
      'answer',
      this,
    );
  }

  late final TakenCallUpdateTable updateTable;

  /// The id the app gave the call.
  late final _is.ColumnString sendId;

  /// When it was taken, in UTC.
  late final _is.ColumnDateTime at;

  /// What it was answered, as JSON; null where the same id again needs none
  /// to answer, as an answer you reported, which was sent.
  late final _is.ColumnString answer;

  @override
  List<_is.Column> get columns => [
    id,
    sendId,
    at,
    answer,
  ];
}

class TakenCallInclude extends _is.IncludeObject {
  TakenCallInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => TakenCall.t;
}

class TakenCallIncludeList extends _is.IncludeList {
  TakenCallIncludeList._({
    _is.WhereExpressionBuilder<TakenCallTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(TakenCall.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => TakenCall.t;
}

class TakenCallRepository {
  const TakenCallRepository._();

  /// Returns a list of [TakenCall]s matching the given query parameters.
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
  Future<List<TakenCall>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TakenCallTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<TakenCall>(
      where: where?.call(TakenCall.t),
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [TakenCall]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `TakenCall.t`.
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
  _ida.Stream<List<TakenCall>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TakenCallTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<TakenCall>(
      where: where?.call(TakenCall.t),
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [TakenCall] matching the given query parameters.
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
  Future<TakenCall?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TakenCallTable>? where,
    int? offset,
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<TakenCall>(
      where: where?.call(TakenCall.t),
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [TakenCall] by its [id] or null if no such row exists.
  Future<TakenCall?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<TakenCall>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [TakenCall]s in the list and returns the inserted rows.
  ///
  /// The returned [TakenCall]s will have their `id` fields set.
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
  Future<List<TakenCall>> insert(
    _is.DatabaseSession session,
    List<TakenCall> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<TakenCall>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [TakenCall] and returns the inserted row.
  ///
  /// The returned [TakenCall] will have its `id` field set.
  Future<TakenCall> insertRow(
    _is.DatabaseSession session,
    TakenCall row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<TakenCall>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [TakenCall]s in the list and returns the resulting rows.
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
  /// The returned [TakenCall]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<TakenCall>> upsert(
    _is.DatabaseSession session,
    List<TakenCall> rows, {
    required _is.ColumnSelections<TakenCallTable> conflictColumns,
    _is.ColumnSelections<TakenCallTable>? updateColumns,
    _is.WhereExpressionBuilder<TakenCallTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<TakenCall>(
      rows,
      conflictColumns: conflictColumns(TakenCall.t),
      updateColumns: updateColumns?.call(TakenCall.t),
      updateWhere: updateWhere?.call(TakenCall.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [TakenCall] and returns the resulting row.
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
  /// The returned [TakenCall] will have its `id` field set.
  Future<TakenCall?> upsertRow(
    _is.DatabaseSession session,
    TakenCall row, {
    required _is.ColumnSelections<TakenCallTable> conflictColumns,
    _is.ColumnSelections<TakenCallTable>? updateColumns,
    _is.WhereExpressionBuilder<TakenCallTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<TakenCall>(
      row,
      conflictColumns: conflictColumns(TakenCall.t),
      updateColumns: updateColumns?.call(TakenCall.t),
      updateWhere: updateWhere?.call(TakenCall.t),
      transaction: transaction,
    );
  }

  /// Updates all [TakenCall]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<TakenCall>> update(
    _is.DatabaseSession session,
    List<TakenCall> rows, {
    _is.ColumnSelections<TakenCallTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<TakenCall>(
      rows,
      columns: columns?.call(TakenCall.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [TakenCall]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<TakenCall> updateRow(
    _is.DatabaseSession session,
    TakenCall row, {
    _is.ColumnSelections<TakenCallTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<TakenCall>(
      row,
      columns: columns?.call(TakenCall.t),
      transaction: transaction,
    );
  }

  /// Updates a single [TakenCall] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<TakenCall?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<TakenCallUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<TakenCall>(
      id,
      columnValues: columnValues(TakenCall.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [TakenCall]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<TakenCall>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<TakenCallUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<TakenCallTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<TakenCall>(
      columnValues: columnValues(TakenCall.t.updateTable),
      where: where(TakenCall.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [TakenCall]s in the list and returns the deleted rows.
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
  Future<List<TakenCall>> delete(
    _is.DatabaseSession session,
    List<TakenCall> rows, {
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<TakenCall>(
      rows,
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [TakenCall].
  Future<TakenCall> deleteRow(
    _is.DatabaseSession session,
    TakenCall row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<TakenCall>(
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
  Future<List<TakenCall>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TakenCallTable> where,
    _is.OrderByBuilder<TakenCallTable>? orderBy,
    _is.OrderByListBuilder<TakenCallTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<TakenCall>(
      where: where(TakenCall.t),
      orderBy: orderBy?.call(TakenCall.t),
      orderByList: orderByList?.call(TakenCall.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TakenCallTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<TakenCall>(
      where: where?.call(TakenCall.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [TakenCall] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TakenCallTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<TakenCall>(
      where: where(TakenCall.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
