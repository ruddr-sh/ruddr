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

/// A pull request you pinned in its project's PRs view (S556; SPEC §6;
/// the GitHub page's Collaborators, rule 2): pinned PRs come first, in
/// the order you pinned them. Gone once you unpin it, or once it's no
/// longer open.
abstract class PullRequestPin
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PullRequestPin._({
    this.id,
    required this.projectId,
    required this.repository,
    required this.number,
    required this.place,
  });

  factory PullRequestPin({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    required int place,
  }) = _PullRequestPinImpl;

  factory PullRequestPin.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestPin(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      place: jsonSerialization['place'] as int,
    );
  }

  static final t = PullRequestPinTable();

  static const db = PullRequestPinRepository._();

  @override
  int? id;

  int projectId;

  /// Its repository on GitHub, as `owner/name`, as the project's was when
  /// you pinned it.
  String repository;

  int number;

  /// Its place among the project's pins, the lowest first: one past the
  /// last as it's pinned.
  int place;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PullRequestPin]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PullRequestPin copyWith({
    int? id,
    int? projectId,
    String? repository,
    int? number,
    int? place,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestPin',
      if (id != null) 'id': id,
      'projectId': projectId,
      'repository': repository,
      'number': number,
      'place': place,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PullRequestPinInclude include() {
    return PullRequestPinInclude._();
  }

  static PullRequestPinIncludeList includeList({
    _is.WhereExpressionBuilder<PullRequestPinTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    PullRequestPinInclude? include,
  }) {
    return PullRequestPinIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestPinImpl extends PullRequestPin {
  _PullRequestPinImpl({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    required int place,
  }) : super._(
         id: id,
         projectId: projectId,
         repository: repository,
         number: number,
         place: place,
       );

  /// Returns a shallow copy of this [PullRequestPin]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PullRequestPin copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? repository,
    int? number,
    int? place,
  }) {
    return PullRequestPin(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      place: place ?? this.place,
    );
  }
}

class PullRequestPinUpdateTable extends _is.UpdateTable<PullRequestPinTable> {
  PullRequestPinUpdateTable(super.table);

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

  _is.ColumnValue<int, int> place(int value) => _is.ColumnValue(
    table.place,
    value,
  );
}

class PullRequestPinTable extends _is.Table<int?> {
  PullRequestPinTable({super.tableRelation})
    : super(tableName: 'pull_request_pin') {
    updateTable = PullRequestPinUpdateTable(this);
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
    place = _is.ColumnInt(
      'place',
      this,
    );
  }

  late final PullRequestPinUpdateTable updateTable;

  late final _is.ColumnInt projectId;

  /// Its repository on GitHub, as `owner/name`, as the project's was when
  /// you pinned it.
  late final _is.ColumnString repository;

  late final _is.ColumnInt number;

  /// Its place among the project's pins, the lowest first: one past the
  /// last as it's pinned.
  late final _is.ColumnInt place;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    repository,
    number,
    place,
  ];
}

class PullRequestPinInclude extends _is.IncludeObject {
  PullRequestPinInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PullRequestPin.t;
}

class PullRequestPinIncludeList extends _is.IncludeList {
  PullRequestPinIncludeList._({
    _is.WhereExpressionBuilder<PullRequestPinTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PullRequestPin.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PullRequestPin.t;
}

class PullRequestPinRepository {
  const PullRequestPinRepository._();

  /// Returns a list of [PullRequestPin]s matching the given query parameters.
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
  Future<List<PullRequestPin>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestPinTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PullRequestPin>(
      where: where?.call(PullRequestPin.t),
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PullRequestPin]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PullRequestPin.t`.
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
  _ida.Stream<List<PullRequestPin>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestPinTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PullRequestPin>(
      where: where?.call(PullRequestPin.t),
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PullRequestPin] matching the given query parameters.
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
  Future<PullRequestPin?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestPinTable>? where,
    int? offset,
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PullRequestPin>(
      where: where?.call(PullRequestPin.t),
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PullRequestPin] by its [id] or null if no such row exists.
  Future<PullRequestPin?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PullRequestPin>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PullRequestPin]s in the list and returns the inserted rows.
  ///
  /// The returned [PullRequestPin]s will have their `id` fields set.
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
  Future<List<PullRequestPin>> insert(
    _is.DatabaseSession session,
    List<PullRequestPin> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PullRequestPin>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PullRequestPin] and returns the inserted row.
  ///
  /// The returned [PullRequestPin] will have its `id` field set.
  Future<PullRequestPin> insertRow(
    _is.DatabaseSession session,
    PullRequestPin row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PullRequestPin>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PullRequestPin]s in the list and returns the resulting rows.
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
  /// The returned [PullRequestPin]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullRequestPin>> upsert(
    _is.DatabaseSession session,
    List<PullRequestPin> rows, {
    required _is.ColumnSelections<PullRequestPinTable> conflictColumns,
    _is.ColumnSelections<PullRequestPinTable>? updateColumns,
    _is.WhereExpressionBuilder<PullRequestPinTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PullRequestPin>(
      rows,
      conflictColumns: conflictColumns(PullRequestPin.t),
      updateColumns: updateColumns?.call(PullRequestPin.t),
      updateWhere: updateWhere?.call(PullRequestPin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PullRequestPin] and returns the resulting row.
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
  /// The returned [PullRequestPin] will have its `id` field set.
  Future<PullRequestPin?> upsertRow(
    _is.DatabaseSession session,
    PullRequestPin row, {
    required _is.ColumnSelections<PullRequestPinTable> conflictColumns,
    _is.ColumnSelections<PullRequestPinTable>? updateColumns,
    _is.WhereExpressionBuilder<PullRequestPinTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PullRequestPin>(
      row,
      conflictColumns: conflictColumns(PullRequestPin.t),
      updateColumns: updateColumns?.call(PullRequestPin.t),
      updateWhere: updateWhere?.call(PullRequestPin.t),
      transaction: transaction,
    );
  }

  /// Updates all [PullRequestPin]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullRequestPin>> update(
    _is.DatabaseSession session,
    List<PullRequestPin> rows, {
    _is.ColumnSelections<PullRequestPinTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PullRequestPin>(
      rows,
      columns: columns?.call(PullRequestPin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PullRequestPin]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PullRequestPin> updateRow(
    _is.DatabaseSession session,
    PullRequestPin row, {
    _is.ColumnSelections<PullRequestPinTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PullRequestPin>(
      row,
      columns: columns?.call(PullRequestPin.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PullRequestPin] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PullRequestPin?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PullRequestPinUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PullRequestPin>(
      id,
      columnValues: columnValues(PullRequestPin.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PullRequestPin]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullRequestPin>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PullRequestPinUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PullRequestPinTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PullRequestPin>(
      columnValues: columnValues(PullRequestPin.t.updateTable),
      where: where(PullRequestPin.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PullRequestPin]s in the list and returns the deleted rows.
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
  Future<List<PullRequestPin>> delete(
    _is.DatabaseSession session,
    List<PullRequestPin> rows, {
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PullRequestPin>(
      rows,
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PullRequestPin].
  Future<PullRequestPin> deleteRow(
    _is.DatabaseSession session,
    PullRequestPin row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PullRequestPin>(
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
  Future<List<PullRequestPin>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PullRequestPinTable> where,
    _is.OrderByBuilder<PullRequestPinTable>? orderBy,
    _is.OrderByListBuilder<PullRequestPinTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PullRequestPin>(
      where: where(PullRequestPin.t),
      orderBy: orderBy?.call(PullRequestPin.t),
      orderByList: orderByList?.call(PullRequestPin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullRequestPinTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PullRequestPin>(
      where: where?.call(PullRequestPin.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PullRequestPin] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PullRequestPinTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PullRequestPin>(
      where: where(PullRequestPin.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
