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

/// An open issue of a repository as the server's copy keeps it (S579;
/// github.md, *Issues*, *Reads and refresh*): what its row, Find and its
/// glance read, so the list opens at once after a restart, and with
/// GitHub out of reach. Its comments are [IssueCopyComment]s. By
/// repository, as `owner/name` in lower case, so two projects on one
/// repository share it. Gone once a read finds it closed.
abstract class IssueCopy
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  IssueCopy._({
    this.id,
    required this.repository,
    required this.number,
    required this.title,
    required this.author,
    required this.avatarUrl,
    required this.association,
    required this.labels,
    required this.assignees,
    required this.body,
    required this.openedAt,
    required this.updatedAt,
    required this.comments,
  });

  factory IssueCopy({
    int? id,
    required String repository,
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required String association,
    required List<String> labels,
    required List<String> assignees,
    required String body,
    required DateTime openedAt,
    required DateTime updatedAt,
    required int comments,
  }) = _IssueCopyImpl;

  factory IssueCopy.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueCopy(
      id: jsonSerialization['id'] as int?,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      author: jsonSerialization['author'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      association: jsonSerialization['association'] as String,
      labels: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['labels'],
      ),
      assignees: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['assignees'],
      ),
      body: jsonSerialization['body'] as String,
      openedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      updatedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
      comments: jsonSerialization['comments'] as int,
    );
  }

  static final t = IssueCopyTable();

  static const db = IssueCopyRepository._();

  @override
  int? id;

  String repository;

  int number;

  String title;

  /// Its author's login and the address of their avatar, and how they
  /// stand in the repository, GitHub's `author_association`.
  String author;

  String avatarUrl;

  String association;

  List<String> labels;

  /// The logins it's assigned to.
  List<String> assignees;

  /// Its opening post, Markdown.
  String body;

  DateTime openedAt;

  /// GitHub's `updated_at`.
  DateTime updatedAt;

  /// GitHub's count of its comments, as it last read it.
  int comments;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [IssueCopy]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueCopy copyWith({
    int? id,
    String? repository,
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    String? association,
    List<String>? labels,
    List<String>? assignees,
    String? body,
    DateTime? openedAt,
    DateTime? updatedAt,
    int? comments,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueCopy',
      if (id != null) 'id': id,
      'repository': repository,
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'association': association,
      'labels': labels.toJson(),
      'assignees': assignees.toJson(),
      'body': body,
      'openedAt': openedAt.toJson(),
      'updatedAt': updatedAt.toJson(),
      'comments': comments,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static IssueCopyInclude include() {
    return IssueCopyInclude._();
  }

  static IssueCopyIncludeList includeList({
    _is.WhereExpressionBuilder<IssueCopyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    IssueCopyInclude? include,
  }) {
    return IssueCopyIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueCopyImpl extends IssueCopy {
  _IssueCopyImpl({
    int? id,
    required String repository,
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required String association,
    required List<String> labels,
    required List<String> assignees,
    required String body,
    required DateTime openedAt,
    required DateTime updatedAt,
    required int comments,
  }) : super._(
         id: id,
         repository: repository,
         number: number,
         title: title,
         author: author,
         avatarUrl: avatarUrl,
         association: association,
         labels: labels,
         assignees: assignees,
         body: body,
         openedAt: openedAt,
         updatedAt: updatedAt,
         comments: comments,
       );

  /// Returns a shallow copy of this [IssueCopy]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueCopy copyWith({
    Object? id = _Undefined,
    String? repository,
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    String? association,
    List<String>? labels,
    List<String>? assignees,
    String? body,
    DateTime? openedAt,
    DateTime? updatedAt,
    int? comments,
  }) {
    return IssueCopy(
      id: id is int? ? id : this.id,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      title: title ?? this.title,
      author: author ?? this.author,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      association: association ?? this.association,
      labels: labels ?? this.labels.map((e0) => e0).toList(),
      assignees: assignees ?? this.assignees.map((e0) => e0).toList(),
      body: body ?? this.body,
      openedAt: openedAt ?? this.openedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      comments: comments ?? this.comments,
    );
  }
}

class IssueCopyUpdateTable extends _is.UpdateTable<IssueCopyTable> {
  IssueCopyUpdateTable(super.table);

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<String, String> title(String value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> author(String value) => _is.ColumnValue(
    table.author,
    value,
  );

  _is.ColumnValue<String, String> avatarUrl(String value) => _is.ColumnValue(
    table.avatarUrl,
    value,
  );

  _is.ColumnValue<String, String> association(String value) => _is.ColumnValue(
    table.association,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> labels(List<String> value) =>
      _is.ColumnValue(
        table.labels,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> assignees(List<String> value) =>
      _is.ColumnValue(
        table.assignees,
        value,
      );

  _is.ColumnValue<String, String> body(String value) => _is.ColumnValue(
    table.body,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> updatedAt(DateTime value) =>
      _is.ColumnValue(
        table.updatedAt,
        value,
      );

  _is.ColumnValue<int, int> comments(int value) => _is.ColumnValue(
    table.comments,
    value,
  );
}

class IssueCopyTable extends _is.Table<int?> {
  IssueCopyTable({super.tableRelation}) : super(tableName: 'issue_copy') {
    updateTable = IssueCopyUpdateTable(this);
    repository = _is.ColumnString(
      'repository',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    author = _is.ColumnString(
      'author',
      this,
    );
    avatarUrl = _is.ColumnString(
      'avatarUrl',
      this,
    );
    association = _is.ColumnString(
      'association',
      this,
    );
    labels = _is.ColumnSerializable<List<String>>(
      'labels',
      this,
    );
    assignees = _is.ColumnSerializable<List<String>>(
      'assignees',
      this,
    );
    body = _is.ColumnString(
      'body',
      this,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    updatedAt = _is.ColumnDateTime(
      'updatedAt',
      this,
    );
    comments = _is.ColumnInt(
      'comments',
      this,
    );
  }

  late final IssueCopyUpdateTable updateTable;

  late final _is.ColumnString repository;

  late final _is.ColumnInt number;

  late final _is.ColumnString title;

  /// Its author's login and the address of their avatar, and how they
  /// stand in the repository, GitHub's `author_association`.
  late final _is.ColumnString author;

  late final _is.ColumnString avatarUrl;

  late final _is.ColumnString association;

  late final _is.ColumnSerializable<List<String>> labels;

  /// The logins it's assigned to.
  late final _is.ColumnSerializable<List<String>> assignees;

  /// Its opening post, Markdown.
  late final _is.ColumnString body;

  late final _is.ColumnDateTime openedAt;

  /// GitHub's `updated_at`.
  late final _is.ColumnDateTime updatedAt;

  /// GitHub's count of its comments, as it last read it.
  late final _is.ColumnInt comments;

  @override
  List<_is.Column> get columns => [
    id,
    repository,
    number,
    title,
    author,
    avatarUrl,
    association,
    labels,
    assignees,
    body,
    openedAt,
    updatedAt,
    comments,
  ];
}

class IssueCopyInclude extends _is.IncludeObject {
  IssueCopyInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => IssueCopy.t;
}

class IssueCopyIncludeList extends _is.IncludeList {
  IssueCopyIncludeList._({
    _is.WhereExpressionBuilder<IssueCopyTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(IssueCopy.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => IssueCopy.t;
}

class IssueCopyRepository {
  const IssueCopyRepository._();

  /// Returns a list of [IssueCopy]s matching the given query parameters.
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
  Future<List<IssueCopy>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<IssueCopy>(
      where: where?.call(IssueCopy.t),
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [IssueCopy]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `IssueCopy.t`.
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
  _ida.Stream<List<IssueCopy>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<IssueCopy>(
      where: where?.call(IssueCopy.t),
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [IssueCopy] matching the given query parameters.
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
  Future<IssueCopy?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyTable>? where,
    int? offset,
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<IssueCopy>(
      where: where?.call(IssueCopy.t),
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [IssueCopy] by its [id] or null if no such row exists.
  Future<IssueCopy?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<IssueCopy>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [IssueCopy]s in the list and returns the inserted rows.
  ///
  /// The returned [IssueCopy]s will have their `id` fields set.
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
  Future<List<IssueCopy>> insert(
    _is.DatabaseSession session,
    List<IssueCopy> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<IssueCopy>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [IssueCopy] and returns the inserted row.
  ///
  /// The returned [IssueCopy] will have its `id` field set.
  Future<IssueCopy> insertRow(
    _is.DatabaseSession session,
    IssueCopy row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<IssueCopy>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [IssueCopy]s in the list and returns the resulting rows.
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
  /// The returned [IssueCopy]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopy>> upsert(
    _is.DatabaseSession session,
    List<IssueCopy> rows, {
    required _is.ColumnSelections<IssueCopyTable> conflictColumns,
    _is.ColumnSelections<IssueCopyTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueCopyTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<IssueCopy>(
      rows,
      conflictColumns: conflictColumns(IssueCopy.t),
      updateColumns: updateColumns?.call(IssueCopy.t),
      updateWhere: updateWhere?.call(IssueCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [IssueCopy] and returns the resulting row.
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
  /// The returned [IssueCopy] will have its `id` field set.
  Future<IssueCopy?> upsertRow(
    _is.DatabaseSession session,
    IssueCopy row, {
    required _is.ColumnSelections<IssueCopyTable> conflictColumns,
    _is.ColumnSelections<IssueCopyTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueCopyTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<IssueCopy>(
      row,
      conflictColumns: conflictColumns(IssueCopy.t),
      updateColumns: updateColumns?.call(IssueCopy.t),
      updateWhere: updateWhere?.call(IssueCopy.t),
      transaction: transaction,
    );
  }

  /// Updates all [IssueCopy]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopy>> update(
    _is.DatabaseSession session,
    List<IssueCopy> rows, {
    _is.ColumnSelections<IssueCopyTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<IssueCopy>(
      rows,
      columns: columns?.call(IssueCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [IssueCopy]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<IssueCopy> updateRow(
    _is.DatabaseSession session,
    IssueCopy row, {
    _is.ColumnSelections<IssueCopyTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<IssueCopy>(
      row,
      columns: columns?.call(IssueCopy.t),
      transaction: transaction,
    );
  }

  /// Updates a single [IssueCopy] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<IssueCopy?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<IssueCopyUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<IssueCopy>(
      id,
      columnValues: columnValues(IssueCopy.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [IssueCopy]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopy>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<IssueCopyUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<IssueCopyTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<IssueCopy>(
      columnValues: columnValues(IssueCopy.t.updateTable),
      where: where(IssueCopy.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [IssueCopy]s in the list and returns the deleted rows.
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
  Future<List<IssueCopy>> delete(
    _is.DatabaseSession session,
    List<IssueCopy> rows, {
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<IssueCopy>(
      rows,
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [IssueCopy].
  Future<IssueCopy> deleteRow(
    _is.DatabaseSession session,
    IssueCopy row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<IssueCopy>(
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
  Future<List<IssueCopy>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueCopyTable> where,
    _is.OrderByBuilder<IssueCopyTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<IssueCopy>(
      where: where(IssueCopy.t),
      orderBy: orderBy?.call(IssueCopy.t),
      orderByList: orderByList?.call(IssueCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<IssueCopy>(
      where: where?.call(IssueCopy.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [IssueCopy] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueCopyTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<IssueCopy>(
      where: where(IssueCopy.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
