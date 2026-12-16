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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../machine/usage_window_kind.dart' as _i5itut1t;

/// One chat's report of a usage limit it met on one of an agent's
/// subscriptions, and until when that holds it out (S219;
/// subscriptions.md, The switch, at the limit; the coordinator's ruling
/// on round 3): written as the limit stops the chat, before it moves
/// anywhere, and read back at the server's start, so a restart decides
/// room as before it. A report is its own row, from when its limit's
/// first evidence writes it (L239; team/p21 A): its identity is that row,
/// never values it shares with other reports, not its chat, not its
/// time. Its limit's interruption keeps its row
/// (Interruption.limitReport), so a correction rewrites it alone, and
/// nothing re-keys it. It lives with the subscription: it outlives its
/// chat's deletion, its chat cleared, and goes only once its time
/// passes. A window is out until the latest of its reports.
abstract class SubscriptionLimit
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  SubscriptionLimit._({
    this.id,
    required this.vendor,
    this.subscriptionId,
    this.chatId,
    this.window,
    this.model,
    required this.until,
    required this.at,
  });

  factory SubscriptionLimit({
    int? id,
    required _i36msw6e.AgentKind vendor,
    int? subscriptionId,
    int? chatId,
    _i5itut1t.UsageWindowKind? window,
    String? model,
    required DateTime until,
    required DateTime at,
  }) = _SubscriptionLimitImpl;

  factory SubscriptionLimit.fromJson(Map<String, dynamic> jsonSerialization) {
    return SubscriptionLimit(
      id: jsonSerialization['id'] as int?,
      vendor: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['vendor'] as String),
      ),
      subscriptionId: jsonSerialization['subscriptionId'] as int?,
      chatId: jsonSerialization['chatId'] as int?,
      window: jsonSerialization['window'] == null
          ? null
          : _i5itut1t.UsageWindowKind.fromJson(
              (jsonSerialization['window'] as String),
            ),
      model: jsonSerialization['model'] as String?,
      until: _is.DateTimeJsonExtension.fromJson(jsonSerialization['until']),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  static final t = SubscriptionLimitTable();

  static const db = SubscriptionLimitRepository._();

  @override
  int? id;

  /// The agent whose subscription it is.
  _i36msw6e.AgentKind vendor;

  /// The subscription by its id; null for Main, the stored login.
  int? subscriptionId;

  /// The chat that met it; null once that chat is deleted.
  int? chatId;

  /// Which of its windows ran out; null when none is known, which holds
  /// the whole subscription out. A model's own week, `model`, holds out
  /// that model's chats alone (S500).
  _i5itut1t.UsageWindowKind? window;

  /// The model whose own week ran out, by the week's name, as Fable, for
  /// a [window] of `model`; null for the others.
  String? model;

  /// Until when it's out: the reset the limit named, else the time the
  /// hold was given, in UTC.
  DateTime until;

  /// When the limit was met, as its chat's interruption keeps it: its
  /// line's time, or when its question showed for a command's limit, in
  /// UTC.
  DateTime at;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [SubscriptionLimit]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  SubscriptionLimit copyWith({
    int? id,
    _i36msw6e.AgentKind? vendor,
    int? subscriptionId,
    int? chatId,
    _i5itut1t.UsageWindowKind? window,
    String? model,
    DateTime? until,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SubscriptionLimit',
      if (id != null) 'id': id,
      'vendor': vendor.toJson(),
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
      if (chatId != null) 'chatId': chatId,
      if (window != null) 'window': window?.toJson(),
      if (model != null) 'model': model,
      'until': until.toJson(),
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static SubscriptionLimitInclude include() {
    return SubscriptionLimitInclude._();
  }

  static SubscriptionLimitIncludeList includeList({
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    SubscriptionLimitInclude? include,
  }) {
    return SubscriptionLimitIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SubscriptionLimitImpl extends SubscriptionLimit {
  _SubscriptionLimitImpl({
    int? id,
    required _i36msw6e.AgentKind vendor,
    int? subscriptionId,
    int? chatId,
    _i5itut1t.UsageWindowKind? window,
    String? model,
    required DateTime until,
    required DateTime at,
  }) : super._(
         id: id,
         vendor: vendor,
         subscriptionId: subscriptionId,
         chatId: chatId,
         window: window,
         model: model,
         until: until,
         at: at,
       );

  /// Returns a shallow copy of this [SubscriptionLimit]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  SubscriptionLimit copyWith({
    Object? id = _Undefined,
    _i36msw6e.AgentKind? vendor,
    Object? subscriptionId = _Undefined,
    Object? chatId = _Undefined,
    Object? window = _Undefined,
    Object? model = _Undefined,
    DateTime? until,
    DateTime? at,
  }) {
    return SubscriptionLimit(
      id: id is int? ? id : this.id,
      vendor: vendor ?? this.vendor,
      subscriptionId: subscriptionId is int?
          ? subscriptionId
          : this.subscriptionId,
      chatId: chatId is int? ? chatId : this.chatId,
      window: window is _i5itut1t.UsageWindowKind? ? window : this.window,
      model: model is String? ? model : this.model,
      until: until ?? this.until,
      at: at ?? this.at,
    );
  }
}

class SubscriptionLimitUpdateTable
    extends _is.UpdateTable<SubscriptionLimitTable> {
  SubscriptionLimitUpdateTable(super.table);

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> vendor(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.vendor,
    value,
  );

  _is.ColumnValue<int, int> subscriptionId(int? value) => _is.ColumnValue(
    table.subscriptionId,
    value,
  );

  _is.ColumnValue<int, int> chatId(int? value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_i5itut1t.UsageWindowKind, _i5itut1t.UsageWindowKind> window(
    _i5itut1t.UsageWindowKind? value,
  ) => _is.ColumnValue(
    table.window,
    value,
  );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> until(DateTime value) => _is.ColumnValue(
    table.until,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );
}

class SubscriptionLimitTable extends _is.Table<int?> {
  SubscriptionLimitTable({super.tableRelation})
    : super(tableName: 'subscription_limit') {
    updateTable = SubscriptionLimitUpdateTable(this);
    vendor = _is.ColumnEnum(
      'vendor',
      this,
      _is.EnumSerialization.byName,
    );
    subscriptionId = _is.ColumnInt(
      'subscriptionId',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    window = _is.ColumnEnum(
      'window',
      this,
      _is.EnumSerialization.byName,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    until = _is.ColumnDateTime(
      'until',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
  }

  late final SubscriptionLimitUpdateTable updateTable;

  /// The agent whose subscription it is.
  late final _is.ColumnEnum<_i36msw6e.AgentKind> vendor;

  /// The subscription by its id; null for Main, the stored login.
  late final _is.ColumnInt subscriptionId;

  /// The chat that met it; null once that chat is deleted.
  late final _is.ColumnInt chatId;

  /// Which of its windows ran out; null when none is known, which holds
  /// the whole subscription out. A model's own week, `model`, holds out
  /// that model's chats alone (S500).
  late final _is.ColumnEnum<_i5itut1t.UsageWindowKind> window;

  /// The model whose own week ran out, by the week's name, as Fable, for
  /// a [window] of `model`; null for the others.
  late final _is.ColumnString model;

  /// Until when it's out: the reset the limit named, else the time the
  /// hold was given, in UTC.
  late final _is.ColumnDateTime until;

  /// When the limit was met, as its chat's interruption keeps it: its
  /// line's time, or when its question showed for a command's limit, in
  /// UTC.
  late final _is.ColumnDateTime at;

  @override
  List<_is.Column> get columns => [
    id,
    vendor,
    subscriptionId,
    chatId,
    window,
    model,
    until,
    at,
  ];
}

class SubscriptionLimitInclude extends _is.IncludeObject {
  SubscriptionLimitInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => SubscriptionLimit.t;
}

class SubscriptionLimitIncludeList extends _is.IncludeList {
  SubscriptionLimitIncludeList._({
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SubscriptionLimit.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => SubscriptionLimit.t;
}

class SubscriptionLimitRepository {
  const SubscriptionLimitRepository._();

  /// Returns a list of [SubscriptionLimit]s matching the given query parameters.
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
  Future<List<SubscriptionLimit>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SubscriptionLimit>(
      where: where?.call(SubscriptionLimit.t),
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SubscriptionLimit]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SubscriptionLimit.t`.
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
  _ida.Stream<List<SubscriptionLimit>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SubscriptionLimit>(
      where: where?.call(SubscriptionLimit.t),
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SubscriptionLimit] matching the given query parameters.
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
  Future<SubscriptionLimit?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? where,
    int? offset,
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SubscriptionLimit>(
      where: where?.call(SubscriptionLimit.t),
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SubscriptionLimit] by its [id] or null if no such row exists.
  Future<SubscriptionLimit?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SubscriptionLimit>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SubscriptionLimit]s in the list and returns the inserted rows.
  ///
  /// The returned [SubscriptionLimit]s will have their `id` fields set.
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
  Future<List<SubscriptionLimit>> insert(
    _is.DatabaseSession session,
    List<SubscriptionLimit> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SubscriptionLimit>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SubscriptionLimit] and returns the inserted row.
  ///
  /// The returned [SubscriptionLimit] will have its `id` field set.
  Future<SubscriptionLimit> insertRow(
    _is.DatabaseSession session,
    SubscriptionLimit row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<SubscriptionLimit>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [SubscriptionLimit]s in the list and returns the resulting rows.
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
  /// The returned [SubscriptionLimit]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SubscriptionLimit>> upsert(
    _is.DatabaseSession session,
    List<SubscriptionLimit> rows, {
    required _is.ColumnSelections<SubscriptionLimitTable> conflictColumns,
    _is.ColumnSelections<SubscriptionLimitTable>? updateColumns,
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SubscriptionLimit>(
      rows,
      conflictColumns: conflictColumns(SubscriptionLimit.t),
      updateColumns: updateColumns?.call(SubscriptionLimit.t),
      updateWhere: updateWhere?.call(SubscriptionLimit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SubscriptionLimit] and returns the resulting row.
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
  /// The returned [SubscriptionLimit] will have its `id` field set.
  Future<SubscriptionLimit?> upsertRow(
    _is.DatabaseSession session,
    SubscriptionLimit row, {
    required _is.ColumnSelections<SubscriptionLimitTable> conflictColumns,
    _is.ColumnSelections<SubscriptionLimitTable>? updateColumns,
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SubscriptionLimit>(
      row,
      conflictColumns: conflictColumns(SubscriptionLimit.t),
      updateColumns: updateColumns?.call(SubscriptionLimit.t),
      updateWhere: updateWhere?.call(SubscriptionLimit.t),
      transaction: transaction,
    );
  }

  /// Updates all [SubscriptionLimit]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SubscriptionLimit>> update(
    _is.DatabaseSession session,
    List<SubscriptionLimit> rows, {
    _is.ColumnSelections<SubscriptionLimitTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SubscriptionLimit>(
      rows,
      columns: columns?.call(SubscriptionLimit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SubscriptionLimit]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SubscriptionLimit> updateRow(
    _is.DatabaseSession session,
    SubscriptionLimit row, {
    _is.ColumnSelections<SubscriptionLimitTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<SubscriptionLimit>(
      row,
      columns: columns?.call(SubscriptionLimit.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SubscriptionLimit] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SubscriptionLimit?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<SubscriptionLimitUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<SubscriptionLimit>(
      id,
      columnValues: columnValues(SubscriptionLimit.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SubscriptionLimit]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SubscriptionLimit>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<SubscriptionLimitUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<SubscriptionLimitTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SubscriptionLimit>(
      columnValues: columnValues(SubscriptionLimit.t.updateTable),
      where: where(SubscriptionLimit.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SubscriptionLimit]s in the list and returns the deleted rows.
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
  Future<List<SubscriptionLimit>> delete(
    _is.DatabaseSession session,
    List<SubscriptionLimit> rows, {
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SubscriptionLimit>(
      rows,
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SubscriptionLimit].
  Future<SubscriptionLimit> deleteRow(
    _is.DatabaseSession session,
    SubscriptionLimit row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SubscriptionLimit>(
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
  Future<List<SubscriptionLimit>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SubscriptionLimitTable> where,
    _is.OrderByBuilder<SubscriptionLimitTable>? orderBy,
    _is.OrderByListBuilder<SubscriptionLimitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SubscriptionLimit>(
      where: where(SubscriptionLimit.t),
      orderBy: orderBy?.call(SubscriptionLimit.t),
      orderByList: orderByList?.call(SubscriptionLimit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SubscriptionLimitTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<SubscriptionLimit>(
      where: where?.call(SubscriptionLimit.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SubscriptionLimit] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SubscriptionLimitTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SubscriptionLimit>(
      where: where(SubscriptionLimit.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
