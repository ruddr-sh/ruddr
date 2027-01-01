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
import '../chats/chat_on.dart' as _i419dy3u;

/// What the server keeps of what a chat is on (S1027; [ChatOn]), so that a
/// restart opens its list as it stood, and what ended today stays for its day.
abstract class ChatOnKept
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatOnKept._({
    this.id,
    required this.chatId,
    required this.told,
    required this.off,
    required this.ended,
    required this.opened,
  });

  factory ChatOnKept({
    int? id,
    required int chatId,
    required _i419dy3u.ChatOn told,
    required Map<String, DateTime> off,
    required Map<String, DateTime> ended,
    required Map<String, bool> opened,
  }) = _ChatOnKeptImpl;

  factory ChatOnKept.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatOnKept(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      told: _i9eg9cwp.Protocol().deserialize<_i419dy3u.ChatOn>(
        jsonSerialization['told'],
      ),
      off: _i9eg9cwp.Protocol().deserialize<Map<String, DateTime>>(
        jsonSerialization['off'],
      ),
      ended: _i9eg9cwp.Protocol().deserialize<Map<String, DateTime>>(
        jsonSerialization['ended'],
      ),
      opened: _i9eg9cwp.Protocol().deserialize<Map<String, bool>>(
        jsonSerialization['opened'],
      ),
    );
  }

  static final t = ChatOnKeptTable();

  static const db = ChatOnKeptRepository._();

  @override
  int? id;

  int chatId;

  /// What it was on, as last told.
  _i419dy3u.ChatOn told;

  /// When you took off each one you linked (×), by its address, as
  /// `owner/name#5` in lower case: on it again once you link it after that.
  Map<String, DateTime> off;

  /// When each that ended did, by its address, as [off] has it: one whose day
  /// is over is asked of GitHub no more, until you link it again.
  Map<String, DateTime> ended;

  /// Whether its agent opened each address that a call of its which opens some
  /// printed, by that address: GitHub's answer, which is asked for once.
  Map<String, bool> opened;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatOnKept]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatOnKept copyWith({
    int? id,
    int? chatId,
    _i419dy3u.ChatOn? told,
    Map<String, DateTime>? off,
    Map<String, DateTime>? ended,
    Map<String, bool>? opened,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatOnKept',
      if (id != null) 'id': id,
      'chatId': chatId,
      'told': told.toJson(),
      'off': off.toJson(valueToJson: (v) => v.toJson()),
      'ended': ended.toJson(valueToJson: (v) => v.toJson()),
      'opened': opened.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChatOnKeptInclude include() {
    return ChatOnKeptInclude._();
  }

  static ChatOnKeptIncludeList includeList({
    _is.WhereExpressionBuilder<ChatOnKeptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    ChatOnKeptInclude? include,
  }) {
    return ChatOnKeptIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatOnKeptImpl extends ChatOnKept {
  _ChatOnKeptImpl({
    int? id,
    required int chatId,
    required _i419dy3u.ChatOn told,
    required Map<String, DateTime> off,
    required Map<String, DateTime> ended,
    required Map<String, bool> opened,
  }) : super._(
         id: id,
         chatId: chatId,
         told: told,
         off: off,
         ended: ended,
         opened: opened,
       );

  /// Returns a shallow copy of this [ChatOnKept]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatOnKept copyWith({
    Object? id = _Undefined,
    int? chatId,
    _i419dy3u.ChatOn? told,
    Map<String, DateTime>? off,
    Map<String, DateTime>? ended,
    Map<String, bool>? opened,
  }) {
    return ChatOnKept(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      told: told ?? this.told.copyWith(),
      off:
          off ??
          this.off.map(
            (
              key0,
              value0,
            ) => MapEntry(
              key0,
              value0,
            ),
          ),
      ended:
          ended ??
          this.ended.map(
            (
              key0,
              value0,
            ) => MapEntry(
              key0,
              value0,
            ),
          ),
      opened:
          opened ??
          this.opened.map(
            (
              key0,
              value0,
            ) => MapEntry(
              key0,
              value0,
            ),
          ),
    );
  }
}

class ChatOnKeptUpdateTable extends _is.UpdateTable<ChatOnKeptTable> {
  ChatOnKeptUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_i419dy3u.ChatOn, _i419dy3u.ChatOn> told(
    _i419dy3u.ChatOn value,
  ) => _is.ColumnValue(
    table.told,
    value,
  );

  _is.ColumnValue<Map<String, DateTime>, Map<String, DateTime>> off(
    Map<String, DateTime> value,
  ) => _is.ColumnValue(
    table.off,
    value,
  );

  _is.ColumnValue<Map<String, DateTime>, Map<String, DateTime>> ended(
    Map<String, DateTime> value,
  ) => _is.ColumnValue(
    table.ended,
    value,
  );

  _is.ColumnValue<Map<String, bool>, Map<String, bool>> opened(
    Map<String, bool> value,
  ) => _is.ColumnValue(
    table.opened,
    value,
  );
}

class ChatOnKeptTable extends _is.Table<int?> {
  ChatOnKeptTable({super.tableRelation}) : super(tableName: 'chat_on_kept') {
    updateTable = ChatOnKeptUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    told = _is.ColumnSerializable<_i419dy3u.ChatOn>(
      'told',
      this,
    );
    off = _is.ColumnSerializable<Map<String, DateTime>>(
      'off',
      this,
    );
    ended = _is.ColumnSerializable<Map<String, DateTime>>(
      'ended',
      this,
    );
    opened = _is.ColumnSerializable<Map<String, bool>>(
      'opened',
      this,
    );
  }

  late final ChatOnKeptUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// What it was on, as last told.
  late final _is.ColumnSerializable<_i419dy3u.ChatOn> told;

  /// When you took off each one you linked (×), by its address, as
  /// `owner/name#5` in lower case: on it again once you link it after that.
  late final _is.ColumnSerializable<Map<String, DateTime>> off;

  /// When each that ended did, by its address, as [off] has it: one whose day
  /// is over is asked of GitHub no more, until you link it again.
  late final _is.ColumnSerializable<Map<String, DateTime>> ended;

  /// Whether its agent opened each address that a call of its which opens some
  /// printed, by that address: GitHub's answer, which is asked for once.
  late final _is.ColumnSerializable<Map<String, bool>> opened;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    told,
    off,
    ended,
    opened,
  ];
}

class ChatOnKeptInclude extends _is.IncludeObject {
  ChatOnKeptInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatOnKept.t;
}

class ChatOnKeptIncludeList extends _is.IncludeList {
  ChatOnKeptIncludeList._({
    _is.WhereExpressionBuilder<ChatOnKeptTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatOnKept.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatOnKept.t;
}

class ChatOnKeptRepository {
  const ChatOnKeptRepository._();

  /// Returns a list of [ChatOnKept]s matching the given query parameters.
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
  Future<List<ChatOnKept>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatOnKeptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatOnKept>(
      where: where?.call(ChatOnKept.t),
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatOnKept]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatOnKept.t`.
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
  _ida.Stream<List<ChatOnKept>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatOnKeptTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatOnKept>(
      where: where?.call(ChatOnKept.t),
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatOnKept] matching the given query parameters.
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
  Future<ChatOnKept?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatOnKeptTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatOnKept>(
      where: where?.call(ChatOnKept.t),
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatOnKept] by its [id] or null if no such row exists.
  Future<ChatOnKept?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatOnKept>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatOnKept]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatOnKept]s will have their `id` fields set.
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
  Future<List<ChatOnKept>> insert(
    _is.DatabaseSession session,
    List<ChatOnKept> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatOnKept>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatOnKept] and returns the inserted row.
  ///
  /// The returned [ChatOnKept] will have its `id` field set.
  Future<ChatOnKept> insertRow(
    _is.DatabaseSession session,
    ChatOnKept row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatOnKept>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatOnKept]s in the list and returns the resulting rows.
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
  /// The returned [ChatOnKept]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatOnKept>> upsert(
    _is.DatabaseSession session,
    List<ChatOnKept> rows, {
    required _is.ColumnSelections<ChatOnKeptTable> conflictColumns,
    _is.ColumnSelections<ChatOnKeptTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatOnKeptTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatOnKept>(
      rows,
      conflictColumns: conflictColumns(ChatOnKept.t),
      updateColumns: updateColumns?.call(ChatOnKept.t),
      updateWhere: updateWhere?.call(ChatOnKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatOnKept] and returns the resulting row.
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
  /// The returned [ChatOnKept] will have its `id` field set.
  Future<ChatOnKept?> upsertRow(
    _is.DatabaseSession session,
    ChatOnKept row, {
    required _is.ColumnSelections<ChatOnKeptTable> conflictColumns,
    _is.ColumnSelections<ChatOnKeptTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatOnKeptTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatOnKept>(
      row,
      conflictColumns: conflictColumns(ChatOnKept.t),
      updateColumns: updateColumns?.call(ChatOnKept.t),
      updateWhere: updateWhere?.call(ChatOnKept.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatOnKept]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatOnKept>> update(
    _is.DatabaseSession session,
    List<ChatOnKept> rows, {
    _is.ColumnSelections<ChatOnKeptTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatOnKept>(
      rows,
      columns: columns?.call(ChatOnKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatOnKept]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatOnKept> updateRow(
    _is.DatabaseSession session,
    ChatOnKept row, {
    _is.ColumnSelections<ChatOnKeptTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatOnKept>(
      row,
      columns: columns?.call(ChatOnKept.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatOnKept] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatOnKept?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatOnKeptUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatOnKept>(
      id,
      columnValues: columnValues(ChatOnKept.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatOnKept]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatOnKept>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatOnKeptUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatOnKeptTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatOnKept>(
      columnValues: columnValues(ChatOnKept.t.updateTable),
      where: where(ChatOnKept.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatOnKept]s in the list and returns the deleted rows.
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
  Future<List<ChatOnKept>> delete(
    _is.DatabaseSession session,
    List<ChatOnKept> rows, {
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatOnKept>(
      rows,
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatOnKept].
  Future<ChatOnKept> deleteRow(
    _is.DatabaseSession session,
    ChatOnKept row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatOnKept>(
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
  Future<List<ChatOnKept>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatOnKeptTable> where,
    _is.OrderByBuilder<ChatOnKeptTable>? orderBy,
    _is.OrderByListBuilder<ChatOnKeptTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatOnKept>(
      where: where(ChatOnKept.t),
      orderBy: orderBy?.call(ChatOnKept.t),
      orderByList: orderByList?.call(ChatOnKept.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatOnKeptTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatOnKept>(
      where: where?.call(ChatOnKept.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatOnKept] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatOnKeptTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatOnKept>(
      where: where(ChatOnKept.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
