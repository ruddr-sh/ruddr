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

/// A unit of a team's review (S131; review.md, Round 3): the round of its
/// patch the review reads, as commits in the server's store over its base
/// (ReviewGit.patched), and its worktree, with the patch applied, where its
/// code is read.
abstract class ReviewUnit
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ReviewUnit._({
    this.id,
    required this.pageId,
    required this.unit,
    required this.round,
    required this.base,
    required this.head,
    required this.worktree,
    this.seenHead,
    this.seenAt,
    this.patchSha,
  });

  factory ReviewUnit({
    int? id,
    required int pageId,
    required String unit,
    required int round,
    required String base,
    required String head,
    required String worktree,
    String? seenHead,
    DateTime? seenAt,
    String? patchSha,
  }) = _ReviewUnitImpl;

  factory ReviewUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewUnit(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      unit: jsonSerialization['unit'] as String,
      round: jsonSerialization['round'] as int,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      worktree: jsonSerialization['worktree'] as String,
      seenHead: jsonSerialization['seenHead'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      patchSha: jsonSerialization['patchSha'] as String?,
    );
  }

  static final t = ReviewUnitTable();

  static const db = ReviewUnitRepository._();

  @override
  int? id;

  int pageId;

  /// The unit's name, as `S131`: its files' paths start with it.
  String unit;

  /// The round whose patch it reads.
  int round;

  /// Its coordinator's HEAD as that round was first read, with the
  /// patches of the units it's built over applied; and that with its own.
  String base;

  String head;

  /// Its worktree under the repository's `.ruddr/`, at its head's files.
  String worktree;

  /// The head you last looked at (Seen).
  String? seenHead;

  /// When you last looked at it (S459): the time of the Seen that moved
  /// [seenHead], a whole one or one its scope asked; null before S459,
  /// where the review's [Review.seenAt] stands for it.
  DateTime? seenAt;

  /// The sha256 of the patch its round was read as (S513;
  /// TeamUnit.patchSha): a pass with its reviewer's tests changes it, and
  /// the round is read again. Null for one read before S513, which stands.
  String? patchSha;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ReviewUnit]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewUnit copyWith({
    int? id,
    int? pageId,
    String? unit,
    int? round,
    String? base,
    String? head,
    String? worktree,
    String? seenHead,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    String? patchSha,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewUnit',
      if (id != null) 'id': id,
      'pageId': pageId,
      'unit': unit,
      'round': round,
      'base': base,
      'head': head,
      'worktree': worktree,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (patchSha != null) 'patchSha': patchSha,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewUnitInclude include() {
    return ReviewUnitInclude._();
  }

  static ReviewUnitIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewUnitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    ReviewUnitInclude? include,
  }) {
    return ReviewUnitIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewUnitImpl extends ReviewUnit {
  _ReviewUnitImpl({
    int? id,
    required int pageId,
    required String unit,
    required int round,
    required String base,
    required String head,
    required String worktree,
    String? seenHead,
    DateTime? seenAt,
    String? patchSha,
  }) : super._(
         id: id,
         pageId: pageId,
         unit: unit,
         round: round,
         base: base,
         head: head,
         worktree: worktree,
         seenHead: seenHead,
         seenAt: seenAt,
         patchSha: patchSha,
       );

  /// Returns a shallow copy of this [ReviewUnit]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewUnit copyWith({
    Object? id = _Undefined,
    int? pageId,
    String? unit,
    int? round,
    String? base,
    String? head,
    String? worktree,
    Object? seenHead = _Undefined,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    Object? patchSha = _Undefined,
  }) {
    return ReviewUnit(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      unit: unit ?? this.unit,
      round: round ?? this.round,
      base: base ?? this.base,
      head: head ?? this.head,
      worktree: worktree ?? this.worktree,
      seenHead: seenHead is String? ? seenHead : this.seenHead,
      seenAt: seenAt is _is.UndefinedSentinel ? this.seenAt : seenAt,
      patchSha: patchSha is String? ? patchSha : this.patchSha,
    );
  }
}

class ReviewUnitUpdateTable extends _is.UpdateTable<ReviewUnitTable> {
  ReviewUnitUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<String, String> unit(String value) => _is.ColumnValue(
    table.unit,
    value,
  );

  _is.ColumnValue<int, int> round(int value) => _is.ColumnValue(
    table.round,
    value,
  );

  _is.ColumnValue<String, String> base(String value) => _is.ColumnValue(
    table.base,
    value,
  );

  _is.ColumnValue<String, String> head(String value) => _is.ColumnValue(
    table.head,
    value,
  );

  _is.ColumnValue<String, String> worktree(String value) => _is.ColumnValue(
    table.worktree,
    value,
  );

  _is.ColumnValue<String, String> seenHead(String? value) => _is.ColumnValue(
    table.seenHead,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> seenAt(DateTime? value) =>
      _is.ColumnValue(
        table.seenAt,
        value,
      );

  _is.ColumnValue<String, String> patchSha(String? value) => _is.ColumnValue(
    table.patchSha,
    value,
  );
}

class ReviewUnitTable extends _is.Table<int?> {
  ReviewUnitTable({super.tableRelation}) : super(tableName: 'review_unit') {
    updateTable = ReviewUnitUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    unit = _is.ColumnString(
      'unit',
      this,
    );
    round = _is.ColumnInt(
      'round',
      this,
    );
    base = _is.ColumnString(
      'base',
      this,
    );
    head = _is.ColumnString(
      'head',
      this,
    );
    worktree = _is.ColumnString(
      'worktree',
      this,
    );
    seenHead = _is.ColumnString(
      'seenHead',
      this,
    );
    seenAt = _is.ColumnDateTime(
      'seenAt',
      this,
    );
    patchSha = _is.ColumnString(
      'patchSha',
      this,
    );
  }

  late final ReviewUnitUpdateTable updateTable;

  late final _is.ColumnInt pageId;

  /// The unit's name, as `S131`: its files' paths start with it.
  late final _is.ColumnString unit;

  /// The round whose patch it reads.
  late final _is.ColumnInt round;

  /// Its coordinator's HEAD as that round was first read, with the
  /// patches of the units it's built over applied; and that with its own.
  late final _is.ColumnString base;

  late final _is.ColumnString head;

  /// Its worktree under the repository's `.ruddr/`, at its head's files.
  late final _is.ColumnString worktree;

  /// The head you last looked at (Seen).
  late final _is.ColumnString seenHead;

  /// When you last looked at it (S459): the time of the Seen that moved
  /// [seenHead], a whole one or one its scope asked; null before S459,
  /// where the review's [Review.seenAt] stands for it.
  late final _is.ColumnDateTime seenAt;

  /// The sha256 of the patch its round was read as (S513;
  /// TeamUnit.patchSha): a pass with its reviewer's tests changes it, and
  /// the round is read again. Null for one read before S513, which stands.
  late final _is.ColumnString patchSha;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    unit,
    round,
    base,
    head,
    worktree,
    seenHead,
    seenAt,
    patchSha,
  ];
}

class ReviewUnitInclude extends _is.IncludeObject {
  ReviewUnitInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ReviewUnit.t;
}

class ReviewUnitIncludeList extends _is.IncludeList {
  ReviewUnitIncludeList._({
    _is.WhereExpressionBuilder<ReviewUnitTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ReviewUnit.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ReviewUnit.t;
}

class ReviewUnitRepository {
  const ReviewUnitRepository._();

  /// Returns a list of [ReviewUnit]s matching the given query parameters.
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
  Future<List<ReviewUnit>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewUnitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ReviewUnit>(
      where: where?.call(ReviewUnit.t),
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ReviewUnit]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ReviewUnit.t`.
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
  _ida.Stream<List<ReviewUnit>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewUnitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ReviewUnit>(
      where: where?.call(ReviewUnit.t),
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ReviewUnit] matching the given query parameters.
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
  Future<ReviewUnit?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewUnitTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ReviewUnit>(
      where: where?.call(ReviewUnit.t),
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ReviewUnit] by its [id] or null if no such row exists.
  Future<ReviewUnit?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ReviewUnit>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ReviewUnit]s in the list and returns the inserted rows.
  ///
  /// The returned [ReviewUnit]s will have their `id` fields set.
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
  Future<List<ReviewUnit>> insert(
    _is.DatabaseSession session,
    List<ReviewUnit> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ReviewUnit>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ReviewUnit] and returns the inserted row.
  ///
  /// The returned [ReviewUnit] will have its `id` field set.
  Future<ReviewUnit> insertRow(
    _is.DatabaseSession session,
    ReviewUnit row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ReviewUnit>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ReviewUnit]s in the list and returns the resulting rows.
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
  /// The returned [ReviewUnit]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewUnit>> upsert(
    _is.DatabaseSession session,
    List<ReviewUnit> rows, {
    required _is.ColumnSelections<ReviewUnitTable> conflictColumns,
    _is.ColumnSelections<ReviewUnitTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewUnitTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ReviewUnit>(
      rows,
      conflictColumns: conflictColumns(ReviewUnit.t),
      updateColumns: updateColumns?.call(ReviewUnit.t),
      updateWhere: updateWhere?.call(ReviewUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ReviewUnit] and returns the resulting row.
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
  /// The returned [ReviewUnit] will have its `id` field set.
  Future<ReviewUnit?> upsertRow(
    _is.DatabaseSession session,
    ReviewUnit row, {
    required _is.ColumnSelections<ReviewUnitTable> conflictColumns,
    _is.ColumnSelections<ReviewUnitTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewUnitTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ReviewUnit>(
      row,
      conflictColumns: conflictColumns(ReviewUnit.t),
      updateColumns: updateColumns?.call(ReviewUnit.t),
      updateWhere: updateWhere?.call(ReviewUnit.t),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewUnit]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewUnit>> update(
    _is.DatabaseSession session,
    List<ReviewUnit> rows, {
    _is.ColumnSelections<ReviewUnitTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ReviewUnit>(
      rows,
      columns: columns?.call(ReviewUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ReviewUnit]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ReviewUnit> updateRow(
    _is.DatabaseSession session,
    ReviewUnit row, {
    _is.ColumnSelections<ReviewUnitTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ReviewUnit>(
      row,
      columns: columns?.call(ReviewUnit.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ReviewUnit] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ReviewUnit?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewUnitUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ReviewUnit>(
      id,
      columnValues: columnValues(ReviewUnit.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewUnit]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewUnit>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewUnitUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewUnitTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ReviewUnit>(
      columnValues: columnValues(ReviewUnit.t.updateTable),
      where: where(ReviewUnit.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ReviewUnit]s in the list and returns the deleted rows.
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
  Future<List<ReviewUnit>> delete(
    _is.DatabaseSession session,
    List<ReviewUnit> rows, {
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ReviewUnit>(
      rows,
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ReviewUnit].
  Future<ReviewUnit> deleteRow(
    _is.DatabaseSession session,
    ReviewUnit row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ReviewUnit>(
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
  Future<List<ReviewUnit>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewUnitTable> where,
    _is.OrderByBuilder<ReviewUnitTable>? orderBy,
    _is.OrderByListBuilder<ReviewUnitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ReviewUnit>(
      where: where(ReviewUnit.t),
      orderBy: orderBy?.call(ReviewUnit.t),
      orderByList: orderByList?.call(ReviewUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewUnitTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ReviewUnit>(
      where: where?.call(ReviewUnit.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ReviewUnit] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewUnitTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ReviewUnit>(
      where: where(ReviewUnit.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
