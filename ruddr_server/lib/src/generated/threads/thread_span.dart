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
import '../threads/thread_span_kind.dart' as _ies1jb6m;

/// Where some of a thread's lines lie in its chat's transcript (S94), by
/// their bytes, never their words (SPEC §6): the chat's pages leave out a
/// message's and a turn's, and the thread's pages read them.
abstract class ThreadSpan
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ThreadSpan._({
    this.id,
    required this.threadId,
    required this.chatId,
    required this.path,
    required this.start,
    this.end,
    required this.at,
    required this.kind,
    bool? answered,
  }) : answered = answered ?? false;

  factory ThreadSpan({
    int? id,
    required int threadId,
    required int chatId,
    required String path,
    required int start,
    int? end,
    required DateTime at,
    required _ies1jb6m.ThreadSpanKind kind,
    bool? answered,
  }) = _ThreadSpanImpl;

  factory ThreadSpan.fromJson(Map<String, dynamic> jsonSerialization) {
    return ThreadSpan(
      id: jsonSerialization['id'] as int?,
      threadId: jsonSerialization['threadId'] as int,
      chatId: jsonSerialization['chatId'] as int,
      path: jsonSerialization['path'] as String,
      start: jsonSerialization['start'] as int,
      end: jsonSerialization['end'] as int?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      kind: _ies1jb6m.ThreadSpanKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      answered: jsonSerialization['answered'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['answered']),
    );
  }

  static final t = ThreadSpanTable();

  static const db = ThreadSpanRepository._();

  @override
  int? id;

  /// The thread whose lines they are.
  int threadId;

  /// Its chat.
  int chatId;

  /// The transcript they're in, by its path.
  String path;

  /// Where its first line starts.
  int start;

  /// Where the line after its last starts: its end. Null while its turn
  /// goes on.
  int? end;

  /// When its first line came, in UTC: the spans of a thread are read in
  /// this order.
  DateTime at;

  /// What it holds.
  _ies1jb6m.ThreadSpanKind kind;

  /// A turn's: whether its agent's words came in it yet, which counted
  /// it among the thread's replies.
  bool answered;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ThreadSpan]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ThreadSpan copyWith({
    int? id,
    int? threadId,
    int? chatId,
    String? path,
    int? start,
    int? end,
    DateTime? at,
    _ies1jb6m.ThreadSpanKind? kind,
    bool? answered,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ThreadSpan',
      if (id != null) 'id': id,
      'threadId': threadId,
      'chatId': chatId,
      'path': path,
      'start': start,
      if (end != null) 'end': end,
      'at': at.toJson(),
      'kind': kind.toJson(),
      'answered': answered,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ThreadSpanInclude include() {
    return ThreadSpanInclude._();
  }

  static ThreadSpanIncludeList includeList({
    _is.WhereExpressionBuilder<ThreadSpanTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    ThreadSpanInclude? include,
  }) {
    return ThreadSpanIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ThreadSpanImpl extends ThreadSpan {
  _ThreadSpanImpl({
    int? id,
    required int threadId,
    required int chatId,
    required String path,
    required int start,
    int? end,
    required DateTime at,
    required _ies1jb6m.ThreadSpanKind kind,
    bool? answered,
  }) : super._(
         id: id,
         threadId: threadId,
         chatId: chatId,
         path: path,
         start: start,
         end: end,
         at: at,
         kind: kind,
         answered: answered,
       );

  /// Returns a shallow copy of this [ThreadSpan]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ThreadSpan copyWith({
    Object? id = _Undefined,
    int? threadId,
    int? chatId,
    String? path,
    int? start,
    Object? end = _Undefined,
    DateTime? at,
    _ies1jb6m.ThreadSpanKind? kind,
    bool? answered,
  }) {
    return ThreadSpan(
      id: id is int? ? id : this.id,
      threadId: threadId ?? this.threadId,
      chatId: chatId ?? this.chatId,
      path: path ?? this.path,
      start: start ?? this.start,
      end: end is int? ? end : this.end,
      at: at ?? this.at,
      kind: kind ?? this.kind,
      answered: answered ?? this.answered,
    );
  }
}

class ThreadSpanUpdateTable extends _is.UpdateTable<ThreadSpanTable> {
  ThreadSpanUpdateTable(super.table);

  _is.ColumnValue<int, int> threadId(int value) => _is.ColumnValue(
    table.threadId,
    value,
  );

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> path(String value) => _is.ColumnValue(
    table.path,
    value,
  );

  _is.ColumnValue<int, int> start(int value) => _is.ColumnValue(
    table.start,
    value,
  );

  _is.ColumnValue<int, int> end(int? value) => _is.ColumnValue(
    table.end,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<_ies1jb6m.ThreadSpanKind, _ies1jb6m.ThreadSpanKind> kind(
    _ies1jb6m.ThreadSpanKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<bool, bool> answered(bool value) => _is.ColumnValue(
    table.answered,
    value,
  );
}

class ThreadSpanTable extends _is.Table<int?> {
  ThreadSpanTable({super.tableRelation}) : super(tableName: 'thread_span') {
    updateTable = ThreadSpanUpdateTable(this);
    threadId = _is.ColumnInt(
      'threadId',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    path = _is.ColumnString(
      'path',
      this,
    );
    start = _is.ColumnInt(
      'start',
      this,
    );
    end = _is.ColumnInt(
      'end',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    answered = _is.ColumnBool(
      'answered',
      this,
      hasDefault: true,
    );
  }

  late final ThreadSpanUpdateTable updateTable;

  /// The thread whose lines they are.
  late final _is.ColumnInt threadId;

  /// Its chat.
  late final _is.ColumnInt chatId;

  /// The transcript they're in, by its path.
  late final _is.ColumnString path;

  /// Where its first line starts.
  late final _is.ColumnInt start;

  /// Where the line after its last starts: its end. Null while its turn
  /// goes on.
  late final _is.ColumnInt end;

  /// When its first line came, in UTC: the spans of a thread are read in
  /// this order.
  late final _is.ColumnDateTime at;

  /// What it holds.
  late final _is.ColumnEnum<_ies1jb6m.ThreadSpanKind> kind;

  /// A turn's: whether its agent's words came in it yet, which counted
  /// it among the thread's replies.
  late final _is.ColumnBool answered;

  @override
  List<_is.Column> get columns => [
    id,
    threadId,
    chatId,
    path,
    start,
    end,
    at,
    kind,
    answered,
  ];
}

class ThreadSpanInclude extends _is.IncludeObject {
  ThreadSpanInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ThreadSpan.t;
}

class ThreadSpanIncludeList extends _is.IncludeList {
  ThreadSpanIncludeList._({
    _is.WhereExpressionBuilder<ThreadSpanTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ThreadSpan.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ThreadSpan.t;
}

class ThreadSpanRepository {
  const ThreadSpanRepository._();

  /// Returns a list of [ThreadSpan]s matching the given query parameters.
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
  Future<List<ThreadSpan>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ThreadSpanTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ThreadSpan>(
      where: where?.call(ThreadSpan.t),
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ThreadSpan]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ThreadSpan.t`.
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
  _ida.Stream<List<ThreadSpan>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ThreadSpanTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ThreadSpan>(
      where: where?.call(ThreadSpan.t),
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ThreadSpan] matching the given query parameters.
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
  Future<ThreadSpan?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ThreadSpanTable>? where,
    int? offset,
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ThreadSpan>(
      where: where?.call(ThreadSpan.t),
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ThreadSpan] by its [id] or null if no such row exists.
  Future<ThreadSpan?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ThreadSpan>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ThreadSpan]s in the list and returns the inserted rows.
  ///
  /// The returned [ThreadSpan]s will have their `id` fields set.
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
  Future<List<ThreadSpan>> insert(
    _is.DatabaseSession session,
    List<ThreadSpan> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ThreadSpan>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ThreadSpan] and returns the inserted row.
  ///
  /// The returned [ThreadSpan] will have its `id` field set.
  Future<ThreadSpan> insertRow(
    _is.DatabaseSession session,
    ThreadSpan row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ThreadSpan>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ThreadSpan]s in the list and returns the resulting rows.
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
  /// The returned [ThreadSpan]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ThreadSpan>> upsert(
    _is.DatabaseSession session,
    List<ThreadSpan> rows, {
    required _is.ColumnSelections<ThreadSpanTable> conflictColumns,
    _is.ColumnSelections<ThreadSpanTable>? updateColumns,
    _is.WhereExpressionBuilder<ThreadSpanTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ThreadSpan>(
      rows,
      conflictColumns: conflictColumns(ThreadSpan.t),
      updateColumns: updateColumns?.call(ThreadSpan.t),
      updateWhere: updateWhere?.call(ThreadSpan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ThreadSpan] and returns the resulting row.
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
  /// The returned [ThreadSpan] will have its `id` field set.
  Future<ThreadSpan?> upsertRow(
    _is.DatabaseSession session,
    ThreadSpan row, {
    required _is.ColumnSelections<ThreadSpanTable> conflictColumns,
    _is.ColumnSelections<ThreadSpanTable>? updateColumns,
    _is.WhereExpressionBuilder<ThreadSpanTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ThreadSpan>(
      row,
      conflictColumns: conflictColumns(ThreadSpan.t),
      updateColumns: updateColumns?.call(ThreadSpan.t),
      updateWhere: updateWhere?.call(ThreadSpan.t),
      transaction: transaction,
    );
  }

  /// Updates all [ThreadSpan]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ThreadSpan>> update(
    _is.DatabaseSession session,
    List<ThreadSpan> rows, {
    _is.ColumnSelections<ThreadSpanTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ThreadSpan>(
      rows,
      columns: columns?.call(ThreadSpan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ThreadSpan]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ThreadSpan> updateRow(
    _is.DatabaseSession session,
    ThreadSpan row, {
    _is.ColumnSelections<ThreadSpanTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ThreadSpan>(
      row,
      columns: columns?.call(ThreadSpan.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ThreadSpan] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ThreadSpan?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ThreadSpanUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ThreadSpan>(
      id,
      columnValues: columnValues(ThreadSpan.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ThreadSpan]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ThreadSpan>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ThreadSpanUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ThreadSpanTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ThreadSpan>(
      columnValues: columnValues(ThreadSpan.t.updateTable),
      where: where(ThreadSpan.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ThreadSpan]s in the list and returns the deleted rows.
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
  Future<List<ThreadSpan>> delete(
    _is.DatabaseSession session,
    List<ThreadSpan> rows, {
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ThreadSpan>(
      rows,
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ThreadSpan].
  Future<ThreadSpan> deleteRow(
    _is.DatabaseSession session,
    ThreadSpan row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ThreadSpan>(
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
  Future<List<ThreadSpan>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ThreadSpanTable> where,
    _is.OrderByBuilder<ThreadSpanTable>? orderBy,
    _is.OrderByListBuilder<ThreadSpanTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ThreadSpan>(
      where: where(ThreadSpan.t),
      orderBy: orderBy?.call(ThreadSpan.t),
      orderByList: orderByList?.call(ThreadSpan.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ThreadSpanTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ThreadSpan>(
      where: where?.call(ThreadSpan.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ThreadSpan] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ThreadSpanTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ThreadSpan>(
      where: where(ThreadSpan.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
