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
import '../calls/call_type.dart' as _i4n6rnb7;

/// A call the server made (S51; SPEC §24): one per item, written before
/// anything goes out, so a restart never makes it again. Ids only: its
/// words are read when it's sent.
abstract class Call implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Call._({
    this.id,
    required this.type,
    required this.item,
    required this.chatId,
    this.decisionId,
    this.approvalId,
    required this.at,
    this.pushedTo,
    this.owed,
    this.threadId,
    this.sentAs,
  });

  factory Call({
    int? id,
    required _i4n6rnb7.CallType type,
    required String item,
    required int chatId,
    int? decisionId,
    String? approvalId,
    required DateTime at,
    List<int>? pushedTo,
    bool? owed,
    int? threadId,
    int? sentAs,
  }) = _CallImpl;

  factory Call.fromJson(Map<String, dynamic> jsonSerialization) {
    return Call(
      id: jsonSerialization['id'] as int?,
      type: _i4n6rnb7.CallType.fromJson((jsonSerialization['type'] as String)),
      item: jsonSerialization['item'] as String,
      chatId: jsonSerialization['chatId'] as int,
      decisionId: jsonSerialization['decisionId'] as int?,
      approvalId: jsonSerialization['approvalId'] as String?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      pushedTo: jsonSerialization['pushedTo'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['pushedTo'],
            ),
      owed: jsonSerialization['owed'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['owed']),
      threadId: jsonSerialization['threadId'] as int?,
      sentAs: jsonSerialization['sentAs'] as int?,
    );
  }

  static final t = CallTable();

  static const db = CallRepository._();

  @override
  int? id;

  _i4n6rnb7.CallType type;

  /// What calls, within its type: an Allow?'s id, a stop's episode, a
  /// decision's id, a reply's decision and entry, or a turn's chat and end.
  String item;

  int chatId;

  int? decisionId;

  String? approvalId;

  /// When it was made.
  DateTime at;

  /// The devices its push reached, by their `device` rows' ids, until its
  /// gone went to them (S112), so that a restart between the two still
  /// tells them; null for a call never pushed, one whose push reached
  /// none, and once its gone went.
  List<int>? pushedTo;

  /// True while no device has shown it, so that it's still to go out
  /// (S834): from when it's made until an app says it showed it, or its
  /// push left, or what it's about waits for you no more; null after, and
  /// for a call from before. A start takes up those a stop left so.
  bool? owed;

  /// The side thread whose answer it is, by its row's id (S834); null for
  /// any other.
  int? threadId;

  /// The call it went out as, by its row's id (S874): one of a page's
  /// questions due together, whose first went out for all of them, and
  /// stands until none of them waits. Null for one that goes out by itself,
  /// and for a call from before. Last, as a migration adds its column.
  int? sentAs;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Call]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Call copyWith({
    int? id,
    _i4n6rnb7.CallType? type,
    String? item,
    int? chatId,
    int? decisionId,
    String? approvalId,
    DateTime? at,
    List<int>? pushedTo = const _is.$UndefinedList<int>(),
    bool? owed,
    int? threadId,
    int? sentAs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Call',
      if (id != null) 'id': id,
      'type': type.toJson(),
      'item': item,
      'chatId': chatId,
      if (decisionId != null) 'decisionId': decisionId,
      if (approvalId != null) 'approvalId': approvalId,
      'at': at.toJson(),
      if (pushedTo != null) 'pushedTo': pushedTo?.toJson(),
      if (owed != null) 'owed': owed,
      if (threadId != null) 'threadId': threadId,
      if (sentAs != null) 'sentAs': sentAs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Call',
      if (id != null) 'id': id,
      'type': type.toJson(),
      'item': item,
      'chatId': chatId,
      if (decisionId != null) 'decisionId': decisionId,
      if (approvalId != null) 'approvalId': approvalId,
      'at': at.toJson(),
      if (threadId != null) 'threadId': threadId,
    };
  }

  static CallInclude include() {
    return CallInclude._();
  }

  static CallIncludeList includeList({
    _is.WhereExpressionBuilder<CallTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    CallInclude? include,
  }) {
    return CallIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CallImpl extends Call {
  _CallImpl({
    int? id,
    required _i4n6rnb7.CallType type,
    required String item,
    required int chatId,
    int? decisionId,
    String? approvalId,
    required DateTime at,
    List<int>? pushedTo,
    bool? owed,
    int? threadId,
    int? sentAs,
  }) : super._(
         id: id,
         type: type,
         item: item,
         chatId: chatId,
         decisionId: decisionId,
         approvalId: approvalId,
         at: at,
         pushedTo: pushedTo,
         owed: owed,
         threadId: threadId,
         sentAs: sentAs,
       );

  /// Returns a shallow copy of this [Call]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Call copyWith({
    Object? id = _Undefined,
    _i4n6rnb7.CallType? type,
    String? item,
    int? chatId,
    Object? decisionId = _Undefined,
    Object? approvalId = _Undefined,
    DateTime? at,
    List<int>? pushedTo = const _is.$UndefinedList<int>(),
    Object? owed = _Undefined,
    Object? threadId = _Undefined,
    Object? sentAs = _Undefined,
  }) {
    return Call(
      id: id is int? ? id : this.id,
      type: type ?? this.type,
      item: item ?? this.item,
      chatId: chatId ?? this.chatId,
      decisionId: decisionId is int? ? decisionId : this.decisionId,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      at: at ?? this.at,
      pushedTo: pushedTo is _is.UndefinedSentinel
          ? this.pushedTo?.map((e0) => e0).toList()
          : pushedTo,
      owed: owed is bool? ? owed : this.owed,
      threadId: threadId is int? ? threadId : this.threadId,
      sentAs: sentAs is int? ? sentAs : this.sentAs,
    );
  }
}

class CallUpdateTable extends _is.UpdateTable<CallTable> {
  CallUpdateTable(super.table);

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

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<int, int> decisionId(int? value) => _is.ColumnValue(
    table.decisionId,
    value,
  );

  _is.ColumnValue<String, String> approvalId(String? value) => _is.ColumnValue(
    table.approvalId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<List<int>, List<int>> pushedTo(List<int>? value) =>
      _is.ColumnValue(
        table.pushedTo,
        value,
      );

  _is.ColumnValue<bool, bool> owed(bool? value) => _is.ColumnValue(
    table.owed,
    value,
  );

  _is.ColumnValue<int, int> threadId(int? value) => _is.ColumnValue(
    table.threadId,
    value,
  );

  _is.ColumnValue<int, int> sentAs(int? value) => _is.ColumnValue(
    table.sentAs,
    value,
  );
}

class CallTable extends _is.Table<int?> {
  CallTable({super.tableRelation}) : super(tableName: 'call') {
    updateTable = CallUpdateTable(this);
    type = _is.ColumnEnum(
      'type',
      this,
      _is.EnumSerialization.byName,
    );
    item = _is.ColumnString(
      'item',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    decisionId = _is.ColumnInt(
      'decisionId',
      this,
    );
    approvalId = _is.ColumnString(
      'approvalId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    pushedTo = _is.ColumnSerializable<List<int>>(
      'pushedTo',
      this,
    );
    owed = _is.ColumnBool(
      'owed',
      this,
    );
    threadId = _is.ColumnInt(
      'threadId',
      this,
    );
    sentAs = _is.ColumnInt(
      'sentAs',
      this,
    );
  }

  late final CallUpdateTable updateTable;

  late final _is.ColumnEnum<_i4n6rnb7.CallType> type;

  /// What calls, within its type: an Allow?'s id, a stop's episode, a
  /// decision's id, a reply's decision and entry, or a turn's chat and end.
  late final _is.ColumnString item;

  late final _is.ColumnInt chatId;

  late final _is.ColumnInt decisionId;

  late final _is.ColumnString approvalId;

  /// When it was made.
  late final _is.ColumnDateTime at;

  /// The devices its push reached, by their `device` rows' ids, until its
  /// gone went to them (S112), so that a restart between the two still
  /// tells them; null for a call never pushed, one whose push reached
  /// none, and once its gone went.
  late final _is.ColumnSerializable<List<int>> pushedTo;

  /// True while no device has shown it, so that it's still to go out
  /// (S834): from when it's made until an app says it showed it, or its
  /// push left, or what it's about waits for you no more; null after, and
  /// for a call from before. A start takes up those a stop left so.
  late final _is.ColumnBool owed;

  /// The side thread whose answer it is, by its row's id (S834); null for
  /// any other.
  late final _is.ColumnInt threadId;

  /// The call it went out as, by its row's id (S874): one of a page's
  /// questions due together, whose first went out for all of them, and
  /// stands until none of them waits. Null for one that goes out by itself,
  /// and for a call from before. Last, as a migration adds its column.
  late final _is.ColumnInt sentAs;

  @override
  List<_is.Column> get columns => [
    id,
    type,
    item,
    chatId,
    decisionId,
    approvalId,
    at,
    pushedTo,
    owed,
    threadId,
    sentAs,
  ];
}

class CallInclude extends _is.IncludeObject {
  CallInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Call.t;
}

class CallIncludeList extends _is.IncludeList {
  CallIncludeList._({
    _is.WhereExpressionBuilder<CallTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Call.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Call.t;
}

class CallRepository {
  const CallRepository._();

  /// Returns a list of [Call]s matching the given query parameters.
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
  Future<List<Call>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Call>(
      where: where?.call(Call.t),
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Call]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Call.t`.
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
  _ida.Stream<List<Call>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Call>(
      where: where?.call(Call.t),
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Call] matching the given query parameters.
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
  Future<Call?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallTable>? where,
    int? offset,
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Call>(
      where: where?.call(Call.t),
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Call] by its [id] or null if no such row exists.
  Future<Call?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Call>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Call]s in the list and returns the inserted rows.
  ///
  /// The returned [Call]s will have their `id` fields set.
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
  Future<List<Call>> insert(
    _is.DatabaseSession session,
    List<Call> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Call>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Call] and returns the inserted row.
  ///
  /// The returned [Call] will have its `id` field set.
  Future<Call> insertRow(
    _is.DatabaseSession session,
    Call row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Call>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Call]s in the list and returns the resulting rows.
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
  /// The returned [Call]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Call>> upsert(
    _is.DatabaseSession session,
    List<Call> rows, {
    required _is.ColumnSelections<CallTable> conflictColumns,
    _is.ColumnSelections<CallTable>? updateColumns,
    _is.WhereExpressionBuilder<CallTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Call>(
      rows,
      conflictColumns: conflictColumns(Call.t),
      updateColumns: updateColumns?.call(Call.t),
      updateWhere: updateWhere?.call(Call.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Call] and returns the resulting row.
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
  /// The returned [Call] will have its `id` field set.
  Future<Call?> upsertRow(
    _is.DatabaseSession session,
    Call row, {
    required _is.ColumnSelections<CallTable> conflictColumns,
    _is.ColumnSelections<CallTable>? updateColumns,
    _is.WhereExpressionBuilder<CallTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Call>(
      row,
      conflictColumns: conflictColumns(Call.t),
      updateColumns: updateColumns?.call(Call.t),
      updateWhere: updateWhere?.call(Call.t),
      transaction: transaction,
    );
  }

  /// Updates all [Call]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Call>> update(
    _is.DatabaseSession session,
    List<Call> rows, {
    _is.ColumnSelections<CallTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Call>(
      rows,
      columns: columns?.call(Call.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Call]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Call> updateRow(
    _is.DatabaseSession session,
    Call row, {
    _is.ColumnSelections<CallTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Call>(
      row,
      columns: columns?.call(Call.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Call] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Call?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<CallUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Call>(
      id,
      columnValues: columnValues(Call.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Call]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Call>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<CallUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<CallTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Call>(
      columnValues: columnValues(Call.t.updateTable),
      where: where(Call.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Call]s in the list and returns the deleted rows.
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
  Future<List<Call>> delete(
    _is.DatabaseSession session,
    List<Call> rows, {
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Call>(
      rows,
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Call].
  Future<Call> deleteRow(
    _is.DatabaseSession session,
    Call row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Call>(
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
  Future<List<Call>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CallTable> where,
    _is.OrderByBuilder<CallTable>? orderBy,
    _is.OrderByListBuilder<CallTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Call>(
      where: where(Call.t),
      orderBy: orderBy?.call(Call.t),
      orderByList: orderByList?.call(Call.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CallTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Call>(
      where: where?.call(Call.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Call] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CallTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Call>(
      where: where(Call.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
