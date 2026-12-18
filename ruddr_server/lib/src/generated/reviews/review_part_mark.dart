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

/// A part of a change you marked reviewed through a test call's mark
/// (S518; review.md, *Tests as sentences*): the rows of a change that
/// runs across calls that one of them owns, kept by the change's id and
/// those rows' indexes in its lines, so a head that didn't touch it keeps
/// it as it keeps [ReviewMark]. Once each part of a change is marked, the
/// change is, and taking its mark back takes its parts too.
abstract class ReviewPartMark
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ReviewPartMark._({
    this.id,
    required this.pageId,
    required this.change,
    required this.rows,
  });

  factory ReviewPartMark({
    int? id,
    required int pageId,
    required String change,
    required String rows,
  }) = _ReviewPartMarkImpl;

  factory ReviewPartMark.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPartMark(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      change: jsonSerialization['change'] as String,
      rows: jsonSerialization['rows'] as String,
    );
  }

  static final t = ReviewPartMarkTable();

  static const db = ReviewPartMarkRepository._();

  @override
  int? id;

  /// The review's page's row.
  int pageId;

  /// The change's id ([ReviewChange.id]).
  String change;

  /// The rows of its lines the part holds, as `3-5,9`.
  String rows;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ReviewPartMark]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewPartMark copyWith({
    int? id,
    int? pageId,
    String? change,
    String? rows,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPartMark',
      if (id != null) 'id': id,
      'pageId': pageId,
      'change': change,
      'rows': rows,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewPartMarkInclude include() {
    return ReviewPartMarkInclude._();
  }

  static ReviewPartMarkIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    ReviewPartMarkInclude? include,
  }) {
    return ReviewPartMarkIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPartMarkImpl extends ReviewPartMark {
  _ReviewPartMarkImpl({
    int? id,
    required int pageId,
    required String change,
    required String rows,
  }) : super._(
         id: id,
         pageId: pageId,
         change: change,
         rows: rows,
       );

  /// Returns a shallow copy of this [ReviewPartMark]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewPartMark copyWith({
    Object? id = _Undefined,
    int? pageId,
    String? change,
    String? rows,
  }) {
    return ReviewPartMark(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      change: change ?? this.change,
      rows: rows ?? this.rows,
    );
  }
}

class ReviewPartMarkUpdateTable extends _is.UpdateTable<ReviewPartMarkTable> {
  ReviewPartMarkUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<String, String> change(String value) => _is.ColumnValue(
    table.change,
    value,
  );

  _is.ColumnValue<String, String> rows(String value) => _is.ColumnValue(
    table.rows,
    value,
  );
}

class ReviewPartMarkTable extends _is.Table<int?> {
  ReviewPartMarkTable({super.tableRelation})
    : super(tableName: 'review_part_mark') {
    updateTable = ReviewPartMarkUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    change = _is.ColumnString(
      'change',
      this,
    );
    rows = _is.ColumnString(
      'rows',
      this,
    );
  }

  late final ReviewPartMarkUpdateTable updateTable;

  /// The review's page's row.
  late final _is.ColumnInt pageId;

  /// The change's id ([ReviewChange.id]).
  late final _is.ColumnString change;

  /// The rows of its lines the part holds, as `3-5,9`.
  late final _is.ColumnString rows;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    change,
    rows,
  ];
}

class ReviewPartMarkInclude extends _is.IncludeObject {
  ReviewPartMarkInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ReviewPartMark.t;
}

class ReviewPartMarkIncludeList extends _is.IncludeList {
  ReviewPartMarkIncludeList._({
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ReviewPartMark.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ReviewPartMark.t;
}

class ReviewPartMarkRepository {
  const ReviewPartMarkRepository._();

  /// Returns a list of [ReviewPartMark]s matching the given query parameters.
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
  Future<List<ReviewPartMark>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ReviewPartMark>(
      where: where?.call(ReviewPartMark.t),
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ReviewPartMark]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ReviewPartMark.t`.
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
  _ida.Stream<List<ReviewPartMark>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ReviewPartMark>(
      where: where?.call(ReviewPartMark.t),
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ReviewPartMark] matching the given query parameters.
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
  Future<ReviewPartMark?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ReviewPartMark>(
      where: where?.call(ReviewPartMark.t),
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ReviewPartMark] by its [id] or null if no such row exists.
  Future<ReviewPartMark?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ReviewPartMark>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ReviewPartMark]s in the list and returns the inserted rows.
  ///
  /// The returned [ReviewPartMark]s will have their `id` fields set.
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
  Future<List<ReviewPartMark>> insert(
    _is.DatabaseSession session,
    List<ReviewPartMark> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ReviewPartMark>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ReviewPartMark] and returns the inserted row.
  ///
  /// The returned [ReviewPartMark] will have its `id` field set.
  Future<ReviewPartMark> insertRow(
    _is.DatabaseSession session,
    ReviewPartMark row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ReviewPartMark>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ReviewPartMark]s in the list and returns the resulting rows.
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
  /// The returned [ReviewPartMark]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewPartMark>> upsert(
    _is.DatabaseSession session,
    List<ReviewPartMark> rows, {
    required _is.ColumnSelections<ReviewPartMarkTable> conflictColumns,
    _is.ColumnSelections<ReviewPartMarkTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ReviewPartMark>(
      rows,
      conflictColumns: conflictColumns(ReviewPartMark.t),
      updateColumns: updateColumns?.call(ReviewPartMark.t),
      updateWhere: updateWhere?.call(ReviewPartMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ReviewPartMark] and returns the resulting row.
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
  /// The returned [ReviewPartMark] will have its `id` field set.
  Future<ReviewPartMark?> upsertRow(
    _is.DatabaseSession session,
    ReviewPartMark row, {
    required _is.ColumnSelections<ReviewPartMarkTable> conflictColumns,
    _is.ColumnSelections<ReviewPartMarkTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ReviewPartMark>(
      row,
      conflictColumns: conflictColumns(ReviewPartMark.t),
      updateColumns: updateColumns?.call(ReviewPartMark.t),
      updateWhere: updateWhere?.call(ReviewPartMark.t),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewPartMark]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewPartMark>> update(
    _is.DatabaseSession session,
    List<ReviewPartMark> rows, {
    _is.ColumnSelections<ReviewPartMarkTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ReviewPartMark>(
      rows,
      columns: columns?.call(ReviewPartMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ReviewPartMark]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ReviewPartMark> updateRow(
    _is.DatabaseSession session,
    ReviewPartMark row, {
    _is.ColumnSelections<ReviewPartMarkTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ReviewPartMark>(
      row,
      columns: columns?.call(ReviewPartMark.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ReviewPartMark] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ReviewPartMark?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewPartMarkUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ReviewPartMark>(
      id,
      columnValues: columnValues(ReviewPartMark.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewPartMark]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewPartMark>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewPartMarkUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewPartMarkTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ReviewPartMark>(
      columnValues: columnValues(ReviewPartMark.t.updateTable),
      where: where(ReviewPartMark.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ReviewPartMark]s in the list and returns the deleted rows.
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
  Future<List<ReviewPartMark>> delete(
    _is.DatabaseSession session,
    List<ReviewPartMark> rows, {
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ReviewPartMark>(
      rows,
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ReviewPartMark].
  Future<ReviewPartMark> deleteRow(
    _is.DatabaseSession session,
    ReviewPartMark row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ReviewPartMark>(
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
  Future<List<ReviewPartMark>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewPartMarkTable> where,
    _is.OrderByBuilder<ReviewPartMarkTable>? orderBy,
    _is.OrderByListBuilder<ReviewPartMarkTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ReviewPartMark>(
      where: where(ReviewPartMark.t),
      orderBy: orderBy?.call(ReviewPartMark.t),
      orderByList: orderByList?.call(ReviewPartMark.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPartMarkTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ReviewPartMark>(
      where: where?.call(ReviewPartMark.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ReviewPartMark] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewPartMarkTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ReviewPartMark>(
      where: where(ReviewPartMark.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
