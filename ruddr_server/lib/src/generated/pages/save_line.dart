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

/// The line a save of your changes to a Markdown file owes its chat
/// (S408; docs.md, Read, Edit, Markdown): the chat holding the page, or
/// the one whose worktree holds the file in Files. It goes once, typed in
/// as a line of the `<ruddr-watch>` message, as a wake's does, never held
/// with your notes: the file changed on disk already.
abstract class SaveLine
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  SaveLine._({
    this.id,
    required this.chatId,
    required this.at,
    required this.line,
    this.toldAt,
  });

  factory SaveLine({
    int? id,
    required int chatId,
    required DateTime at,
    required String line,
    DateTime? toldAt,
  }) = _SaveLineImpl;

  factory SaveLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return SaveLine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      line: jsonSerialization['line'] as String,
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
    );
  }

  static final t = SaveLineTable();

  static const db = SaveLineRepository._();

  @override
  int? id;

  int chatId;

  DateTime at;

  /// The line, its first line naming the file, and each change's lines
  /// under it.
  String line;

  /// When it went in: typed in and taken by hc. Null while it's owed.
  DateTime? toldAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [SaveLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  SaveLine copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    String? line,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SaveLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'line': line,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static SaveLineInclude include() {
    return SaveLineInclude._();
  }

  static SaveLineIncludeList includeList({
    _is.WhereExpressionBuilder<SaveLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    SaveLineInclude? include,
  }) {
    return SaveLineIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SaveLineImpl extends SaveLine {
  _SaveLineImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required String line,
    DateTime? toldAt,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         line: line,
         toldAt: toldAt,
       );

  /// Returns a shallow copy of this [SaveLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  SaveLine copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    String? line,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
  }) {
    return SaveLine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      line: line ?? this.line,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
    );
  }
}

class SaveLineUpdateTable extends _is.UpdateTable<SaveLineTable> {
  SaveLineUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> line(String value) => _is.ColumnValue(
    table.line,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );
}

class SaveLineTable extends _is.Table<int?> {
  SaveLineTable({super.tableRelation}) : super(tableName: 'save_line') {
    updateTable = SaveLineUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    line = _is.ColumnString(
      'line',
      this,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
  }

  late final SaveLineUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnDateTime at;

  /// The line, its first line naming the file, and each change's lines
  /// under it.
  late final _is.ColumnString line;

  /// When it went in: typed in and taken by hc. Null while it's owed.
  late final _is.ColumnDateTime toldAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    line,
    toldAt,
  ];
}

class SaveLineInclude extends _is.IncludeObject {
  SaveLineInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => SaveLine.t;
}

class SaveLineIncludeList extends _is.IncludeList {
  SaveLineIncludeList._({
    _is.WhereExpressionBuilder<SaveLineTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SaveLine.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => SaveLine.t;
}

class SaveLineRepository {
  const SaveLineRepository._();

  /// Returns a list of [SaveLine]s matching the given query parameters.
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
  Future<List<SaveLine>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SaveLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SaveLine>(
      where: where?.call(SaveLine.t),
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SaveLine]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SaveLine.t`.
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
  _ida.Stream<List<SaveLine>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SaveLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SaveLine>(
      where: where?.call(SaveLine.t),
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SaveLine] matching the given query parameters.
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
  Future<SaveLine?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SaveLineTable>? where,
    int? offset,
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SaveLine>(
      where: where?.call(SaveLine.t),
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SaveLine] by its [id] or null if no such row exists.
  Future<SaveLine?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SaveLine>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SaveLine]s in the list and returns the inserted rows.
  ///
  /// The returned [SaveLine]s will have their `id` fields set.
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
  Future<List<SaveLine>> insert(
    _is.DatabaseSession session,
    List<SaveLine> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SaveLine>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SaveLine] and returns the inserted row.
  ///
  /// The returned [SaveLine] will have its `id` field set.
  Future<SaveLine> insertRow(
    _is.DatabaseSession session,
    SaveLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<SaveLine>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [SaveLine]s in the list and returns the resulting rows.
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
  /// The returned [SaveLine]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SaveLine>> upsert(
    _is.DatabaseSession session,
    List<SaveLine> rows, {
    required _is.ColumnSelections<SaveLineTable> conflictColumns,
    _is.ColumnSelections<SaveLineTable>? updateColumns,
    _is.WhereExpressionBuilder<SaveLineTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SaveLine>(
      rows,
      conflictColumns: conflictColumns(SaveLine.t),
      updateColumns: updateColumns?.call(SaveLine.t),
      updateWhere: updateWhere?.call(SaveLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SaveLine] and returns the resulting row.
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
  /// The returned [SaveLine] will have its `id` field set.
  Future<SaveLine?> upsertRow(
    _is.DatabaseSession session,
    SaveLine row, {
    required _is.ColumnSelections<SaveLineTable> conflictColumns,
    _is.ColumnSelections<SaveLineTable>? updateColumns,
    _is.WhereExpressionBuilder<SaveLineTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SaveLine>(
      row,
      conflictColumns: conflictColumns(SaveLine.t),
      updateColumns: updateColumns?.call(SaveLine.t),
      updateWhere: updateWhere?.call(SaveLine.t),
      transaction: transaction,
    );
  }

  /// Updates all [SaveLine]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SaveLine>> update(
    _is.DatabaseSession session,
    List<SaveLine> rows, {
    _is.ColumnSelections<SaveLineTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SaveLine>(
      rows,
      columns: columns?.call(SaveLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SaveLine]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SaveLine> updateRow(
    _is.DatabaseSession session,
    SaveLine row, {
    _is.ColumnSelections<SaveLineTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<SaveLine>(
      row,
      columns: columns?.call(SaveLine.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SaveLine] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SaveLine?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<SaveLineUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<SaveLine>(
      id,
      columnValues: columnValues(SaveLine.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SaveLine]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SaveLine>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<SaveLineUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<SaveLineTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SaveLine>(
      columnValues: columnValues(SaveLine.t.updateTable),
      where: where(SaveLine.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SaveLine]s in the list and returns the deleted rows.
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
  Future<List<SaveLine>> delete(
    _is.DatabaseSession session,
    List<SaveLine> rows, {
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SaveLine>(
      rows,
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SaveLine].
  Future<SaveLine> deleteRow(
    _is.DatabaseSession session,
    SaveLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SaveLine>(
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
  Future<List<SaveLine>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SaveLineTable> where,
    _is.OrderByBuilder<SaveLineTable>? orderBy,
    _is.OrderByListBuilder<SaveLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SaveLine>(
      where: where(SaveLine.t),
      orderBy: orderBy?.call(SaveLine.t),
      orderByList: orderByList?.call(SaveLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SaveLineTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<SaveLine>(
      where: where?.call(SaveLine.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SaveLine] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SaveLineTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SaveLine>(
      where: where(SaveLine.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
