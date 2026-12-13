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

/// A line a unit's step owes a chat (S79): the work handed on to a member,
/// or what wakes the coordinator. It goes once, as a line of the chat's
/// watch, or typed in as one when no watch waits, as your notes do.
abstract class UnitLine
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  UnitLine._({
    this.id,
    required this.chatId,
    this.unitId,
    required this.at,
    required this.line,
    required this.wakes,
    this.toldAt,
    this.idleChatId,
  });

  factory UnitLine({
    int? id,
    required int chatId,
    int? unitId,
    required DateTime at,
    required String line,
    required bool wakes,
    DateTime? toldAt,
    int? idleChatId,
  }) = _UnitLineImpl;

  factory UnitLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitLine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      unitId: jsonSerialization['unitId'] as int?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      line: jsonSerialization['line'] as String,
      wakes: _is.BoolJsonExtension.fromJson(jsonSerialization['wakes']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
      idleChatId: jsonSerialization['idleChatId'] as int?,
    );
  }

  static final t = UnitLineTable();

  static const db = UnitLineRepository._();

  @override
  int? id;

  int chatId;

  /// The unit whose step owes it; null for a line of the coordinator's
  /// own commit's land, which is no unit's (S227).
  int? unitId;

  DateTime at;

  /// The line, its first line, and any text it carries under it.
  String line;

  /// Whether it wakes the coordinator: such lines wait a minute for those
  /// that come with them, and go as one.
  bool wakes;

  /// When it went in: typed in and taken by hc. Null while it's owed.
  DateTime? toldAt;

  /// A coordinator's wake that its implementer rests with nothing it can
  /// start (S439): that member's chat, until it's handed a unit, whose
  /// hand clears it, so a stretch wakes once, across a restart too. Null
  /// for any other line, and once its member's chat is deleted.
  int? idleChatId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [UnitLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  UnitLine copyWith({
    int? id,
    int? chatId,
    int? unitId,
    DateTime? at,
    String? line,
    bool? wakes,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    int? idleChatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      if (unitId != null) 'unitId': unitId,
      'at': at.toJson(),
      'line': line,
      'wakes': wakes,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (idleChatId != null) 'idleChatId': idleChatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UnitLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      if (unitId != null) 'unitId': unitId,
      'at': at.toJson(),
      'line': line,
      'wakes': wakes,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  static UnitLineInclude include() {
    return UnitLineInclude._();
  }

  static UnitLineIncludeList includeList({
    _is.WhereExpressionBuilder<UnitLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    UnitLineInclude? include,
  }) {
    return UnitLineIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UnitLineImpl extends UnitLine {
  _UnitLineImpl({
    int? id,
    required int chatId,
    int? unitId,
    required DateTime at,
    required String line,
    required bool wakes,
    DateTime? toldAt,
    int? idleChatId,
  }) : super._(
         id: id,
         chatId: chatId,
         unitId: unitId,
         at: at,
         line: line,
         wakes: wakes,
         toldAt: toldAt,
         idleChatId: idleChatId,
       );

  /// Returns a shallow copy of this [UnitLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  UnitLine copyWith({
    Object? id = _Undefined,
    int? chatId,
    Object? unitId = _Undefined,
    DateTime? at,
    String? line,
    bool? wakes,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    Object? idleChatId = _Undefined,
  }) {
    return UnitLine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      unitId: unitId is int? ? unitId : this.unitId,
      at: at ?? this.at,
      line: line ?? this.line,
      wakes: wakes ?? this.wakes,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
      idleChatId: idleChatId is int? ? idleChatId : this.idleChatId,
    );
  }
}

class UnitLineUpdateTable extends _is.UpdateTable<UnitLineTable> {
  UnitLineUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<int, int> unitId(int? value) => _is.ColumnValue(
    table.unitId,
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

  _is.ColumnValue<bool, bool> wakes(bool value) => _is.ColumnValue(
    table.wakes,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );

  _is.ColumnValue<int, int> idleChatId(int? value) => _is.ColumnValue(
    table.idleChatId,
    value,
  );
}

class UnitLineTable extends _is.Table<int?> {
  UnitLineTable({super.tableRelation}) : super(tableName: 'unit_line') {
    updateTable = UnitLineUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    unitId = _is.ColumnInt(
      'unitId',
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
    wakes = _is.ColumnBool(
      'wakes',
      this,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
    idleChatId = _is.ColumnInt(
      'idleChatId',
      this,
    );
  }

  late final UnitLineUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// The unit whose step owes it; null for a line of the coordinator's
  /// own commit's land, which is no unit's (S227).
  late final _is.ColumnInt unitId;

  late final _is.ColumnDateTime at;

  /// The line, its first line, and any text it carries under it.
  late final _is.ColumnString line;

  /// Whether it wakes the coordinator: such lines wait a minute for those
  /// that come with them, and go as one.
  late final _is.ColumnBool wakes;

  /// When it went in: typed in and taken by hc. Null while it's owed.
  late final _is.ColumnDateTime toldAt;

  /// A coordinator's wake that its implementer rests with nothing it can
  /// start (S439): that member's chat, until it's handed a unit, whose
  /// hand clears it, so a stretch wakes once, across a restart too. Null
  /// for any other line, and once its member's chat is deleted.
  late final _is.ColumnInt idleChatId;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    unitId,
    at,
    line,
    wakes,
    toldAt,
    idleChatId,
  ];
}

class UnitLineInclude extends _is.IncludeObject {
  UnitLineInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => UnitLine.t;
}

class UnitLineIncludeList extends _is.IncludeList {
  UnitLineIncludeList._({
    _is.WhereExpressionBuilder<UnitLineTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(UnitLine.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => UnitLine.t;
}

class UnitLineRepository {
  const UnitLineRepository._();

  /// Returns a list of [UnitLine]s matching the given query parameters.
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
  Future<List<UnitLine>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<UnitLine>(
      where: where?.call(UnitLine.t),
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [UnitLine]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `UnitLine.t`.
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
  _ida.Stream<List<UnitLine>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<UnitLine>(
      where: where?.call(UnitLine.t),
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [UnitLine] matching the given query parameters.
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
  Future<UnitLine?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLineTable>? where,
    int? offset,
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<UnitLine>(
      where: where?.call(UnitLine.t),
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [UnitLine] by its [id] or null if no such row exists.
  Future<UnitLine?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<UnitLine>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [UnitLine]s in the list and returns the inserted rows.
  ///
  /// The returned [UnitLine]s will have their `id` fields set.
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
  Future<List<UnitLine>> insert(
    _is.DatabaseSession session,
    List<UnitLine> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<UnitLine>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [UnitLine] and returns the inserted row.
  ///
  /// The returned [UnitLine] will have its `id` field set.
  Future<UnitLine> insertRow(
    _is.DatabaseSession session,
    UnitLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<UnitLine>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [UnitLine]s in the list and returns the resulting rows.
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
  /// The returned [UnitLine]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitLine>> upsert(
    _is.DatabaseSession session,
    List<UnitLine> rows, {
    required _is.ColumnSelections<UnitLineTable> conflictColumns,
    _is.ColumnSelections<UnitLineTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitLineTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<UnitLine>(
      rows,
      conflictColumns: conflictColumns(UnitLine.t),
      updateColumns: updateColumns?.call(UnitLine.t),
      updateWhere: updateWhere?.call(UnitLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [UnitLine] and returns the resulting row.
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
  /// The returned [UnitLine] will have its `id` field set.
  Future<UnitLine?> upsertRow(
    _is.DatabaseSession session,
    UnitLine row, {
    required _is.ColumnSelections<UnitLineTable> conflictColumns,
    _is.ColumnSelections<UnitLineTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitLineTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<UnitLine>(
      row,
      conflictColumns: conflictColumns(UnitLine.t),
      updateColumns: updateColumns?.call(UnitLine.t),
      updateWhere: updateWhere?.call(UnitLine.t),
      transaction: transaction,
    );
  }

  /// Updates all [UnitLine]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitLine>> update(
    _is.DatabaseSession session,
    List<UnitLine> rows, {
    _is.ColumnSelections<UnitLineTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<UnitLine>(
      rows,
      columns: columns?.call(UnitLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [UnitLine]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<UnitLine> updateRow(
    _is.DatabaseSession session,
    UnitLine row, {
    _is.ColumnSelections<UnitLineTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<UnitLine>(
      row,
      columns: columns?.call(UnitLine.t),
      transaction: transaction,
    );
  }

  /// Updates a single [UnitLine] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<UnitLine?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<UnitLineUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<UnitLine>(
      id,
      columnValues: columnValues(UnitLine.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [UnitLine]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitLine>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<UnitLineUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<UnitLineTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<UnitLine>(
      columnValues: columnValues(UnitLine.t.updateTable),
      where: where(UnitLine.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [UnitLine]s in the list and returns the deleted rows.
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
  Future<List<UnitLine>> delete(
    _is.DatabaseSession session,
    List<UnitLine> rows, {
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<UnitLine>(
      rows,
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [UnitLine].
  Future<UnitLine> deleteRow(
    _is.DatabaseSession session,
    UnitLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<UnitLine>(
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
  Future<List<UnitLine>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitLineTable> where,
    _is.OrderByBuilder<UnitLineTable>? orderBy,
    _is.OrderByListBuilder<UnitLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<UnitLine>(
      where: where(UnitLine.t),
      orderBy: orderBy?.call(UnitLine.t),
      orderByList: orderByList?.call(UnitLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitLineTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<UnitLine>(
      where: where?.call(UnitLine.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [UnitLine] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitLineTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<UnitLine>(
      where: where(UnitLine.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
