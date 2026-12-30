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

/// A pull request you ignored in its project's PRs view (S876; SPEC §6;
/// github.md, *Pull requests, Collaborators*): it waits in its lane's fold
/// on every device. Beside your pins, as one is a time and the other a
/// place: a PR has one or the other, the last you gave it. Gone once you
/// bring it back or pin it; once your review is asked for again after
/// [ignoredAt], or it's closed and opened again ([PullCopy.backAt],
/// [PullCopy.teamsAsked]), for good; or once it's no longer open.
abstract class PullRequestIgnore
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PullRequestIgnore._({
    this.id,
    required this.projectId,
    required this.repository,
    required this.number,
    required this.ignoredAt,
  });

  factory PullRequestIgnore({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    required DateTime ignoredAt,
  }) = _PullRequestIgnoreImpl;

  factory PullRequestIgnore.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestIgnore(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      ignoredAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['ignoredAt'],
      ),
    );
  }

  static final t = PullRequestIgnoreTable();

  static const db = PullRequestIgnoreRepository._();

  @override
  int? id;

  int projectId;

  /// Its repository on GitHub, as `owner/name`, as the project's was when
  /// you ignored it.
  String repository;

  int number;

  /// When you ignored it; or, where GitHub dates a request it already had
  /// past that, this computer's clock behind GitHub's, that request's time.
  DateTime ignoredAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PullRequestIgnore]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PullRequestIgnore copyWith({
    int? id,
    int? projectId,
    String? repository,
    int? number,
    DateTime? ignoredAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestIgnore',
      if (id != null) 'id': id,
      'projectId': projectId,
      'repository': repository,
      'number': number,
      'ignoredAt': ignoredAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PullRequestIgnoreInclude include() {
    return PullRequestIgnoreInclude._();
  }

  static PullRequestIgnoreIncludeList includeList({
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    PullRequestIgnoreInclude? include,
  }) {
    return PullRequestIgnoreIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestIgnoreImpl extends PullRequestIgnore {
  _PullRequestIgnoreImpl({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    required DateTime ignoredAt,
  }) : super._(
         id: id,
         projectId: projectId,
         repository: repository,
         number: number,
         ignoredAt: ignoredAt,
       );

  /// Returns a shallow copy of this [PullRequestIgnore]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PullRequestIgnore copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? repository,
    int? number,
    DateTime? ignoredAt,
  }) {
    return PullRequestIgnore(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      ignoredAt: ignoredAt ?? this.ignoredAt,
    );
  }
}

class PullRequestIgnoreUpdateTable
    extends _is.UpdateTable<PullRequestIgnoreTable> {
  PullRequestIgnoreUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> ignoredAt(DateTime value) =>
      _is.ColumnValue(
        table.ignoredAt,
        value,
      );
}

class PullRequestIgnoreTable extends _is.Table<int?> {
  PullRequestIgnoreTable({super.tableRelation})
    : super(tableName: 'pull_request_ignore') {
    updateTable = PullRequestIgnoreUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    repository = _is.ColumnString(
      'repository',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    ignoredAt = _is.ColumnDateTime(
      'ignoredAt',
      this,
    );
  }

  late final PullRequestIgnoreUpdateTable updateTable;

  late final _is.ColumnInt projectId;

  /// Its repository on GitHub, as `owner/name`, as the project's was when
  /// you ignored it.
  late final _is.ColumnString repository;

  late final _is.ColumnInt number;

  /// When you ignored it; or, where GitHub dates a request it already had
  /// past that, this computer's clock behind GitHub's, that request's time.
  late final _is.ColumnDateTime ignoredAt;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    repository,
    number,
    ignoredAt,
  ];
}

class PullRequestIgnoreInclude extends _is.IncludeObject {
  PullRequestIgnoreInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PullRequestIgnore.t;
}

class PullRequestIgnoreIncludeList extends _is.IncludeList {
  PullRequestIgnoreIncludeList._({
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PullRequestIgnore.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PullRequestIgnore.t;
}

class PullRequestIgnoreRepository {
  const PullRequestIgnoreRepository._();

  /// Returns a list of [PullRequestIgnore]s matching the given query parameters.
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
  Future<List<PullRequestIgnore>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PullRequestIgnore>(
      where: where?.call(PullRequestIgnore.t),
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PullRequestIgnore]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PullRequestIgnore.t`.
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
  _ida.Stream<List<PullRequestIgnore>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PullRequestIgnore>(
      where: where?.call(PullRequestIgnore.t),
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PullRequestIgnore] matching the given query parameters.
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
  Future<PullRequestIgnore?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? where,
    int? offset,
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PullRequestIgnore>(
      where: where?.call(PullRequestIgnore.t),
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PullRequestIgnore] by its [id] or null if no such row exists.
  Future<PullRequestIgnore?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PullRequestIgnore>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PullRequestIgnore]s in the list and returns the inserted rows.
  ///
  /// The returned [PullRequestIgnore]s will have their `id` fields set.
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
  Future<List<PullRequestIgnore>> insert(
    _is.DatabaseSession session,
    List<PullRequestIgnore> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PullRequestIgnore>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PullRequestIgnore] and returns the inserted row.
  ///
  /// The returned [PullRequestIgnore] will have its `id` field set.
  Future<PullRequestIgnore> insertRow(
    _is.DatabaseSession session,
    PullRequestIgnore row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PullRequestIgnore>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PullRequestIgnore]s in the list and returns the resulting rows.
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
  /// The returned [PullRequestIgnore]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullRequestIgnore>> upsert(
    _is.DatabaseSession session,
    List<PullRequestIgnore> rows, {
    required _is.ColumnSelections<PullRequestIgnoreTable> conflictColumns,
    _is.ColumnSelections<PullRequestIgnoreTable>? updateColumns,
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PullRequestIgnore>(
      rows,
      conflictColumns: conflictColumns(PullRequestIgnore.t),
      updateColumns: updateColumns?.call(PullRequestIgnore.t),
      updateWhere: updateWhere?.call(PullRequestIgnore.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PullRequestIgnore] and returns the resulting row.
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
  /// The returned [PullRequestIgnore] will have its `id` field set.
  Future<PullRequestIgnore?> upsertRow(
    _is.DatabaseSession session,
    PullRequestIgnore row, {
    required _is.ColumnSelections<PullRequestIgnoreTable> conflictColumns,
    _is.ColumnSelections<PullRequestIgnoreTable>? updateColumns,
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PullRequestIgnore>(
      row,
      conflictColumns: conflictColumns(PullRequestIgnore.t),
      updateColumns: updateColumns?.call(PullRequestIgnore.t),
      updateWhere: updateWhere?.call(PullRequestIgnore.t),
      transaction: transaction,
    );
  }

  /// Updates all [PullRequestIgnore]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullRequestIgnore>> update(
    _is.DatabaseSession session,
    List<PullRequestIgnore> rows, {
    _is.ColumnSelections<PullRequestIgnoreTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PullRequestIgnore>(
      rows,
      columns: columns?.call(PullRequestIgnore.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PullRequestIgnore]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PullRequestIgnore> updateRow(
    _is.DatabaseSession session,
    PullRequestIgnore row, {
    _is.ColumnSelections<PullRequestIgnoreTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PullRequestIgnore>(
      row,
      columns: columns?.call(PullRequestIgnore.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PullRequestIgnore] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PullRequestIgnore?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PullRequestIgnoreUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PullRequestIgnore>(
      id,
      columnValues: columnValues(PullRequestIgnore.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PullRequestIgnore]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullRequestIgnore>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PullRequestIgnoreUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<PullRequestIgnoreTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PullRequestIgnore>(
      columnValues: columnValues(PullRequestIgnore.t.updateTable),
      where: where(PullRequestIgnore.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PullRequestIgnore]s in the list and returns the deleted rows.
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
  Future<List<PullRequestIgnore>> delete(
    _is.DatabaseSession session,
    List<PullRequestIgnore> rows, {
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PullRequestIgnore>(
      rows,
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PullRequestIgnore].
  Future<PullRequestIgnore> deleteRow(
    _is.DatabaseSession session,
    PullRequestIgnore row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PullRequestIgnore>(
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
  Future<List<PullRequestIgnore>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PullRequestIgnoreTable> where,
    _is.OrderByBuilder<PullRequestIgnoreTable>? orderBy,
    _is.OrderByListBuilder<PullRequestIgnoreTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PullRequestIgnore>(
      where: where(PullRequestIgnore.t),
      orderBy: orderBy?.call(PullRequestIgnore.t),
      orderByList: orderByList?.call(PullRequestIgnore.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestIgnoreTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PullRequestIgnore>(
      where: where?.call(PullRequestIgnore.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PullRequestIgnore] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PullRequestIgnoreTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PullRequestIgnore>(
      where: where(PullRequestIgnore.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
