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

/// A night's run of a project's every test at its branch's tip (S473;
/// lands-speed/p5 C), beside the checkers: one a night, written as it
/// starts and as it ends, so a restart takes up one under way, and a night
/// the server missed runs at its next start, once. The newest clean one
/// keeps the project's last clean tip.
abstract class NightlyRun
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  NightlyRun._({
    this.id,
    required this.project,
    required this.night,
    required this.key,
    required this.folder,
    required this.worktree,
    required this.tip,
    required this.startedAt,
    this.endedAt,
    this.clean,
  });

  factory NightlyRun({
    int? id,
    required String project,
    required String night,
    required String key,
    required String folder,
    required String worktree,
    required String tip,
    required DateTime startedAt,
    DateTime? endedAt,
    bool? clean,
  }) = _NightlyRunImpl;

  factory NightlyRun.fromJson(Map<String, dynamic> jsonSerialization) {
    return NightlyRun(
      id: jsonSerialization['id'] as int?,
      project: jsonSerialization['project'] as String,
      night: jsonSerialization['night'] as String,
      key: jsonSerialization['key'] as String,
      folder: jsonSerialization['folder'] as String,
      worktree: jsonSerialization['worktree'] as String,
      tip: jsonSerialization['tip'] as String,
      startedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['startedAt'],
      ),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      clean: jsonSerialization['clean'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['clean']),
    );
  }

  static final t = NightlyRunTable();

  static const db = NightlyRunRepository._();

  @override
  int? id;

  /// Its project's name, as its settings name it.
  String project;

  /// The night it's of, the local date of the time it ran for, as
  /// `2026-12-15`.
  String night;

  /// Its key, 16 hex digits, which names its worktree and its files.
  String key;

  /// Its project's folder, and its worktree in it, at [tip], its branch's
  /// tip as it started.
  String folder;

  String worktree;

  String tip;

  DateTime startedAt;

  /// Its end, and whether it was clean: no file failed twice, which moves
  /// the last clean tip; null till it ended.
  DateTime? endedAt;

  bool? clean;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [NightlyRun]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  NightlyRun copyWith({
    int? id,
    String? project,
    String? night,
    String? key,
    String? folder,
    String? worktree,
    String? tip,
    DateTime? startedAt,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    bool? clean,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NightlyRun',
      if (id != null) 'id': id,
      'project': project,
      'night': night,
      'key': key,
      'folder': folder,
      'worktree': worktree,
      'tip': tip,
      'startedAt': startedAt.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (clean != null) 'clean': clean,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static NightlyRunInclude include() {
    return NightlyRunInclude._();
  }

  static NightlyRunIncludeList includeList({
    _is.WhereExpressionBuilder<NightlyRunTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    NightlyRunInclude? include,
  }) {
    return NightlyRunIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _NightlyRunImpl extends NightlyRun {
  _NightlyRunImpl({
    int? id,
    required String project,
    required String night,
    required String key,
    required String folder,
    required String worktree,
    required String tip,
    required DateTime startedAt,
    DateTime? endedAt,
    bool? clean,
  }) : super._(
         id: id,
         project: project,
         night: night,
         key: key,
         folder: folder,
         worktree: worktree,
         tip: tip,
         startedAt: startedAt,
         endedAt: endedAt,
         clean: clean,
       );

  /// Returns a shallow copy of this [NightlyRun]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  NightlyRun copyWith({
    Object? id = _Undefined,
    String? project,
    String? night,
    String? key,
    String? folder,
    String? worktree,
    String? tip,
    DateTime? startedAt,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    Object? clean = _Undefined,
  }) {
    return NightlyRun(
      id: id is int? ? id : this.id,
      project: project ?? this.project,
      night: night ?? this.night,
      key: key ?? this.key,
      folder: folder ?? this.folder,
      worktree: worktree ?? this.worktree,
      tip: tip ?? this.tip,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      clean: clean is bool? ? clean : this.clean,
    );
  }
}

class NightlyRunUpdateTable extends _is.UpdateTable<NightlyRunTable> {
  NightlyRunUpdateTable(super.table);

  _is.ColumnValue<String, String> project(String value) => _is.ColumnValue(
    table.project,
    value,
  );

  _is.ColumnValue<String, String> night(String value) => _is.ColumnValue(
    table.night,
    value,
  );

  _is.ColumnValue<String, String> key(String value) => _is.ColumnValue(
    table.key,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<String, String> worktree(String value) => _is.ColumnValue(
    table.worktree,
    value,
  );

  _is.ColumnValue<String, String> tip(String value) => _is.ColumnValue(
    table.tip,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> startedAt(DateTime value) =>
      _is.ColumnValue(
        table.startedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<bool, bool> clean(bool? value) => _is.ColumnValue(
    table.clean,
    value,
  );
}

class NightlyRunTable extends _is.Table<int?> {
  NightlyRunTable({super.tableRelation}) : super(tableName: 'nightly_run') {
    updateTable = NightlyRunUpdateTable(this);
    project = _is.ColumnString(
      'project',
      this,
    );
    night = _is.ColumnString(
      'night',
      this,
    );
    key = _is.ColumnString(
      'key',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    worktree = _is.ColumnString(
      'worktree',
      this,
    );
    tip = _is.ColumnString(
      'tip',
      this,
    );
    startedAt = _is.ColumnDateTime(
      'startedAt',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    clean = _is.ColumnBool(
      'clean',
      this,
    );
  }

  late final NightlyRunUpdateTable updateTable;

  /// Its project's name, as its settings name it.
  late final _is.ColumnString project;

  /// The night it's of, the local date of the time it ran for, as
  /// `2026-12-15`.
  late final _is.ColumnString night;

  /// Its key, 16 hex digits, which names its worktree and its files.
  late final _is.ColumnString key;

  /// Its project's folder, and its worktree in it, at [tip], its branch's
  /// tip as it started.
  late final _is.ColumnString folder;

  late final _is.ColumnString worktree;

  late final _is.ColumnString tip;

  late final _is.ColumnDateTime startedAt;

  /// Its end, and whether it was clean: no file failed twice, which moves
  /// the last clean tip; null till it ended.
  late final _is.ColumnDateTime endedAt;

  late final _is.ColumnBool clean;

  @override
  List<_is.Column> get columns => [
    id,
    project,
    night,
    key,
    folder,
    worktree,
    tip,
    startedAt,
    endedAt,
    clean,
  ];
}

class NightlyRunInclude extends _is.IncludeObject {
  NightlyRunInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => NightlyRun.t;
}

class NightlyRunIncludeList extends _is.IncludeList {
  NightlyRunIncludeList._({
    _is.WhereExpressionBuilder<NightlyRunTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(NightlyRun.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => NightlyRun.t;
}

class NightlyRunRepository {
  const NightlyRunRepository._();

  /// Returns a list of [NightlyRun]s matching the given query parameters.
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
  Future<List<NightlyRun>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NightlyRunTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<NightlyRun>(
      where: where?.call(NightlyRun.t),
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [NightlyRun]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `NightlyRun.t`.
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
  _ida.Stream<List<NightlyRun>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NightlyRunTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<NightlyRun>(
      where: where?.call(NightlyRun.t),
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [NightlyRun] matching the given query parameters.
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
  Future<NightlyRun?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NightlyRunTable>? where,
    int? offset,
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<NightlyRun>(
      where: where?.call(NightlyRun.t),
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [NightlyRun] by its [id] or null if no such row exists.
  Future<NightlyRun?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<NightlyRun>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [NightlyRun]s in the list and returns the inserted rows.
  ///
  /// The returned [NightlyRun]s will have their `id` fields set.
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
  Future<List<NightlyRun>> insert(
    _is.DatabaseSession session,
    List<NightlyRun> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<NightlyRun>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [NightlyRun] and returns the inserted row.
  ///
  /// The returned [NightlyRun] will have its `id` field set.
  Future<NightlyRun> insertRow(
    _is.DatabaseSession session,
    NightlyRun row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<NightlyRun>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [NightlyRun]s in the list and returns the resulting rows.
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
  /// The returned [NightlyRun]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<NightlyRun>> upsert(
    _is.DatabaseSession session,
    List<NightlyRun> rows, {
    required _is.ColumnSelections<NightlyRunTable> conflictColumns,
    _is.ColumnSelections<NightlyRunTable>? updateColumns,
    _is.WhereExpressionBuilder<NightlyRunTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<NightlyRun>(
      rows,
      conflictColumns: conflictColumns(NightlyRun.t),
      updateColumns: updateColumns?.call(NightlyRun.t),
      updateWhere: updateWhere?.call(NightlyRun.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [NightlyRun] and returns the resulting row.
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
  /// The returned [NightlyRun] will have its `id` field set.
  Future<NightlyRun?> upsertRow(
    _is.DatabaseSession session,
    NightlyRun row, {
    required _is.ColumnSelections<NightlyRunTable> conflictColumns,
    _is.ColumnSelections<NightlyRunTable>? updateColumns,
    _is.WhereExpressionBuilder<NightlyRunTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<NightlyRun>(
      row,
      conflictColumns: conflictColumns(NightlyRun.t),
      updateColumns: updateColumns?.call(NightlyRun.t),
      updateWhere: updateWhere?.call(NightlyRun.t),
      transaction: transaction,
    );
  }

  /// Updates all [NightlyRun]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<NightlyRun>> update(
    _is.DatabaseSession session,
    List<NightlyRun> rows, {
    _is.ColumnSelections<NightlyRunTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<NightlyRun>(
      rows,
      columns: columns?.call(NightlyRun.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [NightlyRun]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<NightlyRun> updateRow(
    _is.DatabaseSession session,
    NightlyRun row, {
    _is.ColumnSelections<NightlyRunTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<NightlyRun>(
      row,
      columns: columns?.call(NightlyRun.t),
      transaction: transaction,
    );
  }

  /// Updates a single [NightlyRun] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<NightlyRun?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<NightlyRunUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<NightlyRun>(
      id,
      columnValues: columnValues(NightlyRun.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [NightlyRun]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<NightlyRun>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<NightlyRunUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<NightlyRunTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<NightlyRun>(
      columnValues: columnValues(NightlyRun.t.updateTable),
      where: where(NightlyRun.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [NightlyRun]s in the list and returns the deleted rows.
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
  Future<List<NightlyRun>> delete(
    _is.DatabaseSession session,
    List<NightlyRun> rows, {
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<NightlyRun>(
      rows,
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [NightlyRun].
  Future<NightlyRun> deleteRow(
    _is.DatabaseSession session,
    NightlyRun row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<NightlyRun>(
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
  Future<List<NightlyRun>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<NightlyRunTable> where,
    _is.OrderByBuilder<NightlyRunTable>? orderBy,
    _is.OrderByListBuilder<NightlyRunTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<NightlyRun>(
      where: where(NightlyRun.t),
      orderBy: orderBy?.call(NightlyRun.t),
      orderByList: orderByList?.call(NightlyRun.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NightlyRunTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<NightlyRun>(
      where: where?.call(NightlyRun.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [NightlyRun] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<NightlyRunTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<NightlyRun>(
      where: where(NightlyRun.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
