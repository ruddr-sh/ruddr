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
import '../transcripts/chat_item_kind.dart' as _it44mc1y;

/// A line of your housekeeping (S358; SPEC §20, Your housekeeping, when
/// you ask; design page 46, house a), from the server's records as its
/// pauses' and switches' are: what it changed for an agent's call of
/// `ruddr chat` or `ruddr project`, kept in the calling agent's chat once
/// the change succeeded, never for one refused. Its line reads "Renamed
/// this chat to “Payments” · on your ask".
abstract class HouseLine
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  HouseLine._({
    this.id,
    required this.chatId,
    required this.at,
    required this.kind,
    this.toName,
    this.toChatId,
    this.text,
  });

  factory HouseLine({
    int? id,
    required int chatId,
    required DateTime at,
    required _it44mc1y.ChatItemKind kind,
    String? toName,
    int? toChatId,
    String? text,
  }) = _HouseLineImpl;

  factory HouseLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return HouseLine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      kind: _it44mc1y.ChatItemKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      toName: jsonSerialization['toName'] as String?,
      toChatId: jsonSerialization['toChatId'] as int?,
      text: jsonSerialization['text'] as String?,
    );
  }

  static final t = HouseLineTable();

  static const db = HouseLineRepository._();

  @override
  int? id;

  /// The calling agent's chat, whose line it is.
  int chatId;

  /// When the change succeeded, in UTC.
  DateTime at;

  /// What it changed: ChatItemKind.renamedChat to wroteNote.
  _it44mc1y.ChatItemKind kind;

  /// The name the chat or the project showed just before the change, a
  /// made project's folder as the call named it; null for the caller's
  /// own chat, and for a chat that showed none.
  String? toName;

  /// The chat it changed, the caller's own included; null for a
  /// project's line.
  int? toChatId;

  /// The chat's or the project's new name, the colour, or the note's
  /// title; null for an archive or a delete.
  String? text;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [HouseLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  HouseLine copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    _it44mc1y.ChatItemKind? kind,
    String? toName,
    int? toChatId,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HouseLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'kind': kind.toJson(),
      if (toName != null) 'toName': toName,
      if (toChatId != null) 'toChatId': toChatId,
      if (text != null) 'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static HouseLineInclude include() {
    return HouseLineInclude._();
  }

  static HouseLineIncludeList includeList({
    _is.WhereExpressionBuilder<HouseLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    HouseLineInclude? include,
  }) {
    return HouseLineIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _HouseLineImpl extends HouseLine {
  _HouseLineImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required _it44mc1y.ChatItemKind kind,
    String? toName,
    int? toChatId,
    String? text,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         kind: kind,
         toName: toName,
         toChatId: toChatId,
         text: text,
       );

  /// Returns a shallow copy of this [HouseLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  HouseLine copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    _it44mc1y.ChatItemKind? kind,
    Object? toName = _Undefined,
    Object? toChatId = _Undefined,
    Object? text = _Undefined,
  }) {
    return HouseLine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      kind: kind ?? this.kind,
      toName: toName is String? ? toName : this.toName,
      toChatId: toChatId is int? ? toChatId : this.toChatId,
      text: text is String? ? text : this.text,
    );
  }
}

class HouseLineUpdateTable extends _is.UpdateTable<HouseLineTable> {
  HouseLineUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<_it44mc1y.ChatItemKind, _it44mc1y.ChatItemKind> kind(
    _it44mc1y.ChatItemKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<String, String> toName(String? value) => _is.ColumnValue(
    table.toName,
    value,
  );

  _is.ColumnValue<int, int> toChatId(int? value) => _is.ColumnValue(
    table.toChatId,
    value,
  );

  _is.ColumnValue<String, String> text(String? value) => _is.ColumnValue(
    table.text,
    value,
  );
}

class HouseLineTable extends _is.Table<int?> {
  HouseLineTable({super.tableRelation}) : super(tableName: 'house_line') {
    updateTable = HouseLineUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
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
    toName = _is.ColumnString(
      'toName',
      this,
    );
    toChatId = _is.ColumnInt(
      'toChatId',
      this,
    );
    text = _is.ColumnString(
      'text',
      this,
    );
  }

  late final HouseLineUpdateTable updateTable;

  /// The calling agent's chat, whose line it is.
  late final _is.ColumnInt chatId;

  /// When the change succeeded, in UTC.
  late final _is.ColumnDateTime at;

  /// What it changed: ChatItemKind.renamedChat to wroteNote.
  late final _is.ColumnEnum<_it44mc1y.ChatItemKind> kind;

  /// The name the chat or the project showed just before the change, a
  /// made project's folder as the call named it; null for the caller's
  /// own chat, and for a chat that showed none.
  late final _is.ColumnString toName;

  /// The chat it changed, the caller's own included; null for a
  /// project's line.
  late final _is.ColumnInt toChatId;

  /// The chat's or the project's new name, the colour, or the note's
  /// title; null for an archive or a delete.
  late final _is.ColumnString text;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    kind,
    toName,
    toChatId,
    text,
  ];
}

class HouseLineInclude extends _is.IncludeObject {
  HouseLineInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => HouseLine.t;
}

class HouseLineIncludeList extends _is.IncludeList {
  HouseLineIncludeList._({
    _is.WhereExpressionBuilder<HouseLineTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(HouseLine.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => HouseLine.t;
}

class HouseLineRepository {
  const HouseLineRepository._();

  /// Returns a list of [HouseLine]s matching the given query parameters.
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
  Future<List<HouseLine>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HouseLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<HouseLine>(
      where: where?.call(HouseLine.t),
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [HouseLine]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `HouseLine.t`.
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
  _ida.Stream<List<HouseLine>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HouseLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<HouseLine>(
      where: where?.call(HouseLine.t),
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [HouseLine] matching the given query parameters.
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
  Future<HouseLine?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HouseLineTable>? where,
    int? offset,
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<HouseLine>(
      where: where?.call(HouseLine.t),
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [HouseLine] by its [id] or null if no such row exists.
  Future<HouseLine?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<HouseLine>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [HouseLine]s in the list and returns the inserted rows.
  ///
  /// The returned [HouseLine]s will have their `id` fields set.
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
  Future<List<HouseLine>> insert(
    _is.DatabaseSession session,
    List<HouseLine> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<HouseLine>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [HouseLine] and returns the inserted row.
  ///
  /// The returned [HouseLine] will have its `id` field set.
  Future<HouseLine> insertRow(
    _is.DatabaseSession session,
    HouseLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<HouseLine>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [HouseLine]s in the list and returns the resulting rows.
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
  /// The returned [HouseLine]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HouseLine>> upsert(
    _is.DatabaseSession session,
    List<HouseLine> rows, {
    required _is.ColumnSelections<HouseLineTable> conflictColumns,
    _is.ColumnSelections<HouseLineTable>? updateColumns,
    _is.WhereExpressionBuilder<HouseLineTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<HouseLine>(
      rows,
      conflictColumns: conflictColumns(HouseLine.t),
      updateColumns: updateColumns?.call(HouseLine.t),
      updateWhere: updateWhere?.call(HouseLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [HouseLine] and returns the resulting row.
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
  /// The returned [HouseLine] will have its `id` field set.
  Future<HouseLine?> upsertRow(
    _is.DatabaseSession session,
    HouseLine row, {
    required _is.ColumnSelections<HouseLineTable> conflictColumns,
    _is.ColumnSelections<HouseLineTable>? updateColumns,
    _is.WhereExpressionBuilder<HouseLineTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<HouseLine>(
      row,
      conflictColumns: conflictColumns(HouseLine.t),
      updateColumns: updateColumns?.call(HouseLine.t),
      updateWhere: updateWhere?.call(HouseLine.t),
      transaction: transaction,
    );
  }

  /// Updates all [HouseLine]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HouseLine>> update(
    _is.DatabaseSession session,
    List<HouseLine> rows, {
    _is.ColumnSelections<HouseLineTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<HouseLine>(
      rows,
      columns: columns?.call(HouseLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [HouseLine]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<HouseLine> updateRow(
    _is.DatabaseSession session,
    HouseLine row, {
    _is.ColumnSelections<HouseLineTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<HouseLine>(
      row,
      columns: columns?.call(HouseLine.t),
      transaction: transaction,
    );
  }

  /// Updates a single [HouseLine] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<HouseLine?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<HouseLineUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<HouseLine>(
      id,
      columnValues: columnValues(HouseLine.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [HouseLine]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HouseLine>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<HouseLineUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<HouseLineTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<HouseLine>(
      columnValues: columnValues(HouseLine.t.updateTable),
      where: where(HouseLine.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [HouseLine]s in the list and returns the deleted rows.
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
  Future<List<HouseLine>> delete(
    _is.DatabaseSession session,
    List<HouseLine> rows, {
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<HouseLine>(
      rows,
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [HouseLine].
  Future<HouseLine> deleteRow(
    _is.DatabaseSession session,
    HouseLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<HouseLine>(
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
  Future<List<HouseLine>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HouseLineTable> where,
    _is.OrderByBuilder<HouseLineTable>? orderBy,
    _is.OrderByListBuilder<HouseLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<HouseLine>(
      where: where(HouseLine.t),
      orderBy: orderBy?.call(HouseLine.t),
      orderByList: orderByList?.call(HouseLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HouseLineTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<HouseLine>(
      where: where?.call(HouseLine.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [HouseLine] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HouseLineTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<HouseLine>(
      where: where(HouseLine.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
