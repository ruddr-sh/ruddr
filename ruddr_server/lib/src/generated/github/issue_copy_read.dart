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

/// How far the server's copy of a repository has read GitHub, its issues
/// (S579) and its open pull requests (S672; [PullCopy]) each, and your
/// looks at its issues' tabs ([IssueLooks]): one per repository, as
/// `owner/name` in lower case.
abstract class IssueCopyRead
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  IssueCopyRead._({
    this.id,
    required this.repository,
    this.readAt,
    this.pullsReadAt,
    this.pullsSince,
    this.since,
    this.login,
    this.yours,
    this.collaborators,
    this.community,
  });

  factory IssueCopyRead({
    int? id,
    required String repository,
    DateTime? readAt,
    DateTime? pullsReadAt,
    String? pullsSince,
    String? since,
    String? login,
    DateTime? yours,
    DateTime? collaborators,
    DateTime? community,
  }) = _IssueCopyReadImpl;

  factory IssueCopyRead.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueCopyRead(
      id: jsonSerialization['id'] as int?,
      repository: jsonSerialization['repository'] as String,
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      pullsReadAt: jsonSerialization['pullsReadAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['pullsReadAt'],
            ),
      pullsSince: jsonSerialization['pullsSince'] as String?,
      since: jsonSerialization['since'] as String?,
      login: jsonSerialization['login'] as String?,
      yours: jsonSerialization['yours'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['yours']),
      collaborators: jsonSerialization['collaborators'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['collaborators'],
            ),
      community: jsonSerialization['community'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['community']),
    );
  }

  static final t = IssueCopyReadTable();

  static const db = IssueCopyReadRepository._();

  @override
  int? id;

  String repository;

  /// When the copy's issues last matched GitHub; null before their first
  /// read ended.
  DateTime? readAt;

  /// When its open pull requests last did; null before their first read
  /// ended.
  DateTime? pullsReadAt;

  /// How far they've read what moved: the latest `updated_at` of a pull
  /// request or an issue taken, as GitHub wrote it, which the next reading
  /// asks for what moved since (S720); null before a reading took it all.
  String? pullsSince;

  /// The latest `updated_at` the copy has read, of an issue or a comment,
  /// as GitHub wrote it: the next read asks for what changed since.
  String? since;

  /// Your login on GitHub as the copy's last read took it: Yours, Find
  /// and the pull requests read by it after a restart while GitHub can't
  /// tell it.
  String? login;

  /// Your last look at each tab: the latest `othersAt` shown there.
  DateTime? yours;

  DateTime? collaborators;

  DateTime? community;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [IssueCopyRead]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueCopyRead copyWith({
    int? id,
    String? repository,
    DateTime? readAt = const _is.$UndefinedDateTime(),
    DateTime? pullsReadAt = const _is.$UndefinedDateTime(),
    String? pullsSince,
    String? since,
    String? login,
    DateTime? yours = const _is.$UndefinedDateTime(),
    DateTime? collaborators = const _is.$UndefinedDateTime(),
    DateTime? community = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueCopyRead',
      if (id != null) 'id': id,
      'repository': repository,
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (pullsReadAt != null) 'pullsReadAt': pullsReadAt?.toJson(),
      if (pullsSince != null) 'pullsSince': pullsSince,
      if (since != null) 'since': since,
      if (login != null) 'login': login,
      if (yours != null) 'yours': yours?.toJson(),
      if (collaborators != null) 'collaborators': collaborators?.toJson(),
      if (community != null) 'community': community?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static IssueCopyReadInclude include() {
    return IssueCopyReadInclude._();
  }

  static IssueCopyReadIncludeList includeList({
    _is.WhereExpressionBuilder<IssueCopyReadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    IssueCopyReadInclude? include,
  }) {
    return IssueCopyReadIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueCopyReadImpl extends IssueCopyRead {
  _IssueCopyReadImpl({
    int? id,
    required String repository,
    DateTime? readAt,
    DateTime? pullsReadAt,
    String? pullsSince,
    String? since,
    String? login,
    DateTime? yours,
    DateTime? collaborators,
    DateTime? community,
  }) : super._(
         id: id,
         repository: repository,
         readAt: readAt,
         pullsReadAt: pullsReadAt,
         pullsSince: pullsSince,
         since: since,
         login: login,
         yours: yours,
         collaborators: collaborators,
         community: community,
       );

  /// Returns a shallow copy of this [IssueCopyRead]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueCopyRead copyWith({
    Object? id = _Undefined,
    String? repository,
    DateTime? readAt = const _is.$UndefinedDateTime(),
    DateTime? pullsReadAt = const _is.$UndefinedDateTime(),
    Object? pullsSince = _Undefined,
    Object? since = _Undefined,
    Object? login = _Undefined,
    DateTime? yours = const _is.$UndefinedDateTime(),
    DateTime? collaborators = const _is.$UndefinedDateTime(),
    DateTime? community = const _is.$UndefinedDateTime(),
  }) {
    return IssueCopyRead(
      id: id is int? ? id : this.id,
      repository: repository ?? this.repository,
      readAt: readAt is _is.UndefinedSentinel ? this.readAt : readAt,
      pullsReadAt: pullsReadAt is _is.UndefinedSentinel
          ? this.pullsReadAt
          : pullsReadAt,
      pullsSince: pullsSince is String? ? pullsSince : this.pullsSince,
      since: since is String? ? since : this.since,
      login: login is String? ? login : this.login,
      yours: yours is _is.UndefinedSentinel ? this.yours : yours,
      collaborators: collaborators is _is.UndefinedSentinel
          ? this.collaborators
          : collaborators,
      community: community is _is.UndefinedSentinel
          ? this.community
          : community,
    );
  }
}

class IssueCopyReadUpdateTable extends _is.UpdateTable<IssueCopyReadTable> {
  IssueCopyReadUpdateTable(super.table);

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> readAt(DateTime? value) =>
      _is.ColumnValue(
        table.readAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> pullsReadAt(DateTime? value) =>
      _is.ColumnValue(
        table.pullsReadAt,
        value,
      );

  _is.ColumnValue<String, String> pullsSince(String? value) => _is.ColumnValue(
    table.pullsSince,
    value,
  );

  _is.ColumnValue<String, String> since(String? value) => _is.ColumnValue(
    table.since,
    value,
  );

  _is.ColumnValue<String, String> login(String? value) => _is.ColumnValue(
    table.login,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> yours(DateTime? value) => _is.ColumnValue(
    table.yours,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> collaborators(DateTime? value) =>
      _is.ColumnValue(
        table.collaborators,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> community(DateTime? value) =>
      _is.ColumnValue(
        table.community,
        value,
      );
}

class IssueCopyReadTable extends _is.Table<int?> {
  IssueCopyReadTable({super.tableRelation})
    : super(tableName: 'issue_copy_read') {
    updateTable = IssueCopyReadUpdateTable(this);
    repository = _is.ColumnString(
      'repository',
      this,
    );
    readAt = _is.ColumnDateTime(
      'readAt',
      this,
    );
    pullsReadAt = _is.ColumnDateTime(
      'pullsReadAt',
      this,
    );
    pullsSince = _is.ColumnString(
      'pullsSince',
      this,
    );
    since = _is.ColumnString(
      'since',
      this,
    );
    login = _is.ColumnString(
      'login',
      this,
    );
    yours = _is.ColumnDateTime(
      'yours',
      this,
    );
    collaborators = _is.ColumnDateTime(
      'collaborators',
      this,
    );
    community = _is.ColumnDateTime(
      'community',
      this,
    );
  }

  late final IssueCopyReadUpdateTable updateTable;

  late final _is.ColumnString repository;

  /// When the copy's issues last matched GitHub; null before their first
  /// read ended.
  late final _is.ColumnDateTime readAt;

  /// When its open pull requests last did; null before their first read
  /// ended.
  late final _is.ColumnDateTime pullsReadAt;

  /// How far they've read what moved: the latest `updated_at` of a pull
  /// request or an issue taken, as GitHub wrote it, which the next reading
  /// asks for what moved since (S720); null before a reading took it all.
  late final _is.ColumnString pullsSince;

  /// The latest `updated_at` the copy has read, of an issue or a comment,
  /// as GitHub wrote it: the next read asks for what changed since.
  late final _is.ColumnString since;

  /// Your login on GitHub as the copy's last read took it: Yours, Find
  /// and the pull requests read by it after a restart while GitHub can't
  /// tell it.
  late final _is.ColumnString login;

  /// Your last look at each tab: the latest `othersAt` shown there.
  late final _is.ColumnDateTime yours;

  late final _is.ColumnDateTime collaborators;

  late final _is.ColumnDateTime community;

  @override
  List<_is.Column> get columns => [
    id,
    repository,
    readAt,
    pullsReadAt,
    pullsSince,
    since,
    login,
    yours,
    collaborators,
    community,
  ];
}

class IssueCopyReadInclude extends _is.IncludeObject {
  IssueCopyReadInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => IssueCopyRead.t;
}

class IssueCopyReadIncludeList extends _is.IncludeList {
  IssueCopyReadIncludeList._({
    _is.WhereExpressionBuilder<IssueCopyReadTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(IssueCopyRead.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => IssueCopyRead.t;
}

class IssueCopyReadRepository {
  const IssueCopyReadRepository._();

  /// Returns a list of [IssueCopyRead]s matching the given query parameters.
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
  Future<List<IssueCopyRead>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyReadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<IssueCopyRead>(
      where: where?.call(IssueCopyRead.t),
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [IssueCopyRead]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `IssueCopyRead.t`.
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
  _ida.Stream<List<IssueCopyRead>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyReadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<IssueCopyRead>(
      where: where?.call(IssueCopyRead.t),
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [IssueCopyRead] matching the given query parameters.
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
  Future<IssueCopyRead?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyReadTable>? where,
    int? offset,
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<IssueCopyRead>(
      where: where?.call(IssueCopyRead.t),
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [IssueCopyRead] by its [id] or null if no such row exists.
  Future<IssueCopyRead?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<IssueCopyRead>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [IssueCopyRead]s in the list and returns the inserted rows.
  ///
  /// The returned [IssueCopyRead]s will have their `id` fields set.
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
  Future<List<IssueCopyRead>> insert(
    _is.DatabaseSession session,
    List<IssueCopyRead> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<IssueCopyRead>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [IssueCopyRead] and returns the inserted row.
  ///
  /// The returned [IssueCopyRead] will have its `id` field set.
  Future<IssueCopyRead> insertRow(
    _is.DatabaseSession session,
    IssueCopyRead row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<IssueCopyRead>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [IssueCopyRead]s in the list and returns the resulting rows.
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
  /// The returned [IssueCopyRead]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopyRead>> upsert(
    _is.DatabaseSession session,
    List<IssueCopyRead> rows, {
    required _is.ColumnSelections<IssueCopyReadTable> conflictColumns,
    _is.ColumnSelections<IssueCopyReadTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueCopyReadTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<IssueCopyRead>(
      rows,
      conflictColumns: conflictColumns(IssueCopyRead.t),
      updateColumns: updateColumns?.call(IssueCopyRead.t),
      updateWhere: updateWhere?.call(IssueCopyRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [IssueCopyRead] and returns the resulting row.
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
  /// The returned [IssueCopyRead] will have its `id` field set.
  Future<IssueCopyRead?> upsertRow(
    _is.DatabaseSession session,
    IssueCopyRead row, {
    required _is.ColumnSelections<IssueCopyReadTable> conflictColumns,
    _is.ColumnSelections<IssueCopyReadTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueCopyReadTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<IssueCopyRead>(
      row,
      conflictColumns: conflictColumns(IssueCopyRead.t),
      updateColumns: updateColumns?.call(IssueCopyRead.t),
      updateWhere: updateWhere?.call(IssueCopyRead.t),
      transaction: transaction,
    );
  }

  /// Updates all [IssueCopyRead]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopyRead>> update(
    _is.DatabaseSession session,
    List<IssueCopyRead> rows, {
    _is.ColumnSelections<IssueCopyReadTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<IssueCopyRead>(
      rows,
      columns: columns?.call(IssueCopyRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [IssueCopyRead]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<IssueCopyRead> updateRow(
    _is.DatabaseSession session,
    IssueCopyRead row, {
    _is.ColumnSelections<IssueCopyReadTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<IssueCopyRead>(
      row,
      columns: columns?.call(IssueCopyRead.t),
      transaction: transaction,
    );
  }

  /// Updates a single [IssueCopyRead] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<IssueCopyRead?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<IssueCopyReadUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<IssueCopyRead>(
      id,
      columnValues: columnValues(IssueCopyRead.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [IssueCopyRead]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopyRead>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<IssueCopyReadUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<IssueCopyReadTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<IssueCopyRead>(
      columnValues: columnValues(IssueCopyRead.t.updateTable),
      where: where(IssueCopyRead.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [IssueCopyRead]s in the list and returns the deleted rows.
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
  Future<List<IssueCopyRead>> delete(
    _is.DatabaseSession session,
    List<IssueCopyRead> rows, {
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<IssueCopyRead>(
      rows,
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [IssueCopyRead].
  Future<IssueCopyRead> deleteRow(
    _is.DatabaseSession session,
    IssueCopyRead row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<IssueCopyRead>(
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
  Future<List<IssueCopyRead>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueCopyReadTable> where,
    _is.OrderByBuilder<IssueCopyReadTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyReadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<IssueCopyRead>(
      where: where(IssueCopyRead.t),
      orderBy: orderBy?.call(IssueCopyRead.t),
      orderByList: orderByList?.call(IssueCopyRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyReadTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<IssueCopyRead>(
      where: where?.call(IssueCopyRead.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [IssueCopyRead] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueCopyReadTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<IssueCopyRead>(
      where: where(IssueCopyRead.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
