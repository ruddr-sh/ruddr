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

/// The commits a note's lines are on in a review, as it last read them
/// (S224; review.md, Code first), beside its marks ([ReviewMark]): by
/// blame of those lines alone, once, so the list's first moment knows
/// which commits' rows a note waiting on you puts in Waiting on you, its
/// lines never blamed before the list. Read again once what they were
/// read for moves, as its folder's base or head.
abstract class ReviewNoteCommits
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ReviewNoteCommits._({
    this.id,
    required this.pageId,
    required this.lines,
    required this.commits,
  });

  factory ReviewNoteCommits({
    int? id,
    required int pageId,
    required String lines,
    required List<String> commits,
  }) = _ReviewNoteCommitsImpl;

  factory ReviewNoteCommits.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewNoteCommits(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      lines: jsonSerialization['lines'] as String,
      commits: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['commits'],
      ),
    );
  }

  static final t = ReviewNoteCommitsTable();

  static const db = ReviewNoteCommitsRepository._();

  @override
  int? id;

  /// The review's page's row.
  int pageId;

  /// What they were read for: the note's folder, the ends they were read
  /// over, its file and its lines, as `<folder>:<from>..<to>:<path>:<first>-<last>`.
  String lines;

  /// Its commits, by their shas, the oldest first.
  List<String> commits;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ReviewNoteCommits]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewNoteCommits copyWith({
    int? id,
    int? pageId,
    String? lines,
    List<String>? commits,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewNoteCommits',
      if (id != null) 'id': id,
      'pageId': pageId,
      'lines': lines,
      'commits': commits.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewNoteCommitsInclude include() {
    return ReviewNoteCommitsInclude._();
  }

  static ReviewNoteCommitsIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    ReviewNoteCommitsInclude? include,
  }) {
    return ReviewNoteCommitsIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewNoteCommitsImpl extends ReviewNoteCommits {
  _ReviewNoteCommitsImpl({
    int? id,
    required int pageId,
    required String lines,
    required List<String> commits,
  }) : super._(
         id: id,
         pageId: pageId,
         lines: lines,
         commits: commits,
       );

  /// Returns a shallow copy of this [ReviewNoteCommits]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewNoteCommits copyWith({
    Object? id = _Undefined,
    int? pageId,
    String? lines,
    List<String>? commits,
  }) {
    return ReviewNoteCommits(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      lines: lines ?? this.lines,
      commits: commits ?? this.commits.map((e0) => e0).toList(),
    );
  }
}

class ReviewNoteCommitsUpdateTable
    extends _is.UpdateTable<ReviewNoteCommitsTable> {
  ReviewNoteCommitsUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<String, String> lines(String value) => _is.ColumnValue(
    table.lines,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> commits(List<String> value) =>
      _is.ColumnValue(
        table.commits,
        value,
      );
}

class ReviewNoteCommitsTable extends _is.Table<int?> {
  ReviewNoteCommitsTable({super.tableRelation})
    : super(tableName: 'review_note_commits') {
    updateTable = ReviewNoteCommitsUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    lines = _is.ColumnString(
      'lines',
      this,
    );
    commits = _is.ColumnSerializable<List<String>>(
      'commits',
      this,
    );
  }

  late final ReviewNoteCommitsUpdateTable updateTable;

  /// The review's page's row.
  late final _is.ColumnInt pageId;

  /// What they were read for: the note's folder, the ends they were read
  /// over, its file and its lines, as `<folder>:<from>..<to>:<path>:<first>-<last>`.
  late final _is.ColumnString lines;

  /// Its commits, by their shas, the oldest first.
  late final _is.ColumnSerializable<List<String>> commits;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    lines,
    commits,
  ];
}

class ReviewNoteCommitsInclude extends _is.IncludeObject {
  ReviewNoteCommitsInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ReviewNoteCommits.t;
}

class ReviewNoteCommitsIncludeList extends _is.IncludeList {
  ReviewNoteCommitsIncludeList._({
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ReviewNoteCommits.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ReviewNoteCommits.t;
}

class ReviewNoteCommitsRepository {
  const ReviewNoteCommitsRepository._();

  /// Returns a list of [ReviewNoteCommits]s matching the given query parameters.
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
  Future<List<ReviewNoteCommits>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ReviewNoteCommits>(
      where: where?.call(ReviewNoteCommits.t),
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ReviewNoteCommits]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ReviewNoteCommits.t`.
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
  _ida.Stream<List<ReviewNoteCommits>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ReviewNoteCommits>(
      where: where?.call(ReviewNoteCommits.t),
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ReviewNoteCommits] matching the given query parameters.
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
  Future<ReviewNoteCommits?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ReviewNoteCommits>(
      where: where?.call(ReviewNoteCommits.t),
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ReviewNoteCommits] by its [id] or null if no such row exists.
  Future<ReviewNoteCommits?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ReviewNoteCommits>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ReviewNoteCommits]s in the list and returns the inserted rows.
  ///
  /// The returned [ReviewNoteCommits]s will have their `id` fields set.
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
  Future<List<ReviewNoteCommits>> insert(
    _is.DatabaseSession session,
    List<ReviewNoteCommits> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ReviewNoteCommits>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ReviewNoteCommits] and returns the inserted row.
  ///
  /// The returned [ReviewNoteCommits] will have its `id` field set.
  Future<ReviewNoteCommits> insertRow(
    _is.DatabaseSession session,
    ReviewNoteCommits row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ReviewNoteCommits>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ReviewNoteCommits]s in the list and returns the resulting rows.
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
  /// The returned [ReviewNoteCommits]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewNoteCommits>> upsert(
    _is.DatabaseSession session,
    List<ReviewNoteCommits> rows, {
    required _is.ColumnSelections<ReviewNoteCommitsTable> conflictColumns,
    _is.ColumnSelections<ReviewNoteCommitsTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ReviewNoteCommits>(
      rows,
      conflictColumns: conflictColumns(ReviewNoteCommits.t),
      updateColumns: updateColumns?.call(ReviewNoteCommits.t),
      updateWhere: updateWhere?.call(ReviewNoteCommits.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ReviewNoteCommits] and returns the resulting row.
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
  /// The returned [ReviewNoteCommits] will have its `id` field set.
  Future<ReviewNoteCommits?> upsertRow(
    _is.DatabaseSession session,
    ReviewNoteCommits row, {
    required _is.ColumnSelections<ReviewNoteCommitsTable> conflictColumns,
    _is.ColumnSelections<ReviewNoteCommitsTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ReviewNoteCommits>(
      row,
      conflictColumns: conflictColumns(ReviewNoteCommits.t),
      updateColumns: updateColumns?.call(ReviewNoteCommits.t),
      updateWhere: updateWhere?.call(ReviewNoteCommits.t),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewNoteCommits]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewNoteCommits>> update(
    _is.DatabaseSession session,
    List<ReviewNoteCommits> rows, {
    _is.ColumnSelections<ReviewNoteCommitsTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ReviewNoteCommits>(
      rows,
      columns: columns?.call(ReviewNoteCommits.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ReviewNoteCommits]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ReviewNoteCommits> updateRow(
    _is.DatabaseSession session,
    ReviewNoteCommits row, {
    _is.ColumnSelections<ReviewNoteCommitsTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ReviewNoteCommits>(
      row,
      columns: columns?.call(ReviewNoteCommits.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ReviewNoteCommits] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ReviewNoteCommits?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewNoteCommitsUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ReviewNoteCommits>(
      id,
      columnValues: columnValues(ReviewNoteCommits.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewNoteCommits]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewNoteCommits>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewNoteCommitsUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<ReviewNoteCommitsTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ReviewNoteCommits>(
      columnValues: columnValues(ReviewNoteCommits.t.updateTable),
      where: where(ReviewNoteCommits.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ReviewNoteCommits]s in the list and returns the deleted rows.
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
  Future<List<ReviewNoteCommits>> delete(
    _is.DatabaseSession session,
    List<ReviewNoteCommits> rows, {
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ReviewNoteCommits>(
      rows,
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ReviewNoteCommits].
  Future<ReviewNoteCommits> deleteRow(
    _is.DatabaseSession session,
    ReviewNoteCommits row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ReviewNoteCommits>(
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
  Future<List<ReviewNoteCommits>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewNoteCommitsTable> where,
    _is.OrderByBuilder<ReviewNoteCommitsTable>? orderBy,
    _is.OrderByListBuilder<ReviewNoteCommitsTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ReviewNoteCommits>(
      where: where(ReviewNoteCommits.t),
      orderBy: orderBy?.call(ReviewNoteCommits.t),
      orderByList: orderByList?.call(ReviewNoteCommits.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewNoteCommitsTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ReviewNoteCommits>(
      where: where?.call(ReviewNoteCommits.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ReviewNoteCommits] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewNoteCommitsTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ReviewNoteCommits>(
      where: where(ReviewNoteCommits.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
