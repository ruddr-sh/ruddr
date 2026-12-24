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
import '../routines/routine_step.dart' as _ifi82znp;
import '../transcripts/goal_actor.dart' as _igggh86p;

/// A routine set, changed, turned off or on, or deleted (S682;
/// routines.md, *Setting one*): its line in its chat's thread, from the
/// server's records as your housekeeping's are. A run has none: its line is
/// its agent's own transcript's, where the run opened its turn.
abstract class RoutineMove
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  RoutineMove._({
    this.id,
    required this.chatId,
    required this.at,
    required this.step,
    required this.by,
    required this.name,
    this.runs,
  });

  factory RoutineMove({
    int? id,
    required int chatId,
    required DateTime at,
    required _ifi82znp.RoutineStep step,
    required _igggh86p.GoalActor by,
    required String name,
    String? runs,
  }) = _RoutineMoveImpl;

  factory RoutineMove.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoutineMove(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      step: _ifi82znp.RoutineStep.fromJson(
        (jsonSerialization['step'] as String),
      ),
      by: _igggh86p.GoalActor.fromJson((jsonSerialization['by'] as String)),
      name: jsonSerialization['name'] as String,
      runs: jsonSerialization['runs'] as String?,
    );
  }

  static final t = RoutineMoveTable();

  static const db = RoutineMoveRepository._();

  @override
  int? id;

  int chatId;

  DateTime at;

  _ifi82znp.RoutineStep step;

  _igggh86p.GoalActor by;

  /// Its name, and its words as they were then.
  String name;

  String? runs;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [RoutineMove]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  RoutineMove copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    _ifi82znp.RoutineStep? step,
    _igggh86p.GoalActor? by,
    String? name,
    String? runs,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoutineMove',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'step': step.toJson(),
      'by': by.toJson(),
      'name': name,
      if (runs != null) 'runs': runs,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static RoutineMoveInclude include() {
    return RoutineMoveInclude._();
  }

  static RoutineMoveIncludeList includeList({
    _is.WhereExpressionBuilder<RoutineMoveTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    RoutineMoveInclude? include,
  }) {
    return RoutineMoveIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoutineMoveImpl extends RoutineMove {
  _RoutineMoveImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required _ifi82znp.RoutineStep step,
    required _igggh86p.GoalActor by,
    required String name,
    String? runs,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         step: step,
         by: by,
         name: name,
         runs: runs,
       );

  /// Returns a shallow copy of this [RoutineMove]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  RoutineMove copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    _ifi82znp.RoutineStep? step,
    _igggh86p.GoalActor? by,
    String? name,
    Object? runs = _Undefined,
  }) {
    return RoutineMove(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      step: step ?? this.step,
      by: by ?? this.by,
      name: name ?? this.name,
      runs: runs is String? ? runs : this.runs,
    );
  }
}

class RoutineMoveUpdateTable extends _is.UpdateTable<RoutineMoveTable> {
  RoutineMoveUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<_ifi82znp.RoutineStep, _ifi82znp.RoutineStep> step(
    _ifi82znp.RoutineStep value,
  ) => _is.ColumnValue(
    table.step,
    value,
  );

  _is.ColumnValue<_igggh86p.GoalActor, _igggh86p.GoalActor> by(
    _igggh86p.GoalActor value,
  ) => _is.ColumnValue(
    table.by,
    value,
  );

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> runs(String? value) => _is.ColumnValue(
    table.runs,
    value,
  );
}

class RoutineMoveTable extends _is.Table<int?> {
  RoutineMoveTable({super.tableRelation}) : super(tableName: 'routine_move') {
    updateTable = RoutineMoveUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    step = _is.ColumnEnum(
      'step',
      this,
      _is.EnumSerialization.byName,
    );
    by = _is.ColumnEnum(
      'by',
      this,
      _is.EnumSerialization.byName,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    runs = _is.ColumnString(
      'runs',
      this,
    );
  }

  late final RoutineMoveUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnDateTime at;

  late final _is.ColumnEnum<_ifi82znp.RoutineStep> step;

  late final _is.ColumnEnum<_igggh86p.GoalActor> by;

  /// Its name, and its words as they were then.
  late final _is.ColumnString name;

  late final _is.ColumnString runs;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    step,
    by,
    name,
    runs,
  ];
}

class RoutineMoveInclude extends _is.IncludeObject {
  RoutineMoveInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => RoutineMove.t;
}

class RoutineMoveIncludeList extends _is.IncludeList {
  RoutineMoveIncludeList._({
    _is.WhereExpressionBuilder<RoutineMoveTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(RoutineMove.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => RoutineMove.t;
}

class RoutineMoveRepository {
  const RoutineMoveRepository._();

  /// Returns a list of [RoutineMove]s matching the given query parameters.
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
  Future<List<RoutineMove>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineMoveTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<RoutineMove>(
      where: where?.call(RoutineMove.t),
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [RoutineMove]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `RoutineMove.t`.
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
  _ida.Stream<List<RoutineMove>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineMoveTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<RoutineMove>(
      where: where?.call(RoutineMove.t),
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [RoutineMove] matching the given query parameters.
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
  Future<RoutineMove?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineMoveTable>? where,
    int? offset,
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<RoutineMove>(
      where: where?.call(RoutineMove.t),
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [RoutineMove] by its [id] or null if no such row exists.
  Future<RoutineMove?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<RoutineMove>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [RoutineMove]s in the list and returns the inserted rows.
  ///
  /// The returned [RoutineMove]s will have their `id` fields set.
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
  Future<List<RoutineMove>> insert(
    _is.DatabaseSession session,
    List<RoutineMove> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<RoutineMove>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [RoutineMove] and returns the inserted row.
  ///
  /// The returned [RoutineMove] will have its `id` field set.
  Future<RoutineMove> insertRow(
    _is.DatabaseSession session,
    RoutineMove row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<RoutineMove>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [RoutineMove]s in the list and returns the resulting rows.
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
  /// The returned [RoutineMove]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RoutineMove>> upsert(
    _is.DatabaseSession session,
    List<RoutineMove> rows, {
    required _is.ColumnSelections<RoutineMoveTable> conflictColumns,
    _is.ColumnSelections<RoutineMoveTable>? updateColumns,
    _is.WhereExpressionBuilder<RoutineMoveTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<RoutineMove>(
      rows,
      conflictColumns: conflictColumns(RoutineMove.t),
      updateColumns: updateColumns?.call(RoutineMove.t),
      updateWhere: updateWhere?.call(RoutineMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [RoutineMove] and returns the resulting row.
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
  /// The returned [RoutineMove] will have its `id` field set.
  Future<RoutineMove?> upsertRow(
    _is.DatabaseSession session,
    RoutineMove row, {
    required _is.ColumnSelections<RoutineMoveTable> conflictColumns,
    _is.ColumnSelections<RoutineMoveTable>? updateColumns,
    _is.WhereExpressionBuilder<RoutineMoveTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<RoutineMove>(
      row,
      conflictColumns: conflictColumns(RoutineMove.t),
      updateColumns: updateColumns?.call(RoutineMove.t),
      updateWhere: updateWhere?.call(RoutineMove.t),
      transaction: transaction,
    );
  }

  /// Updates all [RoutineMove]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RoutineMove>> update(
    _is.DatabaseSession session,
    List<RoutineMove> rows, {
    _is.ColumnSelections<RoutineMoveTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<RoutineMove>(
      rows,
      columns: columns?.call(RoutineMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [RoutineMove]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<RoutineMove> updateRow(
    _is.DatabaseSession session,
    RoutineMove row, {
    _is.ColumnSelections<RoutineMoveTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<RoutineMove>(
      row,
      columns: columns?.call(RoutineMove.t),
      transaction: transaction,
    );
  }

  /// Updates a single [RoutineMove] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<RoutineMove?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<RoutineMoveUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<RoutineMove>(
      id,
      columnValues: columnValues(RoutineMove.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [RoutineMove]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RoutineMove>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<RoutineMoveUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<RoutineMoveTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<RoutineMove>(
      columnValues: columnValues(RoutineMove.t.updateTable),
      where: where(RoutineMove.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [RoutineMove]s in the list and returns the deleted rows.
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
  Future<List<RoutineMove>> delete(
    _is.DatabaseSession session,
    List<RoutineMove> rows, {
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<RoutineMove>(
      rows,
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [RoutineMove].
  Future<RoutineMove> deleteRow(
    _is.DatabaseSession session,
    RoutineMove row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<RoutineMove>(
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
  Future<List<RoutineMove>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RoutineMoveTable> where,
    _is.OrderByBuilder<RoutineMoveTable>? orderBy,
    _is.OrderByListBuilder<RoutineMoveTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<RoutineMove>(
      where: where(RoutineMove.t),
      orderBy: orderBy?.call(RoutineMove.t),
      orderByList: orderByList?.call(RoutineMove.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineMoveTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<RoutineMove>(
      where: where?.call(RoutineMove.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [RoutineMove] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RoutineMoveTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<RoutineMove>(
      where: where(RoutineMove.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
