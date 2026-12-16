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

/// A folder a chat's review reads (S130; review.md, Round 3), beside its
/// row: a git worktree its agent started in, wrote in or ran commands in,
/// on a branch of the project's repository, holding changes of its own.
/// Its files, commits and changes are read from git each time its head
/// moves, never kept, as a review's are; a folder with nothing left goes
/// from the review, its row kept [away] for its return (S200).
abstract class ReviewFolder
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ReviewFolder._({
    this.id,
    required this.pageId,
    required this.folder,
    required this.branch,
    required this.baseBranch,
    required this.base,
    required this.head,
    this.uncommitted,
    this.seenHead,
    this.seenAt,
    bool? away,
  }) : away = away ?? false;

  factory ReviewFolder({
    int? id,
    required int pageId,
    required String folder,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    String? uncommitted,
    String? seenHead,
    DateTime? seenAt,
    bool? away,
  }) = _ReviewFolderImpl;

  factory ReviewFolder.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewFolder(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      folder: jsonSerialization['folder'] as String,
      branch: jsonSerialization['branch'] as String,
      baseBranch: jsonSerialization['baseBranch'] as String,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      uncommitted: jsonSerialization['uncommitted'] as String?,
      seenHead: jsonSerialization['seenHead'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      away: jsonSerialization['away'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['away']),
    );
  }

  static final t = ReviewFolderTable();

  static const db = ReviewFolderRepository._();

  @override
  int? id;

  /// Its review's page's row.
  int pageId;

  /// The top of its working tree, in full.
  String folder;

  /// The branch it has checked out, and the one it's against: its
  /// repository's default branch, itself for that one.
  String branch;

  String baseBranch;

  /// Where its changes start: where its branch left the one it's against
  /// (their merge base); its head on the default branch.
  String base;

  /// The commit its branch is at, as last read.
  String head;

  /// What isn't committed in it yet, as one commit over [head] written
  /// in the server's own store (ReviewGit.notCommitted), never in the
  /// repository; null for nothing.
  String? uncommitted;

  /// What you last looked at (Seen): its head or its uncommitted commit
  /// then; null before your first Seen.
  String? seenHead;

  /// When you last looked at it (S459): the time of the Seen that moved
  /// [seenHead], a whole one or one its scope asked; null before S459,
  /// where the review's [Review.seenAt] stands for it.
  DateTime? seenAt;

  /// Whether it left the review, nothing of its own left in it, as a
  /// reset to its base leaves it, or its branch let go, as a rebase paused
  /// on a conflict lets it go (S200): kept, with your Seen there and where
  /// it stood as last read, for when it comes back, as a force push it
  /// took meanwhile is read from there.
  bool away;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ReviewFolder]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ReviewFolder copyWith({
    int? id,
    int? pageId,
    String? folder,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    String? uncommitted,
    String? seenHead,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    bool? away,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewFolder',
      if (id != null) 'id': id,
      'pageId': pageId,
      'folder': folder,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (uncommitted != null) 'uncommitted': uncommitted,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      'away': away,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewFolderInclude include() {
    return ReviewFolderInclude._();
  }

  static ReviewFolderIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewFolderTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    ReviewFolderInclude? include,
  }) {
    return ReviewFolderIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewFolderImpl extends ReviewFolder {
  _ReviewFolderImpl({
    int? id,
    required int pageId,
    required String folder,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    String? uncommitted,
    String? seenHead,
    DateTime? seenAt,
    bool? away,
  }) : super._(
         id: id,
         pageId: pageId,
         folder: folder,
         branch: branch,
         baseBranch: baseBranch,
         base: base,
         head: head,
         uncommitted: uncommitted,
         seenHead: seenHead,
         seenAt: seenAt,
         away: away,
       );

  /// Returns a shallow copy of this [ReviewFolder]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ReviewFolder copyWith({
    Object? id = _Undefined,
    int? pageId,
    String? folder,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    Object? uncommitted = _Undefined,
    Object? seenHead = _Undefined,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    bool? away,
  }) {
    return ReviewFolder(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      folder: folder ?? this.folder,
      branch: branch ?? this.branch,
      baseBranch: baseBranch ?? this.baseBranch,
      base: base ?? this.base,
      head: head ?? this.head,
      uncommitted: uncommitted is String? ? uncommitted : this.uncommitted,
      seenHead: seenHead is String? ? seenHead : this.seenHead,
      seenAt: seenAt is _is.UndefinedSentinel ? this.seenAt : seenAt,
      away: away ?? this.away,
    );
  }
}

class ReviewFolderUpdateTable extends _is.UpdateTable<ReviewFolderTable> {
  ReviewFolderUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<String, String> branch(String value) => _is.ColumnValue(
    table.branch,
    value,
  );

  _is.ColumnValue<String, String> baseBranch(String value) => _is.ColumnValue(
    table.baseBranch,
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

  _is.ColumnValue<String, String> uncommitted(String? value) => _is.ColumnValue(
    table.uncommitted,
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

  _is.ColumnValue<bool, bool> away(bool value) => _is.ColumnValue(
    table.away,
    value,
  );
}

class ReviewFolderTable extends _is.Table<int?> {
  ReviewFolderTable({super.tableRelation}) : super(tableName: 'review_folder') {
    updateTable = ReviewFolderUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    branch = _is.ColumnString(
      'branch',
      this,
    );
    baseBranch = _is.ColumnString(
      'baseBranch',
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
    uncommitted = _is.ColumnString(
      'uncommitted',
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
    away = _is.ColumnBool(
      'away',
      this,
      hasDefault: true,
    );
  }

  late final ReviewFolderUpdateTable updateTable;

  /// Its review's page's row.
  late final _is.ColumnInt pageId;

  /// The top of its working tree, in full.
  late final _is.ColumnString folder;

  /// The branch it has checked out, and the one it's against: its
  /// repository's default branch, itself for that one.
  late final _is.ColumnString branch;

  late final _is.ColumnString baseBranch;

  /// Where its changes start: where its branch left the one it's against
  /// (their merge base); its head on the default branch.
  late final _is.ColumnString base;

  /// The commit its branch is at, as last read.
  late final _is.ColumnString head;

  /// What isn't committed in it yet, as one commit over [head] written
  /// in the server's own store (ReviewGit.notCommitted), never in the
  /// repository; null for nothing.
  late final _is.ColumnString uncommitted;

  /// What you last looked at (Seen): its head or its uncommitted commit
  /// then; null before your first Seen.
  late final _is.ColumnString seenHead;

  /// When you last looked at it (S459): the time of the Seen that moved
  /// [seenHead], a whole one or one its scope asked; null before S459,
  /// where the review's [Review.seenAt] stands for it.
  late final _is.ColumnDateTime seenAt;

  /// Whether it left the review, nothing of its own left in it, as a
  /// reset to its base leaves it, or its branch let go, as a rebase paused
  /// on a conflict lets it go (S200): kept, with your Seen there and where
  /// it stood as last read, for when it comes back, as a force push it
  /// took meanwhile is read from there.
  late final _is.ColumnBool away;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    folder,
    branch,
    baseBranch,
    base,
    head,
    uncommitted,
    seenHead,
    seenAt,
    away,
  ];
}

class ReviewFolderInclude extends _is.IncludeObject {
  ReviewFolderInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ReviewFolder.t;
}

class ReviewFolderIncludeList extends _is.IncludeList {
  ReviewFolderIncludeList._({
    _is.WhereExpressionBuilder<ReviewFolderTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ReviewFolder.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ReviewFolder.t;
}

class ReviewFolderRepository {
  const ReviewFolderRepository._();

  /// Returns a list of [ReviewFolder]s matching the given query parameters.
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
  Future<List<ReviewFolder>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewFolderTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ReviewFolder>(
      where: where?.call(ReviewFolder.t),
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ReviewFolder]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ReviewFolder.t`.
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
  _ida.Stream<List<ReviewFolder>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewFolderTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ReviewFolder>(
      where: where?.call(ReviewFolder.t),
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ReviewFolder] matching the given query parameters.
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
  Future<ReviewFolder?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewFolderTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ReviewFolder>(
      where: where?.call(ReviewFolder.t),
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ReviewFolder] by its [id] or null if no such row exists.
  Future<ReviewFolder?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ReviewFolder>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ReviewFolder]s in the list and returns the inserted rows.
  ///
  /// The returned [ReviewFolder]s will have their `id` fields set.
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
  Future<List<ReviewFolder>> insert(
    _is.DatabaseSession session,
    List<ReviewFolder> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ReviewFolder>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ReviewFolder] and returns the inserted row.
  ///
  /// The returned [ReviewFolder] will have its `id` field set.
  Future<ReviewFolder> insertRow(
    _is.DatabaseSession session,
    ReviewFolder row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ReviewFolder>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ReviewFolder]s in the list and returns the resulting rows.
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
  /// The returned [ReviewFolder]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewFolder>> upsert(
    _is.DatabaseSession session,
    List<ReviewFolder> rows, {
    required _is.ColumnSelections<ReviewFolderTable> conflictColumns,
    _is.ColumnSelections<ReviewFolderTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewFolderTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ReviewFolder>(
      rows,
      conflictColumns: conflictColumns(ReviewFolder.t),
      updateColumns: updateColumns?.call(ReviewFolder.t),
      updateWhere: updateWhere?.call(ReviewFolder.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ReviewFolder] and returns the resulting row.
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
  /// The returned [ReviewFolder] will have its `id` field set.
  Future<ReviewFolder?> upsertRow(
    _is.DatabaseSession session,
    ReviewFolder row, {
    required _is.ColumnSelections<ReviewFolderTable> conflictColumns,
    _is.ColumnSelections<ReviewFolderTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewFolderTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ReviewFolder>(
      row,
      conflictColumns: conflictColumns(ReviewFolder.t),
      updateColumns: updateColumns?.call(ReviewFolder.t),
      updateWhere: updateWhere?.call(ReviewFolder.t),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewFolder]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewFolder>> update(
    _is.DatabaseSession session,
    List<ReviewFolder> rows, {
    _is.ColumnSelections<ReviewFolderTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ReviewFolder>(
      rows,
      columns: columns?.call(ReviewFolder.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ReviewFolder]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ReviewFolder> updateRow(
    _is.DatabaseSession session,
    ReviewFolder row, {
    _is.ColumnSelections<ReviewFolderTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ReviewFolder>(
      row,
      columns: columns?.call(ReviewFolder.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ReviewFolder] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ReviewFolder?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewFolderUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ReviewFolder>(
      id,
      columnValues: columnValues(ReviewFolder.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ReviewFolder]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ReviewFolder>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewFolderUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewFolderTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ReviewFolder>(
      columnValues: columnValues(ReviewFolder.t.updateTable),
      where: where(ReviewFolder.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ReviewFolder]s in the list and returns the deleted rows.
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
  Future<List<ReviewFolder>> delete(
    _is.DatabaseSession session,
    List<ReviewFolder> rows, {
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ReviewFolder>(
      rows,
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ReviewFolder].
  Future<ReviewFolder> deleteRow(
    _is.DatabaseSession session,
    ReviewFolder row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ReviewFolder>(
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
  Future<List<ReviewFolder>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewFolderTable> where,
    _is.OrderByBuilder<ReviewFolderTable>? orderBy,
    _is.OrderByListBuilder<ReviewFolderTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ReviewFolder>(
      where: where(ReviewFolder.t),
      orderBy: orderBy?.call(ReviewFolder.t),
      orderByList: orderByList?.call(ReviewFolder.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewFolderTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ReviewFolder>(
      where: where?.call(ReviewFolder.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ReviewFolder] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewFolderTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ReviewFolder>(
      where: where(ReviewFolder.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
