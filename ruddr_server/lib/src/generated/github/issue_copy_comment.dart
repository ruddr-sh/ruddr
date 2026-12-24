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

/// A comment of an issue in the server's copy (S579; [IssueCopy]), by
/// GitHub's id.
abstract class IssueCopyComment
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  IssueCopyComment._({
    this.id,
    required this.repository,
    required this.number,
    required this.commentId,
    required this.author,
    required this.avatarUrl,
    required this.association,
    required this.body,
    required this.at,
    required this.updatedAt,
  });

  factory IssueCopyComment({
    int? id,
    required String repository,
    required int number,
    required int commentId,
    required String author,
    required String avatarUrl,
    required String association,
    required String body,
    required DateTime at,
    required DateTime updatedAt,
  }) = _IssueCopyCommentImpl;

  factory IssueCopyComment.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueCopyComment(
      id: jsonSerialization['id'] as int?,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      commentId: jsonSerialization['commentId'] as int,
      author: jsonSerialization['author'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      association: jsonSerialization['association'] as String,
      body: jsonSerialization['body'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      updatedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
    );
  }

  static final t = IssueCopyCommentTable();

  static const db = IssueCopyCommentRepository._();

  @override
  int? id;

  String repository;

  /// Its issue's number.
  int number;

  int commentId;

  String author;

  String avatarUrl;

  String association;

  String body;

  /// When it was written, and GitHub's `updated_at`.
  DateTime at;

  DateTime updatedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [IssueCopyComment]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueCopyComment copyWith({
    int? id,
    String? repository,
    int? number,
    int? commentId,
    String? author,
    String? avatarUrl,
    String? association,
    String? body,
    DateTime? at,
    DateTime? updatedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueCopyComment',
      if (id != null) 'id': id,
      'repository': repository,
      'number': number,
      'commentId': commentId,
      'author': author,
      'avatarUrl': avatarUrl,
      'association': association,
      'body': body,
      'at': at.toJson(),
      'updatedAt': updatedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static IssueCopyCommentInclude include() {
    return IssueCopyCommentInclude._();
  }

  static IssueCopyCommentIncludeList includeList({
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    IssueCopyCommentInclude? include,
  }) {
    return IssueCopyCommentIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueCopyCommentImpl extends IssueCopyComment {
  _IssueCopyCommentImpl({
    int? id,
    required String repository,
    required int number,
    required int commentId,
    required String author,
    required String avatarUrl,
    required String association,
    required String body,
    required DateTime at,
    required DateTime updatedAt,
  }) : super._(
         id: id,
         repository: repository,
         number: number,
         commentId: commentId,
         author: author,
         avatarUrl: avatarUrl,
         association: association,
         body: body,
         at: at,
         updatedAt: updatedAt,
       );

  /// Returns a shallow copy of this [IssueCopyComment]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueCopyComment copyWith({
    Object? id = _Undefined,
    String? repository,
    int? number,
    int? commentId,
    String? author,
    String? avatarUrl,
    String? association,
    String? body,
    DateTime? at,
    DateTime? updatedAt,
  }) {
    return IssueCopyComment(
      id: id is int? ? id : this.id,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      commentId: commentId ?? this.commentId,
      author: author ?? this.author,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      association: association ?? this.association,
      body: body ?? this.body,
      at: at ?? this.at,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class IssueCopyCommentUpdateTable
    extends _is.UpdateTable<IssueCopyCommentTable> {
  IssueCopyCommentUpdateTable(super.table);

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<int, int> commentId(int value) => _is.ColumnValue(
    table.commentId,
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

  _is.ColumnValue<String, String> body(String value) => _is.ColumnValue(
    table.body,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> updatedAt(DateTime value) =>
      _is.ColumnValue(
        table.updatedAt,
        value,
      );
}

class IssueCopyCommentTable extends _is.Table<int?> {
  IssueCopyCommentTable({super.tableRelation})
    : super(tableName: 'issue_copy_comment') {
    updateTable = IssueCopyCommentUpdateTable(this);
    repository = _is.ColumnString(
      'repository',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    commentId = _is.ColumnInt(
      'commentId',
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
    body = _is.ColumnString(
      'body',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    updatedAt = _is.ColumnDateTime(
      'updatedAt',
      this,
    );
  }

  late final IssueCopyCommentUpdateTable updateTable;

  late final _is.ColumnString repository;

  /// Its issue's number.
  late final _is.ColumnInt number;

  late final _is.ColumnInt commentId;

  late final _is.ColumnString author;

  late final _is.ColumnString avatarUrl;

  late final _is.ColumnString association;

  late final _is.ColumnString body;

  /// When it was written, and GitHub's `updated_at`.
  late final _is.ColumnDateTime at;

  late final _is.ColumnDateTime updatedAt;

  @override
  List<_is.Column> get columns => [
    id,
    repository,
    number,
    commentId,
    author,
    avatarUrl,
    association,
    body,
    at,
    updatedAt,
  ];
}

class IssueCopyCommentInclude extends _is.IncludeObject {
  IssueCopyCommentInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => IssueCopyComment.t;
}

class IssueCopyCommentIncludeList extends _is.IncludeList {
  IssueCopyCommentIncludeList._({
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(IssueCopyComment.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => IssueCopyComment.t;
}

class IssueCopyCommentRepository {
  const IssueCopyCommentRepository._();

  /// Returns a list of [IssueCopyComment]s matching the given query parameters.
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
  Future<List<IssueCopyComment>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<IssueCopyComment>(
      where: where?.call(IssueCopyComment.t),
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [IssueCopyComment]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `IssueCopyComment.t`.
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
  _ida.Stream<List<IssueCopyComment>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<IssueCopyComment>(
      where: where?.call(IssueCopyComment.t),
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [IssueCopyComment] matching the given query parameters.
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
  Future<IssueCopyComment?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? where,
    int? offset,
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<IssueCopyComment>(
      where: where?.call(IssueCopyComment.t),
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [IssueCopyComment] by its [id] or null if no such row exists.
  Future<IssueCopyComment?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<IssueCopyComment>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [IssueCopyComment]s in the list and returns the inserted rows.
  ///
  /// The returned [IssueCopyComment]s will have their `id` fields set.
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
  Future<List<IssueCopyComment>> insert(
    _is.DatabaseSession session,
    List<IssueCopyComment> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<IssueCopyComment>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [IssueCopyComment] and returns the inserted row.
  ///
  /// The returned [IssueCopyComment] will have its `id` field set.
  Future<IssueCopyComment> insertRow(
    _is.DatabaseSession session,
    IssueCopyComment row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<IssueCopyComment>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [IssueCopyComment]s in the list and returns the resulting rows.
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
  /// The returned [IssueCopyComment]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopyComment>> upsert(
    _is.DatabaseSession session,
    List<IssueCopyComment> rows, {
    required _is.ColumnSelections<IssueCopyCommentTable> conflictColumns,
    _is.ColumnSelections<IssueCopyCommentTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<IssueCopyComment>(
      rows,
      conflictColumns: conflictColumns(IssueCopyComment.t),
      updateColumns: updateColumns?.call(IssueCopyComment.t),
      updateWhere: updateWhere?.call(IssueCopyComment.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [IssueCopyComment] and returns the resulting row.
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
  /// The returned [IssueCopyComment] will have its `id` field set.
  Future<IssueCopyComment?> upsertRow(
    _is.DatabaseSession session,
    IssueCopyComment row, {
    required _is.ColumnSelections<IssueCopyCommentTable> conflictColumns,
    _is.ColumnSelections<IssueCopyCommentTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<IssueCopyComment>(
      row,
      conflictColumns: conflictColumns(IssueCopyComment.t),
      updateColumns: updateColumns?.call(IssueCopyComment.t),
      updateWhere: updateWhere?.call(IssueCopyComment.t),
      transaction: transaction,
    );
  }

  /// Updates all [IssueCopyComment]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopyComment>> update(
    _is.DatabaseSession session,
    List<IssueCopyComment> rows, {
    _is.ColumnSelections<IssueCopyCommentTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<IssueCopyComment>(
      rows,
      columns: columns?.call(IssueCopyComment.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [IssueCopyComment]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<IssueCopyComment> updateRow(
    _is.DatabaseSession session,
    IssueCopyComment row, {
    _is.ColumnSelections<IssueCopyCommentTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<IssueCopyComment>(
      row,
      columns: columns?.call(IssueCopyComment.t),
      transaction: transaction,
    );
  }

  /// Updates a single [IssueCopyComment] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<IssueCopyComment?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<IssueCopyCommentUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<IssueCopyComment>(
      id,
      columnValues: columnValues(IssueCopyComment.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [IssueCopyComment]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueCopyComment>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<IssueCopyCommentUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<IssueCopyCommentTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<IssueCopyComment>(
      columnValues: columnValues(IssueCopyComment.t.updateTable),
      where: where(IssueCopyComment.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [IssueCopyComment]s in the list and returns the deleted rows.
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
  Future<List<IssueCopyComment>> delete(
    _is.DatabaseSession session,
    List<IssueCopyComment> rows, {
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<IssueCopyComment>(
      rows,
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [IssueCopyComment].
  Future<IssueCopyComment> deleteRow(
    _is.DatabaseSession session,
    IssueCopyComment row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<IssueCopyComment>(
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
  Future<List<IssueCopyComment>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueCopyCommentTable> where,
    _is.OrderByBuilder<IssueCopyCommentTable>? orderBy,
    _is.OrderByListBuilder<IssueCopyCommentTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<IssueCopyComment>(
      where: where(IssueCopyComment.t),
      orderBy: orderBy?.call(IssueCopyComment.t),
      orderByList: orderByList?.call(IssueCopyComment.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueCopyCommentTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<IssueCopyComment>(
      where: where?.call(IssueCopyComment.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [IssueCopyComment] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueCopyCommentTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<IssueCopyComment>(
      where: where(IssueCopyComment.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
