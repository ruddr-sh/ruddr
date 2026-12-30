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

/// The chat an issue of a project was started in (S579; github.md,
/// *Issues*, Start): its row and the chat's head show it. Gone with
/// Undo, and with the chat.
abstract class IssueChat
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  IssueChat._({
    this.id,
    required this.projectId,
    required this.repository,
    required this.number,
    required this.chatId,
    bool? started,
    required this.at,
    this.givenBefore,
    this.firstNote,
    this.title,
  }) : started = started ?? false;

  factory IssueChat({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    required int chatId,
    bool? started,
    required DateTime at,
    int? givenBefore,
    String? firstNote,
    String? title,
  }) = _IssueChatImpl;

  factory IssueChat.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueChat(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      chatId: jsonSerialization['chatId'] as int,
      started: jsonSerialization['started'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['started']),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      givenBefore: jsonSerialization['givenBefore'] as int?,
      firstNote: jsonSerialization['firstNote'] as String?,
      title: jsonSerialization['title'] as String?,
    );
  }

  static final t = IssueChatTable();

  static const db = IssueChatRepository._();

  @override
  int? id;

  int projectId;

  /// The repository it's an issue of, as `owner/name` in lower case, as its
  /// copy's: a project that reads another one from then on, by its remote,
  /// shows none of this one's.
  String repository;

  int number;

  int chatId;

  /// Whether Start made the chat for it, as New coordinator does: its
  /// Undo stops and deletes it.
  bool started;

  DateTime at;

  /// Where your notes on the issue's page stood as Start gave them, the
  /// number of the latest an agent was given (`Page.watchedUpTo`; S591):
  /// Undo owes those after it again. Null for an issue with no page then.
  int? givenBefore;

  /// The note New coordinator started with (S591), by its id on the
  /// issue's page, which its Undo takes back too; null for none.
  String? firstNote;

  /// Its title as Start gave it (A688), which its card in the chat shows,
  /// as the copy holds an issue only while it's open. Null for one given
  /// before this server's version, whose chat gets no card. Last, as a
  /// migration adds its column.
  String? title;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [IssueChat]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueChat copyWith({
    int? id,
    int? projectId,
    String? repository,
    int? number,
    int? chatId,
    bool? started,
    DateTime? at,
    int? givenBefore,
    String? firstNote,
    String? title,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueChat',
      if (id != null) 'id': id,
      'projectId': projectId,
      'repository': repository,
      'number': number,
      'chatId': chatId,
      'started': started,
      'at': at.toJson(),
      if (givenBefore != null) 'givenBefore': givenBefore,
      if (firstNote != null) 'firstNote': firstNote,
      if (title != null) 'title': title,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static IssueChatInclude include() {
    return IssueChatInclude._();
  }

  static IssueChatIncludeList includeList({
    _is.WhereExpressionBuilder<IssueChatTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    IssueChatInclude? include,
  }) {
    return IssueChatIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueChatImpl extends IssueChat {
  _IssueChatImpl({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    required int chatId,
    bool? started,
    required DateTime at,
    int? givenBefore,
    String? firstNote,
    String? title,
  }) : super._(
         id: id,
         projectId: projectId,
         repository: repository,
         number: number,
         chatId: chatId,
         started: started,
         at: at,
         givenBefore: givenBefore,
         firstNote: firstNote,
         title: title,
       );

  /// Returns a shallow copy of this [IssueChat]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueChat copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? repository,
    int? number,
    int? chatId,
    bool? started,
    DateTime? at,
    Object? givenBefore = _Undefined,
    Object? firstNote = _Undefined,
    Object? title = _Undefined,
  }) {
    return IssueChat(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      chatId: chatId ?? this.chatId,
      started: started ?? this.started,
      at: at ?? this.at,
      givenBefore: givenBefore is int? ? givenBefore : this.givenBefore,
      firstNote: firstNote is String? ? firstNote : this.firstNote,
      title: title is String? ? title : this.title,
    );
  }
}

class IssueChatUpdateTable extends _is.UpdateTable<IssueChatTable> {
  IssueChatUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<bool, bool> started(bool value) => _is.ColumnValue(
    table.started,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<int, int> givenBefore(int? value) => _is.ColumnValue(
    table.givenBefore,
    value,
  );

  _is.ColumnValue<String, String> firstNote(String? value) => _is.ColumnValue(
    table.firstNote,
    value,
  );

  _is.ColumnValue<String, String> title(String? value) => _is.ColumnValue(
    table.title,
    value,
  );
}

class IssueChatTable extends _is.Table<int?> {
  IssueChatTable({super.tableRelation}) : super(tableName: 'issue_chat') {
    updateTable = IssueChatUpdateTable(this);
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
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    started = _is.ColumnBool(
      'started',
      this,
      hasDefault: true,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    givenBefore = _is.ColumnInt(
      'givenBefore',
      this,
    );
    firstNote = _is.ColumnString(
      'firstNote',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
  }

  late final IssueChatUpdateTable updateTable;

  late final _is.ColumnInt projectId;

  /// The repository it's an issue of, as `owner/name` in lower case, as its
  /// copy's: a project that reads another one from then on, by its remote,
  /// shows none of this one's.
  late final _is.ColumnString repository;

  late final _is.ColumnInt number;

  late final _is.ColumnInt chatId;

  /// Whether Start made the chat for it, as New coordinator does: its
  /// Undo stops and deletes it.
  late final _is.ColumnBool started;

  late final _is.ColumnDateTime at;

  /// Where your notes on the issue's page stood as Start gave them, the
  /// number of the latest an agent was given (`Page.watchedUpTo`; S591):
  /// Undo owes those after it again. Null for an issue with no page then.
  late final _is.ColumnInt givenBefore;

  /// The note New coordinator started with (S591), by its id on the
  /// issue's page, which its Undo takes back too; null for none.
  late final _is.ColumnString firstNote;

  /// Its title as Start gave it (A688), which its card in the chat shows,
  /// as the copy holds an issue only while it's open. Null for one given
  /// before this server's version, whose chat gets no card. Last, as a
  /// migration adds its column.
  late final _is.ColumnString title;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    repository,
    number,
    chatId,
    started,
    at,
    givenBefore,
    firstNote,
    title,
  ];
}

class IssueChatInclude extends _is.IncludeObject {
  IssueChatInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => IssueChat.t;
}

class IssueChatIncludeList extends _is.IncludeList {
  IssueChatIncludeList._({
    _is.WhereExpressionBuilder<IssueChatTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(IssueChat.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => IssueChat.t;
}

class IssueChatRepository {
  const IssueChatRepository._();

  /// Returns a list of [IssueChat]s matching the given query parameters.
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
  Future<List<IssueChat>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueChatTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<IssueChat>(
      where: where?.call(IssueChat.t),
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [IssueChat]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `IssueChat.t`.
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
  _ida.Stream<List<IssueChat>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueChatTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<IssueChat>(
      where: where?.call(IssueChat.t),
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [IssueChat] matching the given query parameters.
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
  Future<IssueChat?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueChatTable>? where,
    int? offset,
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<IssueChat>(
      where: where?.call(IssueChat.t),
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [IssueChat] by its [id] or null if no such row exists.
  Future<IssueChat?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<IssueChat>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [IssueChat]s in the list and returns the inserted rows.
  ///
  /// The returned [IssueChat]s will have their `id` fields set.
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
  Future<List<IssueChat>> insert(
    _is.DatabaseSession session,
    List<IssueChat> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<IssueChat>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [IssueChat] and returns the inserted row.
  ///
  /// The returned [IssueChat] will have its `id` field set.
  Future<IssueChat> insertRow(
    _is.DatabaseSession session,
    IssueChat row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<IssueChat>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [IssueChat]s in the list and returns the resulting rows.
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
  /// The returned [IssueChat]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueChat>> upsert(
    _is.DatabaseSession session,
    List<IssueChat> rows, {
    required _is.ColumnSelections<IssueChatTable> conflictColumns,
    _is.ColumnSelections<IssueChatTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueChatTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<IssueChat>(
      rows,
      conflictColumns: conflictColumns(IssueChat.t),
      updateColumns: updateColumns?.call(IssueChat.t),
      updateWhere: updateWhere?.call(IssueChat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [IssueChat] and returns the resulting row.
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
  /// The returned [IssueChat] will have its `id` field set.
  Future<IssueChat?> upsertRow(
    _is.DatabaseSession session,
    IssueChat row, {
    required _is.ColumnSelections<IssueChatTable> conflictColumns,
    _is.ColumnSelections<IssueChatTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueChatTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<IssueChat>(
      row,
      conflictColumns: conflictColumns(IssueChat.t),
      updateColumns: updateColumns?.call(IssueChat.t),
      updateWhere: updateWhere?.call(IssueChat.t),
      transaction: transaction,
    );
  }

  /// Updates all [IssueChat]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueChat>> update(
    _is.DatabaseSession session,
    List<IssueChat> rows, {
    _is.ColumnSelections<IssueChatTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<IssueChat>(
      rows,
      columns: columns?.call(IssueChat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [IssueChat]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<IssueChat> updateRow(
    _is.DatabaseSession session,
    IssueChat row, {
    _is.ColumnSelections<IssueChatTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<IssueChat>(
      row,
      columns: columns?.call(IssueChat.t),
      transaction: transaction,
    );
  }

  /// Updates a single [IssueChat] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<IssueChat?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<IssueChatUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<IssueChat>(
      id,
      columnValues: columnValues(IssueChat.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [IssueChat]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueChat>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<IssueChatUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<IssueChatTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<IssueChat>(
      columnValues: columnValues(IssueChat.t.updateTable),
      where: where(IssueChat.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [IssueChat]s in the list and returns the deleted rows.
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
  Future<List<IssueChat>> delete(
    _is.DatabaseSession session,
    List<IssueChat> rows, {
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<IssueChat>(
      rows,
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [IssueChat].
  Future<IssueChat> deleteRow(
    _is.DatabaseSession session,
    IssueChat row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<IssueChat>(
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
  Future<List<IssueChat>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueChatTable> where,
    _is.OrderByBuilder<IssueChatTable>? orderBy,
    _is.OrderByListBuilder<IssueChatTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<IssueChat>(
      where: where(IssueChat.t),
      orderBy: orderBy?.call(IssueChat.t),
      orderByList: orderByList?.call(IssueChat.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueChatTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<IssueChat>(
      where: where?.call(IssueChat.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [IssueChat] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueChatTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<IssueChat>(
      where: where(IssueChat.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
