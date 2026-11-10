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
import '../calls/call_type.dart' as _i4n6rnb7;

/// A member's Allow? or stop (S55), which reaches its coordinator first:
/// one per item, keyed as its call is (S51), with what its line says, when
/// that line went into the coordinator's agent, and its forward to you.
abstract class MemberAsk
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  MemberAsk._({
    this.id,
    required this.chatId,
    required this.coordinatorChatId,
    required this.type,
    required this.item,
    this.approvalId,
    required this.what,
    required this.at,
    this.toldAt,
    this.forward,
    this.forwardedAt,
  });

  factory MemberAsk({
    int? id,
    required int chatId,
    required int coordinatorChatId,
    required _i4n6rnb7.CallType type,
    required String item,
    String? approvalId,
    required String what,
    required DateTime at,
    DateTime? toldAt,
    String? forward,
    DateTime? forwardedAt,
  }) = _MemberAskImpl;

  factory MemberAsk.fromJson(Map<String, dynamic> jsonSerialization) {
    return MemberAsk(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int,
      type: _i4n6rnb7.CallType.fromJson((jsonSerialization['type'] as String)),
      item: jsonSerialization['item'] as String,
      approvalId: jsonSerialization['approvalId'] as String?,
      what: jsonSerialization['what'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
      forward: jsonSerialization['forward'] as String?,
      forwardedAt: jsonSerialization['forwardedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['forwardedAt'],
            ),
    );
  }

  static final t = MemberAskTable();

  static const db = MemberAskRepository._();

  @override
  int? id;

  /// The member's chat.
  int chatId;

  /// Its coordinator's chat, which its line goes to.
  int coordinatorChatId;

  _i4n6rnb7.CallType type;

  /// As its call's: the Allow?'s id, or the stop's episode.
  String item;

  String? approvalId;

  /// What its line says it asks: the Allow?'s tool and its card's summary,
  /// or why it stopped.
  String what;

  /// When the server first saw it.
  DateTime at;

  /// When its line went into the coordinator's agent: given by its watch,
  /// or typed in and taken by hc. Null while it's owed.
  DateTime? toldAt;

  /// Why it's in Needs you: the coordinator's note, or the server's reason
  /// when the coordinator wasn't running; null while it isn't.
  String? forward;

  DateTime? forwardedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [MemberAsk]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  MemberAsk copyWith({
    int? id,
    int? chatId,
    int? coordinatorChatId,
    _i4n6rnb7.CallType? type,
    String? item,
    String? approvalId,
    String? what,
    DateTime? at,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    String? forward,
    DateTime? forwardedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MemberAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'coordinatorChatId': coordinatorChatId,
      'type': type.toJson(),
      'item': item,
      if (approvalId != null) 'approvalId': approvalId,
      'what': what,
      'at': at.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (forward != null) 'forward': forward,
      if (forwardedAt != null) 'forwardedAt': forwardedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MemberAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'coordinatorChatId': coordinatorChatId,
      'type': type.toJson(),
      'item': item,
      if (approvalId != null) 'approvalId': approvalId,
      'what': what,
      'at': at.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (forward != null) 'forward': forward,
      if (forwardedAt != null) 'forwardedAt': forwardedAt?.toJson(),
    };
  }

  static MemberAskInclude include() {
    return MemberAskInclude._();
  }

  static MemberAskIncludeList includeList({
    _is.WhereExpressionBuilder<MemberAskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    MemberAskInclude? include,
  }) {
    return MemberAskIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MemberAskImpl extends MemberAsk {
  _MemberAskImpl({
    int? id,
    required int chatId,
    required int coordinatorChatId,
    required _i4n6rnb7.CallType type,
    required String item,
    String? approvalId,
    required String what,
    required DateTime at,
    DateTime? toldAt,
    String? forward,
    DateTime? forwardedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         coordinatorChatId: coordinatorChatId,
         type: type,
         item: item,
         approvalId: approvalId,
         what: what,
         at: at,
         toldAt: toldAt,
         forward: forward,
         forwardedAt: forwardedAt,
       );

  /// Returns a shallow copy of this [MemberAsk]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  MemberAsk copyWith({
    Object? id = _Undefined,
    int? chatId,
    int? coordinatorChatId,
    _i4n6rnb7.CallType? type,
    String? item,
    Object? approvalId = _Undefined,
    String? what,
    DateTime? at,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    Object? forward = _Undefined,
    DateTime? forwardedAt = const _is.$UndefinedDateTime(),
  }) {
    return MemberAsk(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      coordinatorChatId: coordinatorChatId ?? this.coordinatorChatId,
      type: type ?? this.type,
      item: item ?? this.item,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      what: what ?? this.what,
      at: at ?? this.at,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
      forward: forward is String? ? forward : this.forward,
      forwardedAt: forwardedAt is _is.UndefinedSentinel
          ? this.forwardedAt
          : forwardedAt,
    );
  }
}

class MemberAskUpdateTable extends _is.UpdateTable<MemberAskTable> {
  MemberAskUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<int, int> coordinatorChatId(int value) => _is.ColumnValue(
    table.coordinatorChatId,
    value,
  );

  _is.ColumnValue<_i4n6rnb7.CallType, _i4n6rnb7.CallType> type(
    _i4n6rnb7.CallType value,
  ) => _is.ColumnValue(
    table.type,
    value,
  );

  _is.ColumnValue<String, String> item(String value) => _is.ColumnValue(
    table.item,
    value,
  );

  _is.ColumnValue<String, String> approvalId(String? value) => _is.ColumnValue(
    table.approvalId,
    value,
  );

  _is.ColumnValue<String, String> what(String value) => _is.ColumnValue(
    table.what,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );

  _is.ColumnValue<String, String> forward(String? value) => _is.ColumnValue(
    table.forward,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> forwardedAt(DateTime? value) =>
      _is.ColumnValue(
        table.forwardedAt,
        value,
      );
}

class MemberAskTable extends _is.Table<int?> {
  MemberAskTable({super.tableRelation}) : super(tableName: 'member_ask') {
    updateTable = MemberAskUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    coordinatorChatId = _is.ColumnInt(
      'coordinatorChatId',
      this,
    );
    type = _is.ColumnEnum(
      'type',
      this,
      _is.EnumSerialization.byName,
    );
    item = _is.ColumnString(
      'item',
      this,
    );
    approvalId = _is.ColumnString(
      'approvalId',
      this,
    );
    what = _is.ColumnString(
      'what',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
    forward = _is.ColumnString(
      'forward',
      this,
    );
    forwardedAt = _is.ColumnDateTime(
      'forwardedAt',
      this,
    );
  }

  late final MemberAskUpdateTable updateTable;

  /// The member's chat.
  late final _is.ColumnInt chatId;

  /// Its coordinator's chat, which its line goes to.
  late final _is.ColumnInt coordinatorChatId;

  late final _is.ColumnEnum<_i4n6rnb7.CallType> type;

  /// As its call's: the Allow?'s id, or the stop's episode.
  late final _is.ColumnString item;

  late final _is.ColumnString approvalId;

  /// What its line says it asks: the Allow?'s tool and its card's summary,
  /// or why it stopped.
  late final _is.ColumnString what;

  /// When the server first saw it.
  late final _is.ColumnDateTime at;

  /// When its line went into the coordinator's agent: given by its watch,
  /// or typed in and taken by hc. Null while it's owed.
  late final _is.ColumnDateTime toldAt;

  /// Why it's in Needs you: the coordinator's note, or the server's reason
  /// when the coordinator wasn't running; null while it isn't.
  late final _is.ColumnString forward;

  late final _is.ColumnDateTime forwardedAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    coordinatorChatId,
    type,
    item,
    approvalId,
    what,
    at,
    toldAt,
    forward,
    forwardedAt,
  ];
}

class MemberAskInclude extends _is.IncludeObject {
  MemberAskInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => MemberAsk.t;
}

class MemberAskIncludeList extends _is.IncludeList {
  MemberAskIncludeList._({
    _is.WhereExpressionBuilder<MemberAskTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(MemberAsk.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => MemberAsk.t;
}

class MemberAskRepository {
  const MemberAskRepository._();

  /// Returns a list of [MemberAsk]s matching the given query parameters.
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
  Future<List<MemberAsk>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MemberAskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<MemberAsk>(
      where: where?.call(MemberAsk.t),
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [MemberAsk]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `MemberAsk.t`.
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
  _ida.Stream<List<MemberAsk>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MemberAskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<MemberAsk>(
      where: where?.call(MemberAsk.t),
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [MemberAsk] matching the given query parameters.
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
  Future<MemberAsk?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MemberAskTable>? where,
    int? offset,
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<MemberAsk>(
      where: where?.call(MemberAsk.t),
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [MemberAsk] by its [id] or null if no such row exists.
  Future<MemberAsk?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<MemberAsk>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [MemberAsk]s in the list and returns the inserted rows.
  ///
  /// The returned [MemberAsk]s will have their `id` fields set.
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
  Future<List<MemberAsk>> insert(
    _is.DatabaseSession session,
    List<MemberAsk> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<MemberAsk>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [MemberAsk] and returns the inserted row.
  ///
  /// The returned [MemberAsk] will have its `id` field set.
  Future<MemberAsk> insertRow(
    _is.DatabaseSession session,
    MemberAsk row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<MemberAsk>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [MemberAsk]s in the list and returns the resulting rows.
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
  /// The returned [MemberAsk]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MemberAsk>> upsert(
    _is.DatabaseSession session,
    List<MemberAsk> rows, {
    required _is.ColumnSelections<MemberAskTable> conflictColumns,
    _is.ColumnSelections<MemberAskTable>? updateColumns,
    _is.WhereExpressionBuilder<MemberAskTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<MemberAsk>(
      rows,
      conflictColumns: conflictColumns(MemberAsk.t),
      updateColumns: updateColumns?.call(MemberAsk.t),
      updateWhere: updateWhere?.call(MemberAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [MemberAsk] and returns the resulting row.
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
  /// The returned [MemberAsk] will have its `id` field set.
  Future<MemberAsk?> upsertRow(
    _is.DatabaseSession session,
    MemberAsk row, {
    required _is.ColumnSelections<MemberAskTable> conflictColumns,
    _is.ColumnSelections<MemberAskTable>? updateColumns,
    _is.WhereExpressionBuilder<MemberAskTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<MemberAsk>(
      row,
      conflictColumns: conflictColumns(MemberAsk.t),
      updateColumns: updateColumns?.call(MemberAsk.t),
      updateWhere: updateWhere?.call(MemberAsk.t),
      transaction: transaction,
    );
  }

  /// Updates all [MemberAsk]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MemberAsk>> update(
    _is.DatabaseSession session,
    List<MemberAsk> rows, {
    _is.ColumnSelections<MemberAskTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<MemberAsk>(
      rows,
      columns: columns?.call(MemberAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [MemberAsk]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<MemberAsk> updateRow(
    _is.DatabaseSession session,
    MemberAsk row, {
    _is.ColumnSelections<MemberAskTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<MemberAsk>(
      row,
      columns: columns?.call(MemberAsk.t),
      transaction: transaction,
    );
  }

  /// Updates a single [MemberAsk] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<MemberAsk?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<MemberAskUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<MemberAsk>(
      id,
      columnValues: columnValues(MemberAsk.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [MemberAsk]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<MemberAsk>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<MemberAskUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<MemberAskTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<MemberAsk>(
      columnValues: columnValues(MemberAsk.t.updateTable),
      where: where(MemberAsk.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [MemberAsk]s in the list and returns the deleted rows.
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
  Future<List<MemberAsk>> delete(
    _is.DatabaseSession session,
    List<MemberAsk> rows, {
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<MemberAsk>(
      rows,
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [MemberAsk].
  Future<MemberAsk> deleteRow(
    _is.DatabaseSession session,
    MemberAsk row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<MemberAsk>(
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
  Future<List<MemberAsk>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MemberAskTable> where,
    _is.OrderByBuilder<MemberAskTable>? orderBy,
    _is.OrderByListBuilder<MemberAskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<MemberAsk>(
      where: where(MemberAsk.t),
      orderBy: orderBy?.call(MemberAsk.t),
      orderByList: orderByList?.call(MemberAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<MemberAskTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<MemberAsk>(
      where: where?.call(MemberAsk.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [MemberAsk] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<MemberAskTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<MemberAsk>(
      where: where(MemberAsk.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
