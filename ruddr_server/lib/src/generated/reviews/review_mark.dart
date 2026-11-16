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

/// A change you marked reviewed in a review (S115; review.md, Built in
/// Ruddr): kept by its file and its content ([ReviewChange.id]), so a new
/// head keeps marked each change it didn't touch, and the changes it
/// touched come back to review.
abstract class ReviewMark
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ReviewMark._({
    this.id,
    required this.pageId,
    required this.path,
    required this.change,
    required this.markedAt,
  });

  factory ReviewMark({
    int? id,
    required int pageId,
    required String path,
    required String change,
    required DateTime markedAt,
  }) = _ReviewMarkImpl;

  factory ReviewMark.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewMark(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      path: jsonSerialization['path'] as String,
      change: jsonSerialization['change'] as String,
      markedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['markedAt'],
      ),
    );
  }

  static final t = ReviewMarkTable();

  static const db = ReviewMarkRepository._();

  @override
  int? id;

  /// The review's page's row.
  int pageId;

  /// The change's file, as the review's head names it.
  String path;

  /// The change's id: its file and content's.
  String change;

  /// When you marked it, in UTC.
  DateTime markedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ReviewMark]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewMark copyWith({
    int? id,
    int? pageId,
    String? path,
    String? change,
    DateTime? markedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewMark',
      if (id != null) 'id': id,
      'pageId': pageId,
      'path': path,
      'change': change,
      'markedAt': markedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewMarkInclude include() {
    return ReviewMarkInclude._();
  }

  static ReviewMarkIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewMarkTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    ReviewMarkInclude? include,
  }) {
    return ReviewMarkIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewMarkImpl extends ReviewMark {
  _ReviewMarkImpl({
    int? id,
    required int pageId,
    required String path,
    required String change,
    required DateTime markedAt,
  }) : super._(
         id: id,
         pageId: pageId,
         path: path,
         change: change,
         markedAt: markedAt,
       );

  /// Returns a shallow copy of this [ReviewMark]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewMark copyWith({
    Object? id = _Undefined,
    int? pageId,
    String? path,
    String? change,
    DateTime? markedAt,
  }) {
    return ReviewMark(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      path: path ?? this.path,
      change: change ?? this.change,
      markedAt: markedAt ?? this.markedAt,
    );
  }
}

class ReviewMarkUpdateTable extends _is.UpdateTable<ReviewMarkTable> {
  ReviewMarkUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<String, String> path(String value) => _is.ColumnValue(
    table.path,
    value,
  );

  _is.ColumnValue<String, String> change(String value) => _is.ColumnValue(
    table.change,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> markedAt(DateTime value) =>
      _is.ColumnValue(
        table.markedAt,
        value,
      );
}

class ReviewMarkTable extends _is.Table<int?> {
  ReviewMarkTable({super.tableRelation}) : super(tableName: 'review_mark') {
    updateTable = ReviewMarkUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    path = _is.ColumnString(
      'path',
      this,
    );
    change = _is.ColumnString(
      'change',
      this,
    );
    markedAt = _is.ColumnDateTime(
      'markedAt',
      this,
    );
  }

  late final ReviewMarkUpdateTable updateTable;

  /// The review's page's row.
  late final _is.ColumnInt pageId;

  /// The change's file, as the review's head names it.
  late final _is.ColumnString path;

  /// The change's id: its file and content's.
  late final _is.ColumnString change;

  /// When you marked it, in UTC.
  late final _is.ColumnDateTime markedAt;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    path,
    change,
    markedAt,
  ];
}

class ReviewMarkInclude extends _is.IncludeObject {
  ReviewMarkInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ReviewMark.t;
}

class ReviewMarkIncludeList extends _is.IncludeList {
  ReviewMarkIncludeList._({
    _is.WhereExpressionBuilder<ReviewMarkTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ReviewMark.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ReviewMark.t;
}

class ReviewMarkRepository {
  const ReviewMarkRepository._();

  /// Returns a list of [ReviewMark]s matching the given query parameters.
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
  Future<List<ReviewMark>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewMarkTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ReviewMark>(
      where: where?.call(ReviewMark.t),
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ReviewMark]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ReviewMark.t`.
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
  _ida.Stream<List<ReviewMark>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewMarkTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ReviewMark>(
      where: where?.call(ReviewMark.t),
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ReviewMark] matching the given query parameters.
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
  Future<ReviewMark?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewMarkTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ReviewMark>(
      where: where?.call(ReviewMark.t),
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ReviewMark] by its [id] or null if no such row exists.
  Future<ReviewMark?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ReviewMark>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ReviewMark]s in the list and returns the inserted rows.
  ///
  /// The returned [ReviewMark]s will have their `id` fields set.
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
  Future<List<ReviewMark>> insert(
    _is.DatabaseSession session,
    List<ReviewMark> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ReviewMark>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ReviewMark] and returns the inserted row.
  ///
  /// The returned [ReviewMark] will have its `id` field set.
  Future<ReviewMark> insertRow(
    _is.DatabaseSession session,
    ReviewMark row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ReviewMark>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ReviewMark]s in the list and returns the resulting rows.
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
  /// The returned [ReviewMark]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewMark>> upsert(
    _is.DatabaseSession session,
    List<ReviewMark> rows, {
    required _is.ColumnSelections<ReviewMarkTable> conflictColumns,
    _is.ColumnSelections<ReviewMarkTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewMarkTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ReviewMark>(
      rows,
      conflictColumns: conflictColumns(ReviewMark.t),
      updateColumns: updateColumns?.call(ReviewMark.t),
      updateWhere: updateWhere?.call(ReviewMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ReviewMark] and returns the resulting row.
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
  /// The returned [ReviewMark] will have its `id` field set.
  Future<ReviewMark?> upsertRow(
    _is.DatabaseSession session,
    ReviewMark row, {
    required _is.ColumnSelections<ReviewMarkTable> conflictColumns,
    _is.ColumnSelections<ReviewMarkTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewMarkTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ReviewMark>(
      row,
      conflictColumns: conflictColumns(ReviewMark.t),
      updateColumns: updateColumns?.call(ReviewMark.t),
      updateWhere: updateWhere?.call(ReviewMark.t),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewMark]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewMark>> update(
    _is.DatabaseSession session,
    List<ReviewMark> rows, {
    _is.ColumnSelections<ReviewMarkTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ReviewMark>(
      rows,
      columns: columns?.call(ReviewMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ReviewMark]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ReviewMark> updateRow(
    _is.DatabaseSession session,
    ReviewMark row, {
    _is.ColumnSelections<ReviewMarkTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ReviewMark>(
      row,
      columns: columns?.call(ReviewMark.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ReviewMark] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ReviewMark?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewMarkUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ReviewMark>(
      id,
      columnValues: columnValues(ReviewMark.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewMark]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewMark>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewMarkUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewMarkTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ReviewMark>(
      columnValues: columnValues(ReviewMark.t.updateTable),
      where: where(ReviewMark.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ReviewMark]s in the list and returns the deleted rows.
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
  Future<List<ReviewMark>> delete(
    _is.DatabaseSession session,
    List<ReviewMark> rows, {
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ReviewMark>(
      rows,
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ReviewMark].
  Future<ReviewMark> deleteRow(
    _is.DatabaseSession session,
    ReviewMark row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ReviewMark>(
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
  Future<List<ReviewMark>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewMarkTable> where,
    _is.OrderByBuilder<ReviewMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewMarkTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ReviewMark>(
      where: where(ReviewMark.t),
      orderBy: orderBy?.call(ReviewMark.t),
      orderByList: orderByList?.call(ReviewMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewMarkTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ReviewMark>(
      where: where?.call(ReviewMark.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ReviewMark] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewMarkTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ReviewMark>(
      where: where(ReviewMark.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
