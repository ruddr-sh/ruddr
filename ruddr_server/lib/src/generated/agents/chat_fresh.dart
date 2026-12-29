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

/// One Start fresh of a chat's agent (S101; agents.md, Start fresh): a new
/// session in the same chat, its line in the chat's history, and in its
/// coordinator's for a member, who is owed a line of the watch saying so.
/// Undo takes it away.
abstract class ChatFresh
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatFresh._({
    this.id,
    required this.chatId,
    required this.at,
    this.fromSession,
    this.toldAt,
  });

  factory ChatFresh({
    int? id,
    required int chatId,
    required DateTime at,
    String? fromSession,
    DateTime? toldAt,
  }) = _ChatFreshImpl;

  factory ChatFresh.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatFresh(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      fromSession: jsonSerialization['fromSession'] as String?,
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
    );
  }

  static final t = ChatFreshTable();

  static const db = ChatFreshRepository._();

  @override
  int? id;

  int chatId;

  /// When the new session's agent came in, in UTC.
  DateTime at;

  /// The session Undo resumes: the one it left, or, where nothing was said
  /// in that one, what the Start fresh before it left; empty for neither
  /// (S770). Null for one its role or its routine started, with no Undo.
  String? fromSession;

  /// When its line went into its coordinator's agent, typed in; null
  /// while it's owed, and for a chat of no team. [at] for
  /// one its role started (S125), which owes its coordinator none.
  DateTime? toldAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatFresh]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatFresh copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    String? fromSession,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatFresh',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      if (fromSession != null) 'fromSession': fromSession,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatFresh',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      if (fromSession != null) 'fromSession': fromSession,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  static ChatFreshInclude include() {
    return ChatFreshInclude._();
  }

  static ChatFreshIncludeList includeList({
    _is.WhereExpressionBuilder<ChatFreshTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    ChatFreshInclude? include,
  }) {
    return ChatFreshIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatFreshImpl extends ChatFresh {
  _ChatFreshImpl({
    int? id,
    required int chatId,
    required DateTime at,
    String? fromSession,
    DateTime? toldAt,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         fromSession: fromSession,
         toldAt: toldAt,
       );

  /// Returns a shallow copy of this [ChatFresh]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatFresh copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    Object? fromSession = _Undefined,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
  }) {
    return ChatFresh(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      fromSession: fromSession is String? ? fromSession : this.fromSession,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
    );
  }
}

class ChatFreshUpdateTable extends _is.UpdateTable<ChatFreshTable> {
  ChatFreshUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> fromSession(String? value) => _is.ColumnValue(
    table.fromSession,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );
}

class ChatFreshTable extends _is.Table<int?> {
  ChatFreshTable({super.tableRelation}) : super(tableName: 'chat_fresh') {
    updateTable = ChatFreshUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    fromSession = _is.ColumnString(
      'fromSession',
      this,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
  }

  late final ChatFreshUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// When the new session's agent came in, in UTC.
  late final _is.ColumnDateTime at;

  /// The session Undo resumes: the one it left, or, where nothing was said
  /// in that one, what the Start fresh before it left; empty for neither
  /// (S770). Null for one its role or its routine started, with no Undo.
  late final _is.ColumnString fromSession;

  /// When its line went into its coordinator's agent, typed in; null
  /// while it's owed, and for a chat of no team. [at] for
  /// one its role started (S125), which owes its coordinator none.
  late final _is.ColumnDateTime toldAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    fromSession,
    toldAt,
  ];
}

class ChatFreshInclude extends _is.IncludeObject {
  ChatFreshInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatFresh.t;
}

class ChatFreshIncludeList extends _is.IncludeList {
  ChatFreshIncludeList._({
    _is.WhereExpressionBuilder<ChatFreshTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatFresh.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatFresh.t;
}

class ChatFreshRepository {
  const ChatFreshRepository._();

  /// Returns a list of [ChatFresh]s matching the given query parameters.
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
  Future<List<ChatFresh>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatFreshTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatFresh>(
      where: where?.call(ChatFresh.t),
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatFresh]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatFresh.t`.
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
  _ida.Stream<List<ChatFresh>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatFreshTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatFresh>(
      where: where?.call(ChatFresh.t),
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatFresh] matching the given query parameters.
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
  Future<ChatFresh?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatFreshTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatFresh>(
      where: where?.call(ChatFresh.t),
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatFresh] by its [id] or null if no such row exists.
  Future<ChatFresh?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatFresh>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatFresh]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatFresh]s will have their `id` fields set.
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
  Future<List<ChatFresh>> insert(
    _is.DatabaseSession session,
    List<ChatFresh> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatFresh>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatFresh] and returns the inserted row.
  ///
  /// The returned [ChatFresh] will have its `id` field set.
  Future<ChatFresh> insertRow(
    _is.DatabaseSession session,
    ChatFresh row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatFresh>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatFresh]s in the list and returns the resulting rows.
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
  /// The returned [ChatFresh]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatFresh>> upsert(
    _is.DatabaseSession session,
    List<ChatFresh> rows, {
    required _is.ColumnSelections<ChatFreshTable> conflictColumns,
    _is.ColumnSelections<ChatFreshTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatFreshTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatFresh>(
      rows,
      conflictColumns: conflictColumns(ChatFresh.t),
      updateColumns: updateColumns?.call(ChatFresh.t),
      updateWhere: updateWhere?.call(ChatFresh.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatFresh] and returns the resulting row.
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
  /// The returned [ChatFresh] will have its `id` field set.
  Future<ChatFresh?> upsertRow(
    _is.DatabaseSession session,
    ChatFresh row, {
    required _is.ColumnSelections<ChatFreshTable> conflictColumns,
    _is.ColumnSelections<ChatFreshTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatFreshTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatFresh>(
      row,
      conflictColumns: conflictColumns(ChatFresh.t),
      updateColumns: updateColumns?.call(ChatFresh.t),
      updateWhere: updateWhere?.call(ChatFresh.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatFresh]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatFresh>> update(
    _is.DatabaseSession session,
    List<ChatFresh> rows, {
    _is.ColumnSelections<ChatFreshTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatFresh>(
      rows,
      columns: columns?.call(ChatFresh.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatFresh]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatFresh> updateRow(
    _is.DatabaseSession session,
    ChatFresh row, {
    _is.ColumnSelections<ChatFreshTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatFresh>(
      row,
      columns: columns?.call(ChatFresh.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatFresh] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatFresh?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatFreshUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatFresh>(
      id,
      columnValues: columnValues(ChatFresh.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatFresh]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatFresh>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatFreshUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatFreshTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatFresh>(
      columnValues: columnValues(ChatFresh.t.updateTable),
      where: where(ChatFresh.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatFresh]s in the list and returns the deleted rows.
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
  Future<List<ChatFresh>> delete(
    _is.DatabaseSession session,
    List<ChatFresh> rows, {
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatFresh>(
      rows,
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatFresh].
  Future<ChatFresh> deleteRow(
    _is.DatabaseSession session,
    ChatFresh row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatFresh>(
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
  Future<List<ChatFresh>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatFreshTable> where,
    _is.OrderByBuilder<ChatFreshTable>? orderBy,
    _is.OrderByListBuilder<ChatFreshTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatFresh>(
      where: where(ChatFresh.t),
      orderBy: orderBy?.call(ChatFresh.t),
      orderByList: orderByList?.call(ChatFresh.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatFreshTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatFresh>(
      where: where?.call(ChatFresh.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatFresh] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatFreshTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatFresh>(
      where: where(ChatFresh.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
