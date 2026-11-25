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
import '../reviews/review_commit.dart' as _iahb1qze;

/// A force push a review's folder took (S200; review.md, Round 4,
/// Commits), beside its row: its head moved to a commit that doesn't hold
/// the one before, as a rebase or an amend pushed. History draws it as a
/// dashed ring, the commits it replaced under it. Kept as the review read
/// it then, since git may not keep what it replaced.
abstract class ReviewPush
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ReviewPush._({
    this.id,
    required this.pageId,
    required this.folder,
    required this.at,
    required this.was,
    required this.head,
    this.onto,
    required this.replaced,
  });

  factory ReviewPush({
    int? id,
    required int pageId,
    required String folder,
    required DateTime at,
    required String was,
    required String head,
    String? onto,
    required List<_iahb1qze.ReviewCommit> replaced,
  }) = _ReviewPushImpl;

  factory ReviewPush.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPush(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      folder: jsonSerialization['folder'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      was: jsonSerialization['was'] as String,
      head: jsonSerialization['head'] as String,
      onto: jsonSerialization['onto'] as String?,
      replaced: _i9eg9cwp.Protocol().deserialize<List<_iahb1qze.ReviewCommit>>(
        jsonSerialization['replaced'],
      ),
    );
  }

  static final t = ReviewPushTable();

  static const db = ReviewPushRepository._();

  @override
  int? id;

  /// Its review's page's row.
  int pageId;

  /// Its folder's key ([ReviewFolderView.key]).
  String folder;

  /// When the review read it: when it found its head moved.
  DateTime at;

  /// The head it replaced, and the one it moved to.
  String was;

  String head;

  /// Where those two last met (their merge base), which History draws it
  /// over; null for nowhere.
  String? onto;

  /// The commits of the review it replaced: those [was] held beyond its
  /// folder's base then that [head] doesn't, oldest first, as the review
  /// read them, none of them with changes of its own now.
  List<_iahb1qze.ReviewCommit> replaced;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ReviewPush]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewPush copyWith({
    int? id,
    int? pageId,
    String? folder,
    DateTime? at,
    String? was,
    String? head,
    String? onto,
    List<_iahb1qze.ReviewCommit>? replaced,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPush',
      if (id != null) 'id': id,
      'pageId': pageId,
      'folder': folder,
      'at': at.toJson(),
      'was': was,
      'head': head,
      if (onto != null) 'onto': onto,
      'replaced': replaced.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewPushInclude include() {
    return ReviewPushInclude._();
  }

  static ReviewPushIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewPushTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    ReviewPushInclude? include,
  }) {
    return ReviewPushIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPushImpl extends ReviewPush {
  _ReviewPushImpl({
    int? id,
    required int pageId,
    required String folder,
    required DateTime at,
    required String was,
    required String head,
    String? onto,
    required List<_iahb1qze.ReviewCommit> replaced,
  }) : super._(
         id: id,
         pageId: pageId,
         folder: folder,
         at: at,
         was: was,
         head: head,
         onto: onto,
         replaced: replaced,
       );

  /// Returns a shallow copy of this [ReviewPush]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewPush copyWith({
    Object? id = _Undefined,
    int? pageId,
    String? folder,
    DateTime? at,
    String? was,
    String? head,
    Object? onto = _Undefined,
    List<_iahb1qze.ReviewCommit>? replaced,
  }) {
    return ReviewPush(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      folder: folder ?? this.folder,
      at: at ?? this.at,
      was: was ?? this.was,
      head: head ?? this.head,
      onto: onto is String? ? onto : this.onto,
      replaced: replaced ?? this.replaced.map((e0) => e0.copyWith()).toList(),
    );
  }
}

class ReviewPushUpdateTable extends _is.UpdateTable<ReviewPushTable> {
  ReviewPushUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> was(String value) => _is.ColumnValue(
    table.was,
    value,
  );

  _is.ColumnValue<String, String> head(String value) => _is.ColumnValue(
    table.head,
    value,
  );

  _is.ColumnValue<String, String> onto(String? value) => _is.ColumnValue(
    table.onto,
    value,
  );

  _is.ColumnValue<List<_iahb1qze.ReviewCommit>, List<_iahb1qze.ReviewCommit>>
  replaced(List<_iahb1qze.ReviewCommit> value) => _is.ColumnValue(
    table.replaced,
    value,
  );
}

class ReviewPushTable extends _is.Table<int?> {
  ReviewPushTable({super.tableRelation}) : super(tableName: 'review_push') {
    updateTable = ReviewPushUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    was = _is.ColumnString(
      'was',
      this,
    );
    head = _is.ColumnString(
      'head',
      this,
    );
    onto = _is.ColumnString(
      'onto',
      this,
    );
    replaced = _is.ColumnSerializable<List<_iahb1qze.ReviewCommit>>(
      'replaced',
      this,
    );
  }

  late final ReviewPushUpdateTable updateTable;

  /// Its review's page's row.
  late final _is.ColumnInt pageId;

  /// Its folder's key ([ReviewFolderView.key]).
  late final _is.ColumnString folder;

  /// When the review read it: when it found its head moved.
  late final _is.ColumnDateTime at;

  /// The head it replaced, and the one it moved to.
  late final _is.ColumnString was;

  late final _is.ColumnString head;

  /// Where those two last met (their merge base), which History draws it
  /// over; null for nowhere.
  late final _is.ColumnString onto;

  /// The commits of the review it replaced: those [was] held beyond its
  /// folder's base then that [head] doesn't, oldest first, as the review
  /// read them, none of them with changes of its own now.
  late final _is.ColumnSerializable<List<_iahb1qze.ReviewCommit>> replaced;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    folder,
    at,
    was,
    head,
    onto,
    replaced,
  ];
}

class ReviewPushInclude extends _is.IncludeObject {
  ReviewPushInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ReviewPush.t;
}

class ReviewPushIncludeList extends _is.IncludeList {
  ReviewPushIncludeList._({
    _is.WhereExpressionBuilder<ReviewPushTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ReviewPush.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ReviewPush.t;
}

class ReviewPushRepository {
  const ReviewPushRepository._();

  /// Returns a list of [ReviewPush]s matching the given query parameters.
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
  Future<List<ReviewPush>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPushTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ReviewPush>(
      where: where?.call(ReviewPush.t),
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ReviewPush]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ReviewPush.t`.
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
  _ida.Stream<List<ReviewPush>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPushTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ReviewPush>(
      where: where?.call(ReviewPush.t),
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ReviewPush] matching the given query parameters.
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
  Future<ReviewPush?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPushTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ReviewPush>(
      where: where?.call(ReviewPush.t),
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ReviewPush] by its [id] or null if no such row exists.
  Future<ReviewPush?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ReviewPush>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ReviewPush]s in the list and returns the inserted rows.
  ///
  /// The returned [ReviewPush]s will have their `id` fields set.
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
  Future<List<ReviewPush>> insert(
    _is.DatabaseSession session,
    List<ReviewPush> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ReviewPush>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ReviewPush] and returns the inserted row.
  ///
  /// The returned [ReviewPush] will have its `id` field set.
  Future<ReviewPush> insertRow(
    _is.DatabaseSession session,
    ReviewPush row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ReviewPush>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ReviewPush]s in the list and returns the resulting rows.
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
  /// The returned [ReviewPush]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewPush>> upsert(
    _is.DatabaseSession session,
    List<ReviewPush> rows, {
    required _is.ColumnSelections<ReviewPushTable> conflictColumns,
    _is.ColumnSelections<ReviewPushTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewPushTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ReviewPush>(
      rows,
      conflictColumns: conflictColumns(ReviewPush.t),
      updateColumns: updateColumns?.call(ReviewPush.t),
      updateWhere: updateWhere?.call(ReviewPush.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ReviewPush] and returns the resulting row.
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
  /// The returned [ReviewPush] will have its `id` field set.
  Future<ReviewPush?> upsertRow(
    _is.DatabaseSession session,
    ReviewPush row, {
    required _is.ColumnSelections<ReviewPushTable> conflictColumns,
    _is.ColumnSelections<ReviewPushTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewPushTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ReviewPush>(
      row,
      conflictColumns: conflictColumns(ReviewPush.t),
      updateColumns: updateColumns?.call(ReviewPush.t),
      updateWhere: updateWhere?.call(ReviewPush.t),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewPush]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewPush>> update(
    _is.DatabaseSession session,
    List<ReviewPush> rows, {
    _is.ColumnSelections<ReviewPushTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ReviewPush>(
      rows,
      columns: columns?.call(ReviewPush.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ReviewPush]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ReviewPush> updateRow(
    _is.DatabaseSession session,
    ReviewPush row, {
    _is.ColumnSelections<ReviewPushTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ReviewPush>(
      row,
      columns: columns?.call(ReviewPush.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ReviewPush] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ReviewPush?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewPushUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ReviewPush>(
      id,
      columnValues: columnValues(ReviewPush.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewPush]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewPush>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewPushUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewPushTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ReviewPush>(
      columnValues: columnValues(ReviewPush.t.updateTable),
      where: where(ReviewPush.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ReviewPush]s in the list and returns the deleted rows.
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
  Future<List<ReviewPush>> delete(
    _is.DatabaseSession session,
    List<ReviewPush> rows, {
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ReviewPush>(
      rows,
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ReviewPush].
  Future<ReviewPush> deleteRow(
    _is.DatabaseSession session,
    ReviewPush row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ReviewPush>(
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
  Future<List<ReviewPush>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewPushTable> where,
    _is.OrderByBuilder<ReviewPushTable>? orderBy,
    _is.OrderByListBuilder<ReviewPushTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ReviewPush>(
      where: where(ReviewPush.t),
      orderBy: orderBy?.call(ReviewPush.t),
      orderByList: orderByList?.call(ReviewPush.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewPushTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ReviewPush>(
      where: where?.call(ReviewPush.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ReviewPush] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewPushTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ReviewPush>(
      where: where(ReviewPush.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
