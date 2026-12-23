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
import '../github/collaborator_standing.dart' as _iu1efydi;

/// A login of a project's Collaborators list that you moved (S556; SPEC
/// §6; the GitHub page's Collaborators list, rules 1 and 2): one you
/// added, or one you moved to Community. The list starts from GitHub's
/// author association, MEMBER, OWNER and COLLABORATOR, and dependabot;
/// only your moves are kept.
abstract class CollaboratorLogin
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  CollaboratorLogin._({
    this.id,
    required this.projectId,
    required this.login,
    required this.standing,
    required this.movedAt,
  });

  factory CollaboratorLogin({
    int? id,
    required int projectId,
    required String login,
    required _iu1efydi.CollaboratorStanding standing,
    required DateTime movedAt,
  }) = _CollaboratorLoginImpl;

  factory CollaboratorLogin.fromJson(Map<String, dynamic> jsonSerialization) {
    return CollaboratorLogin(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      login: jsonSerialization['login'] as String,
      standing: _iu1efydi.CollaboratorStanding.fromJson(
        (jsonSerialization['standing'] as String),
      ),
      movedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['movedAt']),
    );
  }

  static final t = CollaboratorLoginTable();

  static const db = CollaboratorLoginRepository._();

  @override
  int? id;

  int projectId;

  /// The login, as GitHub writes it.
  String login;

  _iu1efydi.CollaboratorStanding standing;

  DateTime movedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [CollaboratorLogin]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  CollaboratorLogin copyWith({
    int? id,
    int? projectId,
    String? login,
    _iu1efydi.CollaboratorStanding? standing,
    DateTime? movedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CollaboratorLogin',
      if (id != null) 'id': id,
      'projectId': projectId,
      'login': login,
      'standing': standing.toJson(),
      'movedAt': movedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static CollaboratorLoginInclude include() {
    return CollaboratorLoginInclude._();
  }

  static CollaboratorLoginIncludeList includeList({
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    CollaboratorLoginInclude? include,
  }) {
    return CollaboratorLoginIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CollaboratorLoginImpl extends CollaboratorLogin {
  _CollaboratorLoginImpl({
    int? id,
    required int projectId,
    required String login,
    required _iu1efydi.CollaboratorStanding standing,
    required DateTime movedAt,
  }) : super._(
         id: id,
         projectId: projectId,
         login: login,
         standing: standing,
         movedAt: movedAt,
       );

  /// Returns a shallow copy of this [CollaboratorLogin]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  CollaboratorLogin copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? login,
    _iu1efydi.CollaboratorStanding? standing,
    DateTime? movedAt,
  }) {
    return CollaboratorLogin(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      login: login ?? this.login,
      standing: standing ?? this.standing,
      movedAt: movedAt ?? this.movedAt,
    );
  }
}

class CollaboratorLoginUpdateTable
    extends _is.UpdateTable<CollaboratorLoginTable> {
  CollaboratorLoginUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> login(String value) => _is.ColumnValue(
    table.login,
    value,
  );

  _is.ColumnValue<
    _iu1efydi.CollaboratorStanding,
    _iu1efydi.CollaboratorStanding
  >
  standing(_iu1efydi.CollaboratorStanding value) => _is.ColumnValue(
    table.standing,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> movedAt(DateTime value) =>
      _is.ColumnValue(
        table.movedAt,
        value,
      );
}

class CollaboratorLoginTable extends _is.Table<int?> {
  CollaboratorLoginTable({super.tableRelation})
    : super(tableName: 'collaborator_login') {
    updateTable = CollaboratorLoginUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    login = _is.ColumnString(
      'login',
      this,
    );
    standing = _is.ColumnEnum(
      'standing',
      this,
      _is.EnumSerialization.byName,
    );
    movedAt = _is.ColumnDateTime(
      'movedAt',
      this,
    );
  }

  late final CollaboratorLoginUpdateTable updateTable;

  late final _is.ColumnInt projectId;

  /// The login, as GitHub writes it.
  late final _is.ColumnString login;

  late final _is.ColumnEnum<_iu1efydi.CollaboratorStanding> standing;

  late final _is.ColumnDateTime movedAt;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    login,
    standing,
    movedAt,
  ];
}

class CollaboratorLoginInclude extends _is.IncludeObject {
  CollaboratorLoginInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => CollaboratorLogin.t;
}

class CollaboratorLoginIncludeList extends _is.IncludeList {
  CollaboratorLoginIncludeList._({
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(CollaboratorLogin.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => CollaboratorLogin.t;
}

class CollaboratorLoginRepository {
  const CollaboratorLoginRepository._();

  /// Returns a list of [CollaboratorLogin]s matching the given query parameters.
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
  Future<List<CollaboratorLogin>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<CollaboratorLogin>(
      where: where?.call(CollaboratorLogin.t),
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [CollaboratorLogin]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `CollaboratorLogin.t`.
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
  _ida.Stream<List<CollaboratorLogin>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<CollaboratorLogin>(
      where: where?.call(CollaboratorLogin.t),
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [CollaboratorLogin] matching the given query parameters.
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
  Future<CollaboratorLogin?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? where,
    int? offset,
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<CollaboratorLogin>(
      where: where?.call(CollaboratorLogin.t),
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [CollaboratorLogin] by its [id] or null if no such row exists.
  Future<CollaboratorLogin?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<CollaboratorLogin>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [CollaboratorLogin]s in the list and returns the inserted rows.
  ///
  /// The returned [CollaboratorLogin]s will have their `id` fields set.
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
  Future<List<CollaboratorLogin>> insert(
    _is.DatabaseSession session,
    List<CollaboratorLogin> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<CollaboratorLogin>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [CollaboratorLogin] and returns the inserted row.
  ///
  /// The returned [CollaboratorLogin] will have its `id` field set.
  Future<CollaboratorLogin> insertRow(
    _is.DatabaseSession session,
    CollaboratorLogin row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<CollaboratorLogin>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [CollaboratorLogin]s in the list and returns the resulting rows.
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
  /// The returned [CollaboratorLogin]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<CollaboratorLogin>> upsert(
    _is.DatabaseSession session,
    List<CollaboratorLogin> rows, {
    required _is.ColumnSelections<CollaboratorLoginTable> conflictColumns,
    _is.ColumnSelections<CollaboratorLoginTable>? updateColumns,
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<CollaboratorLogin>(
      rows,
      conflictColumns: conflictColumns(CollaboratorLogin.t),
      updateColumns: updateColumns?.call(CollaboratorLogin.t),
      updateWhere: updateWhere?.call(CollaboratorLogin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [CollaboratorLogin] and returns the resulting row.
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
  /// The returned [CollaboratorLogin] will have its `id` field set.
  Future<CollaboratorLogin?> upsertRow(
    _is.DatabaseSession session,
    CollaboratorLogin row, {
    required _is.ColumnSelections<CollaboratorLoginTable> conflictColumns,
    _is.ColumnSelections<CollaboratorLoginTable>? updateColumns,
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<CollaboratorLogin>(
      row,
      conflictColumns: conflictColumns(CollaboratorLogin.t),
      updateColumns: updateColumns?.call(CollaboratorLogin.t),
      updateWhere: updateWhere?.call(CollaboratorLogin.t),
      transaction: transaction,
    );
  }

  /// Updates all [CollaboratorLogin]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<CollaboratorLogin>> update(
    _is.DatabaseSession session,
    List<CollaboratorLogin> rows, {
    _is.ColumnSelections<CollaboratorLoginTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<CollaboratorLogin>(
      rows,
      columns: columns?.call(CollaboratorLogin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [CollaboratorLogin]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<CollaboratorLogin> updateRow(
    _is.DatabaseSession session,
    CollaboratorLogin row, {
    _is.ColumnSelections<CollaboratorLoginTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<CollaboratorLogin>(
      row,
      columns: columns?.call(CollaboratorLogin.t),
      transaction: transaction,
    );
  }

  /// Updates a single [CollaboratorLogin] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<CollaboratorLogin?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<CollaboratorLoginUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<CollaboratorLogin>(
      id,
      columnValues: columnValues(CollaboratorLogin.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [CollaboratorLogin]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<CollaboratorLogin>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<CollaboratorLoginUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<CollaboratorLoginTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<CollaboratorLogin>(
      columnValues: columnValues(CollaboratorLogin.t.updateTable),
      where: where(CollaboratorLogin.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [CollaboratorLogin]s in the list and returns the deleted rows.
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
  Future<List<CollaboratorLogin>> delete(
    _is.DatabaseSession session,
    List<CollaboratorLogin> rows, {
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<CollaboratorLogin>(
      rows,
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [CollaboratorLogin].
  Future<CollaboratorLogin> deleteRow(
    _is.DatabaseSession session,
    CollaboratorLogin row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<CollaboratorLogin>(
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
  Future<List<CollaboratorLogin>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CollaboratorLoginTable> where,
    _is.OrderByBuilder<CollaboratorLoginTable>? orderBy,
    _is.OrderByListBuilder<CollaboratorLoginTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<CollaboratorLogin>(
      where: where(CollaboratorLogin.t),
      orderBy: orderBy?.call(CollaboratorLogin.t),
      orderByList: orderByList?.call(CollaboratorLogin.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CollaboratorLoginTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<CollaboratorLogin>(
      where: where?.call(CollaboratorLogin.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [CollaboratorLogin] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CollaboratorLoginTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<CollaboratorLogin>(
      where: where(CollaboratorLogin.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
