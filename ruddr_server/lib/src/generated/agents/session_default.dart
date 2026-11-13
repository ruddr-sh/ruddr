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

/// What an agent ran on when its session started with nothing named, as
/// its own words told the server (S98; picker.md, A new chat): per agent,
/// the latest such session's model and effort, each as it first told it,
/// so a pick later in that session doesn't count. The agent's own default
/// where its own settings name none (OwnDefaults).
abstract class SessionDefault
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  SessionDefault._({
    this.id,
    required this.agent,
    this.model,
    this.effort,
    required this.at,
  });

  factory SessionDefault({
    int? id,
    required _i36msw6e.AgentKind agent,
    String? model,
    String? effort,
    required DateTime at,
  }) = _SessionDefaultImpl;

  factory SessionDefault.fromJson(Map<String, dynamic> jsonSerialization) {
    return SessionDefault(
      id: jsonSerialization['id'] as int?,
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  static final t = SessionDefaultTable();

  static const db = SessionDefaultRepository._();

  @override
  int? id;

  _i36msw6e.AgentKind agent;

  /// Its model's id, as the agent names it (`claude-opus-5-5`,
  /// `gpt-6.1-terra`); null while no session started with no model named
  /// told one.
  String? model;

  /// Its effort; null while no session started with no effort named told
  /// one.
  String? effort;

  /// When a session last told either.
  DateTime at;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [SessionDefault]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  SessionDefault copyWith({
    int? id,
    _i36msw6e.AgentKind? agent,
    String? model,
    String? effort,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SessionDefault',
      if (id != null) 'id': id,
      'agent': agent.toJson(),
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static SessionDefaultInclude include() {
    return SessionDefaultInclude._();
  }

  static SessionDefaultIncludeList includeList({
    _is.WhereExpressionBuilder<SessionDefaultTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    SessionDefaultInclude? include,
  }) {
    return SessionDefaultIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SessionDefaultImpl extends SessionDefault {
  _SessionDefaultImpl({
    int? id,
    required _i36msw6e.AgentKind agent,
    String? model,
    String? effort,
    required DateTime at,
  }) : super._(
         id: id,
         agent: agent,
         model: model,
         effort: effort,
         at: at,
       );

  /// Returns a shallow copy of this [SessionDefault]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  SessionDefault copyWith({
    Object? id = _Undefined,
    _i36msw6e.AgentKind? agent,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    DateTime? at,
  }) {
    return SessionDefault(
      id: id is int? ? id : this.id,
      agent: agent ?? this.agent,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      at: at ?? this.at,
    );
  }
}

class SessionDefaultUpdateTable extends _is.UpdateTable<SessionDefaultTable> {
  SessionDefaultUpdateTable(super.table);

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> agent(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.agent,
    value,
  );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<String, String> effort(String? value) => _is.ColumnValue(
    table.effort,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );
}

class SessionDefaultTable extends _is.Table<int?> {
  SessionDefaultTable({super.tableRelation})
    : super(tableName: 'session_default') {
    updateTable = SessionDefaultUpdateTable(this);
    agent = _is.ColumnEnum(
      'agent',
      this,
      _is.EnumSerialization.byName,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    effort = _is.ColumnString(
      'effort',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
  }

  late final SessionDefaultUpdateTable updateTable;

  late final _is.ColumnEnum<_i36msw6e.AgentKind> agent;

  /// Its model's id, as the agent names it (`claude-opus-5-5`,
  /// `gpt-6.1-terra`); null while no session started with no model named
  /// told one.
  late final _is.ColumnString model;

  /// Its effort; null while no session started with no effort named told
  /// one.
  late final _is.ColumnString effort;

  /// When a session last told either.
  late final _is.ColumnDateTime at;

  @override
  List<_is.Column> get columns => [
    id,
    agent,
    model,
    effort,
    at,
  ];
}

class SessionDefaultInclude extends _is.IncludeObject {
  SessionDefaultInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => SessionDefault.t;
}

class SessionDefaultIncludeList extends _is.IncludeList {
  SessionDefaultIncludeList._({
    _is.WhereExpressionBuilder<SessionDefaultTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SessionDefault.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => SessionDefault.t;
}

class SessionDefaultRepository {
  const SessionDefaultRepository._();

  /// Returns a list of [SessionDefault]s matching the given query parameters.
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
  Future<List<SessionDefault>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SessionDefaultTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SessionDefault>(
      where: where?.call(SessionDefault.t),
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SessionDefault]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SessionDefault.t`.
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
  _ida.Stream<List<SessionDefault>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SessionDefaultTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SessionDefault>(
      where: where?.call(SessionDefault.t),
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SessionDefault] matching the given query parameters.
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
  Future<SessionDefault?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SessionDefaultTable>? where,
    int? offset,
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SessionDefault>(
      where: where?.call(SessionDefault.t),
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SessionDefault] by its [id] or null if no such row exists.
  Future<SessionDefault?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SessionDefault>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SessionDefault]s in the list and returns the inserted rows.
  ///
  /// The returned [SessionDefault]s will have their `id` fields set.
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
  Future<List<SessionDefault>> insert(
    _is.DatabaseSession session,
    List<SessionDefault> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SessionDefault>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SessionDefault] and returns the inserted row.
  ///
  /// The returned [SessionDefault] will have its `id` field set.
  Future<SessionDefault> insertRow(
    _is.DatabaseSession session,
    SessionDefault row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<SessionDefault>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [SessionDefault]s in the list and returns the resulting rows.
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
  /// The returned [SessionDefault]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SessionDefault>> upsert(
    _is.DatabaseSession session,
    List<SessionDefault> rows, {
    required _is.ColumnSelections<SessionDefaultTable> conflictColumns,
    _is.ColumnSelections<SessionDefaultTable>? updateColumns,
    _is.WhereExpressionBuilder<SessionDefaultTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SessionDefault>(
      rows,
      conflictColumns: conflictColumns(SessionDefault.t),
      updateColumns: updateColumns?.call(SessionDefault.t),
      updateWhere: updateWhere?.call(SessionDefault.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SessionDefault] and returns the resulting row.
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
  /// The returned [SessionDefault] will have its `id` field set.
  Future<SessionDefault?> upsertRow(
    _is.DatabaseSession session,
    SessionDefault row, {
    required _is.ColumnSelections<SessionDefaultTable> conflictColumns,
    _is.ColumnSelections<SessionDefaultTable>? updateColumns,
    _is.WhereExpressionBuilder<SessionDefaultTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SessionDefault>(
      row,
      conflictColumns: conflictColumns(SessionDefault.t),
      updateColumns: updateColumns?.call(SessionDefault.t),
      updateWhere: updateWhere?.call(SessionDefault.t),
      transaction: transaction,
    );
  }

  /// Updates all [SessionDefault]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SessionDefault>> update(
    _is.DatabaseSession session,
    List<SessionDefault> rows, {
    _is.ColumnSelections<SessionDefaultTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SessionDefault>(
      rows,
      columns: columns?.call(SessionDefault.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SessionDefault]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SessionDefault> updateRow(
    _is.DatabaseSession session,
    SessionDefault row, {
    _is.ColumnSelections<SessionDefaultTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<SessionDefault>(
      row,
      columns: columns?.call(SessionDefault.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SessionDefault] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SessionDefault?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<SessionDefaultUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<SessionDefault>(
      id,
      columnValues: columnValues(SessionDefault.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SessionDefault]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SessionDefault>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<SessionDefaultUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<SessionDefaultTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SessionDefault>(
      columnValues: columnValues(SessionDefault.t.updateTable),
      where: where(SessionDefault.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SessionDefault]s in the list and returns the deleted rows.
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
  Future<List<SessionDefault>> delete(
    _is.DatabaseSession session,
    List<SessionDefault> rows, {
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SessionDefault>(
      rows,
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SessionDefault].
  Future<SessionDefault> deleteRow(
    _is.DatabaseSession session,
    SessionDefault row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SessionDefault>(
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
  Future<List<SessionDefault>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SessionDefaultTable> where,
    _is.OrderByBuilder<SessionDefaultTable>? orderBy,
    _is.OrderByListBuilder<SessionDefaultTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SessionDefault>(
      where: where(SessionDefault.t),
      orderBy: orderBy?.call(SessionDefault.t),
      orderByList: orderByList?.call(SessionDefault.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SessionDefaultTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<SessionDefault>(
      where: where?.call(SessionDefault.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SessionDefault] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SessionDefaultTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SessionDefault>(
      where: where(SessionDefault.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
