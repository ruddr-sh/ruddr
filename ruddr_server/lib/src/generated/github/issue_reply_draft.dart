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

/// Your reply to an issue of a project's repository, written in its
/// glance's box and kept as its one draft until Post sends it (S569;
/// github-prs/p4 A; github.md, *What Post sends*): nothing of it reaches
/// GitHub before. By project, repository and issue, whoever wrote it first:
/// a project can read another repository (S673), whose issue of the same
/// number is another one. One for each, as an issue's writes go one after
/// another.
/// Gone once Post sends it, or once you discard it.
abstract class IssueReplyDraft
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  IssueReplyDraft._({
    this.id,
    required this.projectId,
    this.repository,
    required this.number,
    required this.words,
    required this.writtenAt,
    this.byChatId,
    this.draftVersion,
    this.agentWords,
    this.agentWroteAt,
    this.agentChatId,
  });

  factory IssueReplyDraft({
    int? id,
    required int projectId,
    String? repository,
    required int number,
    required String words,
    required DateTime writtenAt,
    int? byChatId,
    int? draftVersion,
    String? agentWords,
    DateTime? agentWroteAt,
    int? agentChatId,
  }) = _IssueReplyDraftImpl;

  factory IssueReplyDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueReplyDraft(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      repository: jsonSerialization['repository'] as String?,
      number: jsonSerialization['number'] as int,
      words: jsonSerialization['words'] as String,
      writtenAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['writtenAt'],
      ),
      byChatId: jsonSerialization['byChatId'] as int?,
      draftVersion: jsonSerialization['draftVersion'] as int?,
      agentWords: jsonSerialization['agentWords'] as String?,
      agentWroteAt: jsonSerialization['agentWroteAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['agentWroteAt'],
            ),
      agentChatId: jsonSerialization['agentChatId'] as int?,
    );
  }

  static final t = IssueReplyDraftTable();

  static const db = IssueReplyDraftRepository._();

  @override
  int? id;

  int projectId;

  /// The issue's repository on GitHub, as `owner/name` in lower case. Null
  /// for one kept before S673, until it's read: the one gh reads in the
  /// project's folder, as every project then did.
  String? repository;

  /// The issue's number in it.
  int number;

  /// Its words, Markdown, as they go.
  String words;

  /// When it was last written.
  DateTime writtenAt;

  /// The chat whose agent wrote its words (S591); null for yours, written
  /// or changed by you. Last, as a migration adds its column.
  int? byChatId;

  /// The number of its issue's box's draft it took ([IssueYours.draftVersion]):
  /// kept with its words, so that a start that finds that draft still there,
  /// its own write cut, empties it, as a chat's does (S802;
  /// [SentMessage.draftVersion]). Null for one that took none.
  int? draftVersion;

  /// The words an agent drafted, which yours took the place of (S979), when
  /// it wrote them and the chat it was: its agent reads what you changed by
  /// them. Null for a reply no agent drafted, and while its words are the
  /// agent's own.
  String? agentWords;

  DateTime? agentWroteAt;

  int? agentChatId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [IssueReplyDraft]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueReplyDraft copyWith({
    int? id,
    int? projectId,
    String? repository,
    int? number,
    String? words,
    DateTime? writtenAt,
    int? byChatId,
    int? draftVersion,
    String? agentWords,
    DateTime? agentWroteAt = const _is.$UndefinedDateTime(),
    int? agentChatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueReplyDraft',
      if (id != null) 'id': id,
      'projectId': projectId,
      if (repository != null) 'repository': repository,
      'number': number,
      'words': words,
      'writtenAt': writtenAt.toJson(),
      if (byChatId != null) 'byChatId': byChatId,
      if (draftVersion != null) 'draftVersion': draftVersion,
      if (agentWords != null) 'agentWords': agentWords,
      if (agentWroteAt != null) 'agentWroteAt': agentWroteAt?.toJson(),
      if (agentChatId != null) 'agentChatId': agentChatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static IssueReplyDraftInclude include() {
    return IssueReplyDraftInclude._();
  }

  static IssueReplyDraftIncludeList includeList({
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    IssueReplyDraftInclude? include,
  }) {
    return IssueReplyDraftIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueReplyDraftImpl extends IssueReplyDraft {
  _IssueReplyDraftImpl({
    int? id,
    required int projectId,
    String? repository,
    required int number,
    required String words,
    required DateTime writtenAt,
    int? byChatId,
    int? draftVersion,
    String? agentWords,
    DateTime? agentWroteAt,
    int? agentChatId,
  }) : super._(
         id: id,
         projectId: projectId,
         repository: repository,
         number: number,
         words: words,
         writtenAt: writtenAt,
         byChatId: byChatId,
         draftVersion: draftVersion,
         agentWords: agentWords,
         agentWroteAt: agentWroteAt,
         agentChatId: agentChatId,
       );

  /// Returns a shallow copy of this [IssueReplyDraft]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueReplyDraft copyWith({
    Object? id = _Undefined,
    int? projectId,
    Object? repository = _Undefined,
    int? number,
    String? words,
    DateTime? writtenAt,
    Object? byChatId = _Undefined,
    Object? draftVersion = _Undefined,
    Object? agentWords = _Undefined,
    DateTime? agentWroteAt = const _is.$UndefinedDateTime(),
    Object? agentChatId = _Undefined,
  }) {
    return IssueReplyDraft(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      repository: repository is String? ? repository : this.repository,
      number: number ?? this.number,
      words: words ?? this.words,
      writtenAt: writtenAt ?? this.writtenAt,
      byChatId: byChatId is int? ? byChatId : this.byChatId,
      draftVersion: draftVersion is int? ? draftVersion : this.draftVersion,
      agentWords: agentWords is String? ? agentWords : this.agentWords,
      agentWroteAt: agentWroteAt is _is.UndefinedSentinel
          ? this.agentWroteAt
          : agentWroteAt,
      agentChatId: agentChatId is int? ? agentChatId : this.agentChatId,
    );
  }
}

class IssueReplyDraftUpdateTable extends _is.UpdateTable<IssueReplyDraftTable> {
  IssueReplyDraftUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> repository(String? value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<String, String> words(String value) => _is.ColumnValue(
    table.words,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> writtenAt(DateTime value) =>
      _is.ColumnValue(
        table.writtenAt,
        value,
      );

  _is.ColumnValue<int, int> byChatId(int? value) => _is.ColumnValue(
    table.byChatId,
    value,
  );

  _is.ColumnValue<int, int> draftVersion(int? value) => _is.ColumnValue(
    table.draftVersion,
    value,
  );

  _is.ColumnValue<String, String> agentWords(String? value) => _is.ColumnValue(
    table.agentWords,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> agentWroteAt(DateTime? value) =>
      _is.ColumnValue(
        table.agentWroteAt,
        value,
      );

  _is.ColumnValue<int, int> agentChatId(int? value) => _is.ColumnValue(
    table.agentChatId,
    value,
  );
}

class IssueReplyDraftTable extends _is.Table<int?> {
  IssueReplyDraftTable({super.tableRelation})
    : super(tableName: 'issue_reply_draft') {
    updateTable = IssueReplyDraftUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    repository = _is.ColumnString(
      'repository',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    words = _is.ColumnString(
      'words',
      this,
    );
    writtenAt = _is.ColumnDateTime(
      'writtenAt',
      this,
    );
    byChatId = _is.ColumnInt(
      'byChatId',
      this,
    );
    draftVersion = _is.ColumnInt(
      'draftVersion',
      this,
    );
    agentWords = _is.ColumnString(
      'agentWords',
      this,
    );
    agentWroteAt = _is.ColumnDateTime(
      'agentWroteAt',
      this,
    );
    agentChatId = _is.ColumnInt(
      'agentChatId',
      this,
    );
  }

  late final IssueReplyDraftUpdateTable updateTable;

  late final _is.ColumnInt projectId;

  /// The issue's repository on GitHub, as `owner/name` in lower case. Null
  /// for one kept before S673, until it's read: the one gh reads in the
  /// project's folder, as every project then did.
  late final _is.ColumnString repository;

  /// The issue's number in it.
  late final _is.ColumnInt number;

  /// Its words, Markdown, as they go.
  late final _is.ColumnString words;

  /// When it was last written.
  late final _is.ColumnDateTime writtenAt;

  /// The chat whose agent wrote its words (S591); null for yours, written
  /// or changed by you. Last, as a migration adds its column.
  late final _is.ColumnInt byChatId;

  /// The number of its issue's box's draft it took ([IssueYours.draftVersion]):
  /// kept with its words, so that a start that finds that draft still there,
  /// its own write cut, empties it, as a chat's does (S802;
  /// [SentMessage.draftVersion]). Null for one that took none.
  late final _is.ColumnInt draftVersion;

  /// The words an agent drafted, which yours took the place of (S979), when
  /// it wrote them and the chat it was: its agent reads what you changed by
  /// them. Null for a reply no agent drafted, and while its words are the
  /// agent's own.
  late final _is.ColumnString agentWords;

  late final _is.ColumnDateTime agentWroteAt;

  late final _is.ColumnInt agentChatId;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    repository,
    number,
    words,
    writtenAt,
    byChatId,
    draftVersion,
    agentWords,
    agentWroteAt,
    agentChatId,
  ];
}

class IssueReplyDraftInclude extends _is.IncludeObject {
  IssueReplyDraftInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => IssueReplyDraft.t;
}

class IssueReplyDraftIncludeList extends _is.IncludeList {
  IssueReplyDraftIncludeList._({
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(IssueReplyDraft.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => IssueReplyDraft.t;
}

class IssueReplyDraftRepository {
  const IssueReplyDraftRepository._();

  /// Returns a list of [IssueReplyDraft]s matching the given query parameters.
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
  Future<List<IssueReplyDraft>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<IssueReplyDraft>(
      where: where?.call(IssueReplyDraft.t),
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [IssueReplyDraft]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `IssueReplyDraft.t`.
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
  _ida.Stream<List<IssueReplyDraft>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<IssueReplyDraft>(
      where: where?.call(IssueReplyDraft.t),
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [IssueReplyDraft] matching the given query parameters.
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
  Future<IssueReplyDraft?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? where,
    int? offset,
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<IssueReplyDraft>(
      where: where?.call(IssueReplyDraft.t),
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [IssueReplyDraft] by its [id] or null if no such row exists.
  Future<IssueReplyDraft?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<IssueReplyDraft>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [IssueReplyDraft]s in the list and returns the inserted rows.
  ///
  /// The returned [IssueReplyDraft]s will have their `id` fields set.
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
  Future<List<IssueReplyDraft>> insert(
    _is.DatabaseSession session,
    List<IssueReplyDraft> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<IssueReplyDraft>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [IssueReplyDraft] and returns the inserted row.
  ///
  /// The returned [IssueReplyDraft] will have its `id` field set.
  Future<IssueReplyDraft> insertRow(
    _is.DatabaseSession session,
    IssueReplyDraft row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<IssueReplyDraft>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [IssueReplyDraft]s in the list and returns the resulting rows.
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
  /// The returned [IssueReplyDraft]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueReplyDraft>> upsert(
    _is.DatabaseSession session,
    List<IssueReplyDraft> rows, {
    required _is.ColumnSelections<IssueReplyDraftTable> conflictColumns,
    _is.ColumnSelections<IssueReplyDraftTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<IssueReplyDraft>(
      rows,
      conflictColumns: conflictColumns(IssueReplyDraft.t),
      updateColumns: updateColumns?.call(IssueReplyDraft.t),
      updateWhere: updateWhere?.call(IssueReplyDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [IssueReplyDraft] and returns the resulting row.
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
  /// The returned [IssueReplyDraft] will have its `id` field set.
  Future<IssueReplyDraft?> upsertRow(
    _is.DatabaseSession session,
    IssueReplyDraft row, {
    required _is.ColumnSelections<IssueReplyDraftTable> conflictColumns,
    _is.ColumnSelections<IssueReplyDraftTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<IssueReplyDraft>(
      row,
      conflictColumns: conflictColumns(IssueReplyDraft.t),
      updateColumns: updateColumns?.call(IssueReplyDraft.t),
      updateWhere: updateWhere?.call(IssueReplyDraft.t),
      transaction: transaction,
    );
  }

  /// Updates all [IssueReplyDraft]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueReplyDraft>> update(
    _is.DatabaseSession session,
    List<IssueReplyDraft> rows, {
    _is.ColumnSelections<IssueReplyDraftTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<IssueReplyDraft>(
      rows,
      columns: columns?.call(IssueReplyDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [IssueReplyDraft]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<IssueReplyDraft> updateRow(
    _is.DatabaseSession session,
    IssueReplyDraft row, {
    _is.ColumnSelections<IssueReplyDraftTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<IssueReplyDraft>(
      row,
      columns: columns?.call(IssueReplyDraft.t),
      transaction: transaction,
    );
  }

  /// Updates a single [IssueReplyDraft] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<IssueReplyDraft?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<IssueReplyDraftUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<IssueReplyDraft>(
      id,
      columnValues: columnValues(IssueReplyDraft.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [IssueReplyDraft]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueReplyDraft>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<IssueReplyDraftUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<IssueReplyDraftTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<IssueReplyDraft>(
      columnValues: columnValues(IssueReplyDraft.t.updateTable),
      where: where(IssueReplyDraft.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [IssueReplyDraft]s in the list and returns the deleted rows.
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
  Future<List<IssueReplyDraft>> delete(
    _is.DatabaseSession session,
    List<IssueReplyDraft> rows, {
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<IssueReplyDraft>(
      rows,
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [IssueReplyDraft].
  Future<IssueReplyDraft> deleteRow(
    _is.DatabaseSession session,
    IssueReplyDraft row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<IssueReplyDraft>(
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
  Future<List<IssueReplyDraft>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueReplyDraftTable> where,
    _is.OrderByBuilder<IssueReplyDraftTable>? orderBy,
    _is.OrderByListBuilder<IssueReplyDraftTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<IssueReplyDraft>(
      where: where(IssueReplyDraft.t),
      orderBy: orderBy?.call(IssueReplyDraft.t),
      orderByList: orderByList?.call(IssueReplyDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueReplyDraftTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<IssueReplyDraft>(
      where: where?.call(IssueReplyDraft.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [IssueReplyDraft] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueReplyDraftTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<IssueReplyDraft>(
      where: where(IssueReplyDraft.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
