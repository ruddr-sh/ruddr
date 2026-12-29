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

/// An agent's last words of a turn, which its own record never took, as
/// your PC's disk took no writes (S749; loading.md, A disk that takes no
/// writes). SPEC §6's exception: it keeps the words, since nothing else
/// does; its row goes once the agent's record has them.
abstract class HeldWords
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  HeldWords._({
    this.id,
    required this.chatId,
    required this.text,
    required this.at,
  });

  factory HeldWords({
    int? id,
    required int chatId,
    required String text,
    required DateTime at,
  }) = _HeldWordsImpl;

  factory HeldWords.fromJson(Map<String, dynamic> jsonSerialization) {
    return HeldWords(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      text: jsonSerialization['text'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  static final t = HeldWordsTable();

  static const db = HeldWordsRepository._();

  @override
  int? id;

  int chatId;

  String text;

  /// When its agent's turn ended with them: their place in the chat.
  DateTime at;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [HeldWords]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  HeldWords copyWith({
    int? id,
    int? chatId,
    String? text,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HeldWords',
      if (id != null) 'id': id,
      'chatId': chatId,
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static HeldWordsInclude include() {
    return HeldWordsInclude._();
  }

  static HeldWordsIncludeList includeList({
    _is.WhereExpressionBuilder<HeldWordsTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    HeldWordsInclude? include,
  }) {
    return HeldWordsIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _HeldWordsImpl extends HeldWords {
  _HeldWordsImpl({
    int? id,
    required int chatId,
    required String text,
    required DateTime at,
  }) : super._(
         id: id,
         chatId: chatId,
         text: text,
         at: at,
       );

  /// Returns a shallow copy of this [HeldWords]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  HeldWords copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? text,
    DateTime? at,
  }) {
    return HeldWords(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      text: text ?? this.text,
      at: at ?? this.at,
    );
  }
}

class HeldWordsUpdateTable extends _is.UpdateTable<HeldWordsTable> {
  HeldWordsUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> text(String value) => _is.ColumnValue(
    table.text,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );
}

class HeldWordsTable extends _is.Table<int?> {
  HeldWordsTable({super.tableRelation}) : super(tableName: 'held_words') {
    updateTable = HeldWordsUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    text = _is.ColumnString(
      'text',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
  }

  late final HeldWordsUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnString text;

  /// When its agent's turn ended with them: their place in the chat.
  late final _is.ColumnDateTime at;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    text,
    at,
  ];
}

class HeldWordsInclude extends _is.IncludeObject {
  HeldWordsInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => HeldWords.t;
}

class HeldWordsIncludeList extends _is.IncludeList {
  HeldWordsIncludeList._({
    _is.WhereExpressionBuilder<HeldWordsTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(HeldWords.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => HeldWords.t;
}

class HeldWordsRepository {
  const HeldWordsRepository._();

  /// Returns a list of [HeldWords]s matching the given query parameters.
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
  Future<List<HeldWords>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldWordsTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<HeldWords>(
      where: where?.call(HeldWords.t),
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [HeldWords]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `HeldWords.t`.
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
  _ida.Stream<List<HeldWords>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldWordsTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<HeldWords>(
      where: where?.call(HeldWords.t),
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [HeldWords] matching the given query parameters.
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
  Future<HeldWords?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldWordsTable>? where,
    int? offset,
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<HeldWords>(
      where: where?.call(HeldWords.t),
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [HeldWords] by its [id] or null if no such row exists.
  Future<HeldWords?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<HeldWords>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [HeldWords]s in the list and returns the inserted rows.
  ///
  /// The returned [HeldWords]s will have their `id` fields set.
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
  Future<List<HeldWords>> insert(
    _is.DatabaseSession session,
    List<HeldWords> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<HeldWords>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [HeldWords] and returns the inserted row.
  ///
  /// The returned [HeldWords] will have its `id` field set.
  Future<HeldWords> insertRow(
    _is.DatabaseSession session,
    HeldWords row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<HeldWords>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [HeldWords]s in the list and returns the resulting rows.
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
  /// The returned [HeldWords]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HeldWords>> upsert(
    _is.DatabaseSession session,
    List<HeldWords> rows, {
    required _is.ColumnSelections<HeldWordsTable> conflictColumns,
    _is.ColumnSelections<HeldWordsTable>? updateColumns,
    _is.WhereExpressionBuilder<HeldWordsTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<HeldWords>(
      rows,
      conflictColumns: conflictColumns(HeldWords.t),
      updateColumns: updateColumns?.call(HeldWords.t),
      updateWhere: updateWhere?.call(HeldWords.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [HeldWords] and returns the resulting row.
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
  /// The returned [HeldWords] will have its `id` field set.
  Future<HeldWords?> upsertRow(
    _is.DatabaseSession session,
    HeldWords row, {
    required _is.ColumnSelections<HeldWordsTable> conflictColumns,
    _is.ColumnSelections<HeldWordsTable>? updateColumns,
    _is.WhereExpressionBuilder<HeldWordsTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<HeldWords>(
      row,
      conflictColumns: conflictColumns(HeldWords.t),
      updateColumns: updateColumns?.call(HeldWords.t),
      updateWhere: updateWhere?.call(HeldWords.t),
      transaction: transaction,
    );
  }

  /// Updates all [HeldWords]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HeldWords>> update(
    _is.DatabaseSession session,
    List<HeldWords> rows, {
    _is.ColumnSelections<HeldWordsTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<HeldWords>(
      rows,
      columns: columns?.call(HeldWords.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [HeldWords]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<HeldWords> updateRow(
    _is.DatabaseSession session,
    HeldWords row, {
    _is.ColumnSelections<HeldWordsTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<HeldWords>(
      row,
      columns: columns?.call(HeldWords.t),
      transaction: transaction,
    );
  }

  /// Updates a single [HeldWords] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<HeldWords?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<HeldWordsUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<HeldWords>(
      id,
      columnValues: columnValues(HeldWords.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [HeldWords]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HeldWords>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<HeldWordsUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<HeldWordsTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<HeldWords>(
      columnValues: columnValues(HeldWords.t.updateTable),
      where: where(HeldWords.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [HeldWords]s in the list and returns the deleted rows.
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
  Future<List<HeldWords>> delete(
    _is.DatabaseSession session,
    List<HeldWords> rows, {
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<HeldWords>(
      rows,
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [HeldWords].
  Future<HeldWords> deleteRow(
    _is.DatabaseSession session,
    HeldWords row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<HeldWords>(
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
  Future<List<HeldWords>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HeldWordsTable> where,
    _is.OrderByBuilder<HeldWordsTable>? orderBy,
    _is.OrderByListBuilder<HeldWordsTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<HeldWords>(
      where: where(HeldWords.t),
      orderBy: orderBy?.call(HeldWords.t),
      orderByList: orderByList?.call(HeldWords.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldWordsTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<HeldWords>(
      where: where?.call(HeldWords.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [HeldWords] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HeldWordsTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<HeldWords>(
      where: where(HeldWords.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
