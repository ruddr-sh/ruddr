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

/// One of your picks of what a chat's agent runs on, where its session
/// took it (S85; picker.md, When a pick applies): its agent took the
/// commands the server typed for it, or its resume came back on it. Its
/// chat's line, "Opus · high from here", comes from it. The model by the
/// name its card showed then.
abstract class ChatPick
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatPick._({
    this.id,
    required this.chatId,
    required this.at,
    required this.model,
    required this.effort,
  });

  factory ChatPick({
    int? id,
    required int chatId,
    required DateTime at,
    required String model,
    required String effort,
  }) = _ChatPickImpl;

  factory ChatPick.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPick(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      model: jsonSerialization['model'] as String,
      effort: jsonSerialization['effort'] as String,
    );
  }

  static final t = ChatPickTable();

  static const db = ChatPickRepository._();

  @override
  int? id;

  int chatId;

  DateTime at;

  String model;

  String effort;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatPick]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatPick copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    String? model,
    String? effort,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPick',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'model': model,
      'effort': effort,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPick',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'model': model,
      'effort': effort,
    };
  }

  static ChatPickInclude include() {
    return ChatPickInclude._();
  }

  static ChatPickIncludeList includeList({
    _is.WhereExpressionBuilder<ChatPickTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    ChatPickInclude? include,
  }) {
    return ChatPickIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatPickImpl extends ChatPick {
  _ChatPickImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required String model,
    required String effort,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         model: model,
         effort: effort,
       );

  /// Returns a shallow copy of this [ChatPick]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatPick copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    String? model,
    String? effort,
  }) {
    return ChatPick(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      model: model ?? this.model,
      effort: effort ?? this.effort,
    );
  }
}

class ChatPickUpdateTable extends _is.UpdateTable<ChatPickTable> {
  ChatPickUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> model(String value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<String, String> effort(String value) => _is.ColumnValue(
    table.effort,
    value,
  );
}

class ChatPickTable extends _is.Table<int?> {
  ChatPickTable({super.tableRelation}) : super(tableName: 'chat_pick') {
    updateTable = ChatPickUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    effort = _is.ColumnString(
      'effort',
      this,
    );
  }

  late final ChatPickUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnDateTime at;

  late final _is.ColumnString model;

  late final _is.ColumnString effort;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    model,
    effort,
  ];
}

class ChatPickInclude extends _is.IncludeObject {
  ChatPickInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatPick.t;
}

class ChatPickIncludeList extends _is.IncludeList {
  ChatPickIncludeList._({
    _is.WhereExpressionBuilder<ChatPickTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatPick.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatPick.t;
}

class ChatPickRepository {
  const ChatPickRepository._();

  /// Returns a list of [ChatPick]s matching the given query parameters.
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
  Future<List<ChatPick>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatPickTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatPick>(
      where: where?.call(ChatPick.t),
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatPick]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatPick.t`.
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
  _ida.Stream<List<ChatPick>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatPickTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatPick>(
      where: where?.call(ChatPick.t),
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatPick] matching the given query parameters.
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
  Future<ChatPick?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatPickTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatPick>(
      where: where?.call(ChatPick.t),
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatPick] by its [id] or null if no such row exists.
  Future<ChatPick?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatPick>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatPick]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatPick]s will have their `id` fields set.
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
  Future<List<ChatPick>> insert(
    _is.DatabaseSession session,
    List<ChatPick> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatPick>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatPick] and returns the inserted row.
  ///
  /// The returned [ChatPick] will have its `id` field set.
  Future<ChatPick> insertRow(
    _is.DatabaseSession session,
    ChatPick row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatPick>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatPick]s in the list and returns the resulting rows.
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
  /// The returned [ChatPick]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatPick>> upsert(
    _is.DatabaseSession session,
    List<ChatPick> rows, {
    required _is.ColumnSelections<ChatPickTable> conflictColumns,
    _is.ColumnSelections<ChatPickTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatPickTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatPick>(
      rows,
      conflictColumns: conflictColumns(ChatPick.t),
      updateColumns: updateColumns?.call(ChatPick.t),
      updateWhere: updateWhere?.call(ChatPick.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatPick] and returns the resulting row.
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
  /// The returned [ChatPick] will have its `id` field set.
  Future<ChatPick?> upsertRow(
    _is.DatabaseSession session,
    ChatPick row, {
    required _is.ColumnSelections<ChatPickTable> conflictColumns,
    _is.ColumnSelections<ChatPickTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatPickTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatPick>(
      row,
      conflictColumns: conflictColumns(ChatPick.t),
      updateColumns: updateColumns?.call(ChatPick.t),
      updateWhere: updateWhere?.call(ChatPick.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatPick]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatPick>> update(
    _is.DatabaseSession session,
    List<ChatPick> rows, {
    _is.ColumnSelections<ChatPickTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatPick>(
      rows,
      columns: columns?.call(ChatPick.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatPick]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatPick> updateRow(
    _is.DatabaseSession session,
    ChatPick row, {
    _is.ColumnSelections<ChatPickTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatPick>(
      row,
      columns: columns?.call(ChatPick.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatPick] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatPick?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatPickUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatPick>(
      id,
      columnValues: columnValues(ChatPick.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatPick]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatPick>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatPickUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatPickTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatPick>(
      columnValues: columnValues(ChatPick.t.updateTable),
      where: where(ChatPick.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatPick]s in the list and returns the deleted rows.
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
  Future<List<ChatPick>> delete(
    _is.DatabaseSession session,
    List<ChatPick> rows, {
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatPick>(
      rows,
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatPick].
  Future<ChatPick> deleteRow(
    _is.DatabaseSession session,
    ChatPick row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatPick>(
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
  Future<List<ChatPick>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatPickTable> where,
    _is.OrderByBuilder<ChatPickTable>? orderBy,
    _is.OrderByListBuilder<ChatPickTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatPick>(
      where: where(ChatPick.t),
      orderBy: orderBy?.call(ChatPick.t),
      orderByList: orderByList?.call(ChatPick.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatPickTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatPick>(
      where: where?.call(ChatPick.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatPick] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatPickTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatPick>(
      where: where(ChatPick.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
