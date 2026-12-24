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
import '../approvals/approval_end.dart' as _igfy4vhk;
import '../approvals/approval_kind.dart' as _i0hur6u6;

/// An Allow? of a chat's agent (S31), kept from when its card came and,
/// once it went, with what became of it and when, so that its line stands
/// where its card was whenever the chat opens, after a restart too.
/// SPEC §6's exception: it keeps the tool and the one-line summary its card
/// showed, as a held message keeps its text, since nothing else keeps them
/// once the hook clears its ask.
abstract class ApprovalLine
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ApprovalLine._({
    this.id,
    required this.chatId,
    required this.approvalId,
    this.askId,
    required this.agentId,
    required this.kind,
    required this.tool,
    required this.summary,
    required this.requestedAt,
    required this.at,
    this.end,
    this.wentAt,
  });

  factory ApprovalLine({
    int? id,
    required int chatId,
    required String approvalId,
    String? askId,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
    required DateTime at,
    _igfy4vhk.ApprovalEnd? end,
    DateTime? wentAt,
  }) = _ApprovalLineImpl;

  factory ApprovalLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return ApprovalLine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      approvalId: jsonSerialization['approvalId'] as String,
      askId: jsonSerialization['askId'] as String?,
      agentId: jsonSerialization['agentId'] as String,
      kind: _i0hur6u6.ApprovalKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      tool: jsonSerialization['tool'] as String,
      summary: jsonSerialization['summary'] as String,
      requestedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['requestedAt'],
      ),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      end: jsonSerialization['end'] == null
          ? null
          : _igfy4vhk.ApprovalEnd.fromJson(
              (jsonSerialization['end'] as String),
            ),
      wentAt: jsonSerialization['wentAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wentAt']),
    );
  }

  static final t = ApprovalLineTable();

  static const db = ApprovalLineRepository._();

  @override
  int? id;

  int chatId;

  /// The hook's request id, or `dialog:<agent>:<turn>` for one that came as
  /// Claude's own dialog.
  String approvalId;

  /// The hook's request that took that dialog's place (S657;
  /// ApprovalRequest.askId), whose ack tells its end; null for none.
  String? askId;

  String agentId;

  _i0hur6u6.ApprovalKind kind;

  String tool;

  /// As the card showed it, cut at 160 characters.
  String summary;

  DateTime requestedAt;

  /// When the server first listed it pending, or the start's time for one
  /// first seen at a start: its line's place among the chat's items.
  DateTime at;

  /// What became of it, once it went; null while it waits.
  _igfy4vhk.ApprovalEnd? end;

  /// When the server saw it go, or the start's time for one that went
  /// while the server was down.
  DateTime? wentAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ApprovalLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ApprovalLine copyWith({
    int? id,
    int? chatId,
    String? approvalId,
    String? askId,
    String? agentId,
    _i0hur6u6.ApprovalKind? kind,
    String? tool,
    String? summary,
    DateTime? requestedAt,
    DateTime? at,
    _igfy4vhk.ApprovalEnd? end,
    DateTime? wentAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ApprovalLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'approvalId': approvalId,
      if (askId != null) 'askId': askId,
      'agentId': agentId,
      'kind': kind.toJson(),
      'tool': tool,
      'summary': summary,
      'requestedAt': requestedAt.toJson(),
      'at': at.toJson(),
      if (end != null) 'end': end?.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ApprovalLine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'approvalId': approvalId,
      if (askId != null) 'askId': askId,
      'agentId': agentId,
      'kind': kind.toJson(),
      'tool': tool,
      'summary': summary,
      'requestedAt': requestedAt.toJson(),
      'at': at.toJson(),
      if (end != null) 'end': end?.toJson(),
      if (wentAt != null) 'wentAt': wentAt?.toJson(),
    };
  }

  static ApprovalLineInclude include() {
    return ApprovalLineInclude._();
  }

  static ApprovalLineIncludeList includeList({
    _is.WhereExpressionBuilder<ApprovalLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    ApprovalLineInclude? include,
  }) {
    return ApprovalLineIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ApprovalLineImpl extends ApprovalLine {
  _ApprovalLineImpl({
    int? id,
    required int chatId,
    required String approvalId,
    String? askId,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
    required DateTime at,
    _igfy4vhk.ApprovalEnd? end,
    DateTime? wentAt,
  }) : super._(
         id: id,
         chatId: chatId,
         approvalId: approvalId,
         askId: askId,
         agentId: agentId,
         kind: kind,
         tool: tool,
         summary: summary,
         requestedAt: requestedAt,
         at: at,
         end: end,
         wentAt: wentAt,
       );

  /// Returns a shallow copy of this [ApprovalLine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ApprovalLine copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? approvalId,
    Object? askId = _Undefined,
    String? agentId,
    _i0hur6u6.ApprovalKind? kind,
    String? tool,
    String? summary,
    DateTime? requestedAt,
    DateTime? at,
    Object? end = _Undefined,
    DateTime? wentAt = const _is.$UndefinedDateTime(),
  }) {
    return ApprovalLine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      approvalId: approvalId ?? this.approvalId,
      askId: askId is String? ? askId : this.askId,
      agentId: agentId ?? this.agentId,
      kind: kind ?? this.kind,
      tool: tool ?? this.tool,
      summary: summary ?? this.summary,
      requestedAt: requestedAt ?? this.requestedAt,
      at: at ?? this.at,
      end: end is _igfy4vhk.ApprovalEnd? ? end : this.end,
      wentAt: wentAt is _is.UndefinedSentinel ? this.wentAt : wentAt,
    );
  }
}

class ApprovalLineUpdateTable extends _is.UpdateTable<ApprovalLineTable> {
  ApprovalLineUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> approvalId(String value) => _is.ColumnValue(
    table.approvalId,
    value,
  );

  _is.ColumnValue<String, String> askId(String? value) => _is.ColumnValue(
    table.askId,
    value,
  );

  _is.ColumnValue<String, String> agentId(String value) => _is.ColumnValue(
    table.agentId,
    value,
  );

  _is.ColumnValue<_i0hur6u6.ApprovalKind, _i0hur6u6.ApprovalKind> kind(
    _i0hur6u6.ApprovalKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<String, String> tool(String value) => _is.ColumnValue(
    table.tool,
    value,
  );

  _is.ColumnValue<String, String> summary(String value) => _is.ColumnValue(
    table.summary,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> requestedAt(DateTime value) =>
      _is.ColumnValue(
        table.requestedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<_igfy4vhk.ApprovalEnd, _igfy4vhk.ApprovalEnd> end(
    _igfy4vhk.ApprovalEnd? value,
  ) => _is.ColumnValue(
    table.end,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> wentAt(DateTime? value) =>
      _is.ColumnValue(
        table.wentAt,
        value,
      );
}

class ApprovalLineTable extends _is.Table<int?> {
  ApprovalLineTable({super.tableRelation}) : super(tableName: 'approval_line') {
    updateTable = ApprovalLineUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    approvalId = _is.ColumnString(
      'approvalId',
      this,
    );
    askId = _is.ColumnString(
      'askId',
      this,
    );
    agentId = _is.ColumnString(
      'agentId',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    tool = _is.ColumnString(
      'tool',
      this,
    );
    summary = _is.ColumnString(
      'summary',
      this,
    );
    requestedAt = _is.ColumnDateTime(
      'requestedAt',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    end = _is.ColumnEnum(
      'end',
      this,
      _is.EnumSerialization.byName,
    );
    wentAt = _is.ColumnDateTime(
      'wentAt',
      this,
    );
  }

  late final ApprovalLineUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// The hook's request id, or `dialog:<agent>:<turn>` for one that came as
  /// Claude's own dialog.
  late final _is.ColumnString approvalId;

  /// The hook's request that took that dialog's place (S657;
  /// ApprovalRequest.askId), whose ack tells its end; null for none.
  late final _is.ColumnString askId;

  late final _is.ColumnString agentId;

  late final _is.ColumnEnum<_i0hur6u6.ApprovalKind> kind;

  late final _is.ColumnString tool;

  /// As the card showed it, cut at 160 characters.
  late final _is.ColumnString summary;

  late final _is.ColumnDateTime requestedAt;

  /// When the server first listed it pending, or the start's time for one
  /// first seen at a start: its line's place among the chat's items.
  late final _is.ColumnDateTime at;

  /// What became of it, once it went; null while it waits.
  late final _is.ColumnEnum<_igfy4vhk.ApprovalEnd> end;

  /// When the server saw it go, or the start's time for one that went
  /// while the server was down.
  late final _is.ColumnDateTime wentAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    approvalId,
    askId,
    agentId,
    kind,
    tool,
    summary,
    requestedAt,
    at,
    end,
    wentAt,
  ];
}

class ApprovalLineInclude extends _is.IncludeObject {
  ApprovalLineInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ApprovalLine.t;
}

class ApprovalLineIncludeList extends _is.IncludeList {
  ApprovalLineIncludeList._({
    _is.WhereExpressionBuilder<ApprovalLineTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ApprovalLine.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ApprovalLine.t;
}

class ApprovalLineRepository {
  const ApprovalLineRepository._();

  /// Returns a list of [ApprovalLine]s matching the given query parameters.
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
  Future<List<ApprovalLine>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ApprovalLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ApprovalLine>(
      where: where?.call(ApprovalLine.t),
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ApprovalLine]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ApprovalLine.t`.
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
  _ida.Stream<List<ApprovalLine>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ApprovalLineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ApprovalLine>(
      where: where?.call(ApprovalLine.t),
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ApprovalLine] matching the given query parameters.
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
  Future<ApprovalLine?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ApprovalLineTable>? where,
    int? offset,
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ApprovalLine>(
      where: where?.call(ApprovalLine.t),
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ApprovalLine] by its [id] or null if no such row exists.
  Future<ApprovalLine?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ApprovalLine>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ApprovalLine]s in the list and returns the inserted rows.
  ///
  /// The returned [ApprovalLine]s will have their `id` fields set.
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
  Future<List<ApprovalLine>> insert(
    _is.DatabaseSession session,
    List<ApprovalLine> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ApprovalLine>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ApprovalLine] and returns the inserted row.
  ///
  /// The returned [ApprovalLine] will have its `id` field set.
  Future<ApprovalLine> insertRow(
    _is.DatabaseSession session,
    ApprovalLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ApprovalLine>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ApprovalLine]s in the list and returns the resulting rows.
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
  /// The returned [ApprovalLine]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ApprovalLine>> upsert(
    _is.DatabaseSession session,
    List<ApprovalLine> rows, {
    required _is.ColumnSelections<ApprovalLineTable> conflictColumns,
    _is.ColumnSelections<ApprovalLineTable>? updateColumns,
    _is.WhereExpressionBuilder<ApprovalLineTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ApprovalLine>(
      rows,
      conflictColumns: conflictColumns(ApprovalLine.t),
      updateColumns: updateColumns?.call(ApprovalLine.t),
      updateWhere: updateWhere?.call(ApprovalLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ApprovalLine] and returns the resulting row.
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
  /// The returned [ApprovalLine] will have its `id` field set.
  Future<ApprovalLine?> upsertRow(
    _is.DatabaseSession session,
    ApprovalLine row, {
    required _is.ColumnSelections<ApprovalLineTable> conflictColumns,
    _is.ColumnSelections<ApprovalLineTable>? updateColumns,
    _is.WhereExpressionBuilder<ApprovalLineTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ApprovalLine>(
      row,
      conflictColumns: conflictColumns(ApprovalLine.t),
      updateColumns: updateColumns?.call(ApprovalLine.t),
      updateWhere: updateWhere?.call(ApprovalLine.t),
      transaction: transaction,
    );
  }

  /// Updates all [ApprovalLine]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ApprovalLine>> update(
    _is.DatabaseSession session,
    List<ApprovalLine> rows, {
    _is.ColumnSelections<ApprovalLineTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ApprovalLine>(
      rows,
      columns: columns?.call(ApprovalLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ApprovalLine]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ApprovalLine> updateRow(
    _is.DatabaseSession session,
    ApprovalLine row, {
    _is.ColumnSelections<ApprovalLineTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ApprovalLine>(
      row,
      columns: columns?.call(ApprovalLine.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ApprovalLine] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ApprovalLine?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ApprovalLineUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ApprovalLine>(
      id,
      columnValues: columnValues(ApprovalLine.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ApprovalLine]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ApprovalLine>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ApprovalLineUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ApprovalLineTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ApprovalLine>(
      columnValues: columnValues(ApprovalLine.t.updateTable),
      where: where(ApprovalLine.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ApprovalLine]s in the list and returns the deleted rows.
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
  Future<List<ApprovalLine>> delete(
    _is.DatabaseSession session,
    List<ApprovalLine> rows, {
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ApprovalLine>(
      rows,
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ApprovalLine].
  Future<ApprovalLine> deleteRow(
    _is.DatabaseSession session,
    ApprovalLine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ApprovalLine>(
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
  Future<List<ApprovalLine>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ApprovalLineTable> where,
    _is.OrderByBuilder<ApprovalLineTable>? orderBy,
    _is.OrderByListBuilder<ApprovalLineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ApprovalLine>(
      where: where(ApprovalLine.t),
      orderBy: orderBy?.call(ApprovalLine.t),
      orderByList: orderByList?.call(ApprovalLine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ApprovalLineTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ApprovalLine>(
      where: where?.call(ApprovalLine.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ApprovalLine] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ApprovalLineTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ApprovalLine>(
      where: where(ApprovalLine.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
