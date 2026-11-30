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
import '../chats/interruption_cause.dart' as _ip0x67ji;
import '../transcripts/lost_connection_end.dart' as _ij9x8tw6;

/// One run of Ruddr's tries of a chat whose turn a lost connection or
/// capacity stopped (S244; agents.md, Auto resume, In the chat, once), from
/// the server's records as its switches' (S204) and pauses' are: kept as
/// AutoResume keeps its interruption, from the turn it stopped until a try
/// gets through or the run ends otherwise. Its one line stands in the chat
/// for what each try drew: the agent's own error, and Ruddr's "Continue
/// where you stopped.".
abstract class ChatLostConnection
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatLostConnection._({
    this.id,
    required this.chatId,
    required this.cause,
    required this.since,
    required this.tries,
    this.words,
    this.wordsAt,
    this.lastTryAt,
    this.backAt,
    this.backOn,
    this.endedAt,
    this.endedFor,
  });

  factory ChatLostConnection({
    int? id,
    required int chatId,
    required _ip0x67ji.InterruptionCause cause,
    required DateTime since,
    required int tries,
    String? words,
    DateTime? wordsAt,
    DateTime? lastTryAt,
    DateTime? backAt,
    int? backOn,
    DateTime? endedAt,
    _ij9x8tw6.LostConnectionEnd? endedFor,
  }) = _ChatLostConnectionImpl;

  factory ChatLostConnection.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatLostConnection(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      cause: _ip0x67ji.InterruptionCause.fromJson(
        (jsonSerialization['cause'] as String),
      ),
      since: _is.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      tries: jsonSerialization['tries'] as int,
      words: jsonSerialization['words'] as String?,
      wordsAt: jsonSerialization['wordsAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wordsAt']),
      lastTryAt: jsonSerialization['lastTryAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastTryAt']),
      backAt: jsonSerialization['backAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['backAt']),
      backOn: jsonSerialization['backOn'] as int?,
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      endedFor: jsonSerialization['endedFor'] == null
          ? null
          : _ij9x8tw6.LostConnectionEnd.fromJson(
              (jsonSerialization['endedFor'] as String),
            ),
    );
  }

  static final t = ChatLostConnectionTable();

  static const db = ChatLostConnectionRepository._();

  @override
  int? id;

  int chatId;

  /// Why its turn stopped, as its latest failure tells it: a lost
  /// connection or capacity.
  _ip0x67ji.InterruptionCause cause;

  /// When the turn stopped, its interruption's `since`, in UTC: the first
  /// failure of the run.
  DateTime since;

  /// How many tries Ruddr typed in since then, its interruption's
  /// `attempt`.
  int tries;

  /// The agent's own words of the run's latest failure, whole, and when
  /// it told them; null for a failure that tells none.
  String? words;

  DateTime? wordsAt;

  /// When the latest try went in.
  DateTime? lastTryAt;

  /// Once a try got through: when it went in, and which try it was.
  DateTime? backAt;

  int? backOn;

  /// When the run ended, a try that got through included; null while
  /// Ruddr tries.
  DateTime? endedAt;

  /// Why it ended; null while Ruddr tries.
  _ij9x8tw6.LostConnectionEnd? endedFor;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatLostConnection]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatLostConnection copyWith({
    int? id,
    int? chatId,
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since,
    int? tries,
    String? words,
    DateTime? wordsAt = const _is.$UndefinedDateTime(),
    DateTime? lastTryAt = const _is.$UndefinedDateTime(),
    DateTime? backAt = const _is.$UndefinedDateTime(),
    int? backOn,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    _ij9x8tw6.LostConnectionEnd? endedFor,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatLostConnection',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'since': since.toJson(),
      'tries': tries,
      if (words != null) 'words': words,
      if (wordsAt != null) 'wordsAt': wordsAt?.toJson(),
      if (lastTryAt != null) 'lastTryAt': lastTryAt?.toJson(),
      if (backAt != null) 'backAt': backAt?.toJson(),
      if (backOn != null) 'backOn': backOn,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (endedFor != null) 'endedFor': endedFor?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChatLostConnectionInclude include() {
    return ChatLostConnectionInclude._();
  }

  static ChatLostConnectionIncludeList includeList({
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    ChatLostConnectionInclude? include,
  }) {
    return ChatLostConnectionIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatLostConnectionImpl extends ChatLostConnection {
  _ChatLostConnectionImpl({
    int? id,
    required int chatId,
    required _ip0x67ji.InterruptionCause cause,
    required DateTime since,
    required int tries,
    String? words,
    DateTime? wordsAt,
    DateTime? lastTryAt,
    DateTime? backAt,
    int? backOn,
    DateTime? endedAt,
    _ij9x8tw6.LostConnectionEnd? endedFor,
  }) : super._(
         id: id,
         chatId: chatId,
         cause: cause,
         since: since,
         tries: tries,
         words: words,
         wordsAt: wordsAt,
         lastTryAt: lastTryAt,
         backAt: backAt,
         backOn: backOn,
         endedAt: endedAt,
         endedFor: endedFor,
       );

  /// Returns a shallow copy of this [ChatLostConnection]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatLostConnection copyWith({
    Object? id = _Undefined,
    int? chatId,
    _ip0x67ji.InterruptionCause? cause,
    DateTime? since,
    int? tries,
    Object? words = _Undefined,
    DateTime? wordsAt = const _is.$UndefinedDateTime(),
    DateTime? lastTryAt = const _is.$UndefinedDateTime(),
    DateTime? backAt = const _is.$UndefinedDateTime(),
    Object? backOn = _Undefined,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    Object? endedFor = _Undefined,
  }) {
    return ChatLostConnection(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      cause: cause ?? this.cause,
      since: since ?? this.since,
      tries: tries ?? this.tries,
      words: words is String? ? words : this.words,
      wordsAt: wordsAt is _is.UndefinedSentinel ? this.wordsAt : wordsAt,
      lastTryAt: lastTryAt is _is.UndefinedSentinel
          ? this.lastTryAt
          : lastTryAt,
      backAt: backAt is _is.UndefinedSentinel ? this.backAt : backAt,
      backOn: backOn is int? ? backOn : this.backOn,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      endedFor: endedFor is _ij9x8tw6.LostConnectionEnd?
          ? endedFor
          : this.endedFor,
    );
  }
}

class ChatLostConnectionUpdateTable
    extends _is.UpdateTable<ChatLostConnectionTable> {
  ChatLostConnectionUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_ip0x67ji.InterruptionCause, _ip0x67ji.InterruptionCause>
  cause(_ip0x67ji.InterruptionCause value) => _is.ColumnValue(
    table.cause,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> since(DateTime value) => _is.ColumnValue(
    table.since,
    value,
  );

  _is.ColumnValue<int, int> tries(int value) => _is.ColumnValue(
    table.tries,
    value,
  );

  _is.ColumnValue<String, String> words(String? value) => _is.ColumnValue(
    table.words,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> wordsAt(DateTime? value) =>
      _is.ColumnValue(
        table.wordsAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> lastTryAt(DateTime? value) =>
      _is.ColumnValue(
        table.lastTryAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> backAt(DateTime? value) =>
      _is.ColumnValue(
        table.backAt,
        value,
      );

  _is.ColumnValue<int, int> backOn(int? value) => _is.ColumnValue(
    table.backOn,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<_ij9x8tw6.LostConnectionEnd, _ij9x8tw6.LostConnectionEnd>
  endedFor(_ij9x8tw6.LostConnectionEnd? value) => _is.ColumnValue(
    table.endedFor,
    value,
  );
}

class ChatLostConnectionTable extends _is.Table<int?> {
  ChatLostConnectionTable({super.tableRelation})
    : super(tableName: 'chat_lost_connection') {
    updateTable = ChatLostConnectionUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    cause = _is.ColumnEnum(
      'cause',
      this,
      _is.EnumSerialization.byName,
    );
    since = _is.ColumnDateTime(
      'since',
      this,
    );
    tries = _is.ColumnInt(
      'tries',
      this,
    );
    words = _is.ColumnString(
      'words',
      this,
    );
    wordsAt = _is.ColumnDateTime(
      'wordsAt',
      this,
    );
    lastTryAt = _is.ColumnDateTime(
      'lastTryAt',
      this,
    );
    backAt = _is.ColumnDateTime(
      'backAt',
      this,
    );
    backOn = _is.ColumnInt(
      'backOn',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    endedFor = _is.ColumnEnum(
      'endedFor',
      this,
      _is.EnumSerialization.byName,
    );
  }

  late final ChatLostConnectionUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// Why its turn stopped, as its latest failure tells it: a lost
  /// connection or capacity.
  late final _is.ColumnEnum<_ip0x67ji.InterruptionCause> cause;

  /// When the turn stopped, its interruption's `since`, in UTC: the first
  /// failure of the run.
  late final _is.ColumnDateTime since;

  /// How many tries Ruddr typed in since then, its interruption's
  /// `attempt`.
  late final _is.ColumnInt tries;

  /// The agent's own words of the run's latest failure, whole, and when
  /// it told them; null for a failure that tells none.
  late final _is.ColumnString words;

  late final _is.ColumnDateTime wordsAt;

  /// When the latest try went in.
  late final _is.ColumnDateTime lastTryAt;

  /// Once a try got through: when it went in, and which try it was.
  late final _is.ColumnDateTime backAt;

  late final _is.ColumnInt backOn;

  /// When the run ended, a try that got through included; null while
  /// Ruddr tries.
  late final _is.ColumnDateTime endedAt;

  /// Why it ended; null while Ruddr tries.
  late final _is.ColumnEnum<_ij9x8tw6.LostConnectionEnd> endedFor;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    cause,
    since,
    tries,
    words,
    wordsAt,
    lastTryAt,
    backAt,
    backOn,
    endedAt,
    endedFor,
  ];
}

class ChatLostConnectionInclude extends _is.IncludeObject {
  ChatLostConnectionInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatLostConnection.t;
}

class ChatLostConnectionIncludeList extends _is.IncludeList {
  ChatLostConnectionIncludeList._({
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatLostConnection.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatLostConnection.t;
}

class ChatLostConnectionRepository {
  const ChatLostConnectionRepository._();

  /// Returns a list of [ChatLostConnection]s matching the given query parameters.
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
  Future<List<ChatLostConnection>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatLostConnection>(
      where: where?.call(ChatLostConnection.t),
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatLostConnection]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatLostConnection.t`.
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
  _ida.Stream<List<ChatLostConnection>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatLostConnection>(
      where: where?.call(ChatLostConnection.t),
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatLostConnection] matching the given query parameters.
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
  Future<ChatLostConnection?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatLostConnection>(
      where: where?.call(ChatLostConnection.t),
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatLostConnection] by its [id] or null if no such row exists.
  Future<ChatLostConnection?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatLostConnection>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatLostConnection]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatLostConnection]s will have their `id` fields set.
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
  Future<List<ChatLostConnection>> insert(
    _is.DatabaseSession session,
    List<ChatLostConnection> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatLostConnection>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatLostConnection] and returns the inserted row.
  ///
  /// The returned [ChatLostConnection] will have its `id` field set.
  Future<ChatLostConnection> insertRow(
    _is.DatabaseSession session,
    ChatLostConnection row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatLostConnection>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatLostConnection]s in the list and returns the resulting rows.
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
  /// The returned [ChatLostConnection]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatLostConnection>> upsert(
    _is.DatabaseSession session,
    List<ChatLostConnection> rows, {
    required _is.ColumnSelections<ChatLostConnectionTable> conflictColumns,
    _is.ColumnSelections<ChatLostConnectionTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatLostConnection>(
      rows,
      conflictColumns: conflictColumns(ChatLostConnection.t),
      updateColumns: updateColumns?.call(ChatLostConnection.t),
      updateWhere: updateWhere?.call(ChatLostConnection.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatLostConnection] and returns the resulting row.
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
  /// The returned [ChatLostConnection] will have its `id` field set.
  Future<ChatLostConnection?> upsertRow(
    _is.DatabaseSession session,
    ChatLostConnection row, {
    required _is.ColumnSelections<ChatLostConnectionTable> conflictColumns,
    _is.ColumnSelections<ChatLostConnectionTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatLostConnection>(
      row,
      conflictColumns: conflictColumns(ChatLostConnection.t),
      updateColumns: updateColumns?.call(ChatLostConnection.t),
      updateWhere: updateWhere?.call(ChatLostConnection.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatLostConnection]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatLostConnection>> update(
    _is.DatabaseSession session,
    List<ChatLostConnection> rows, {
    _is.ColumnSelections<ChatLostConnectionTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatLostConnection>(
      rows,
      columns: columns?.call(ChatLostConnection.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatLostConnection]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatLostConnection> updateRow(
    _is.DatabaseSession session,
    ChatLostConnection row, {
    _is.ColumnSelections<ChatLostConnectionTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatLostConnection>(
      row,
      columns: columns?.call(ChatLostConnection.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatLostConnection] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatLostConnection?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatLostConnectionUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatLostConnection>(
      id,
      columnValues: columnValues(ChatLostConnection.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatLostConnection]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatLostConnection>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatLostConnectionUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<ChatLostConnectionTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatLostConnection>(
      columnValues: columnValues(ChatLostConnection.t.updateTable),
      where: where(ChatLostConnection.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatLostConnection]s in the list and returns the deleted rows.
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
  Future<List<ChatLostConnection>> delete(
    _is.DatabaseSession session,
    List<ChatLostConnection> rows, {
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatLostConnection>(
      rows,
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatLostConnection].
  Future<ChatLostConnection> deleteRow(
    _is.DatabaseSession session,
    ChatLostConnection row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatLostConnection>(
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
  Future<List<ChatLostConnection>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatLostConnectionTable> where,
    _is.OrderByBuilder<ChatLostConnectionTable>? orderBy,
    _is.OrderByListBuilder<ChatLostConnectionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatLostConnection>(
      where: where(ChatLostConnection.t),
      orderBy: orderBy?.call(ChatLostConnection.t),
      orderByList: orderByList?.call(ChatLostConnection.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatLostConnectionTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatLostConnection>(
      where: where?.call(ChatLostConnection.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatLostConnection] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatLostConnectionTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatLostConnection>(
      where: where(ChatLostConnection.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
