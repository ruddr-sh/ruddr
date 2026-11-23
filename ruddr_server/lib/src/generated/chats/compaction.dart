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
import '../chats/compaction_state.dart' as _i4xcf3l2;
import '../transcripts/compaction_cause.dart' as _i2r63wp3;

/// A `/compact` the server sent a chat's agent (SPEC §22), recorded before
/// it goes in: the chat's compaction line takes its cause. A row with no
/// content. Since S165, each compaction from its ask, or its freeze when
/// none asked, to its end: what it answers, what it types, and its hold,
/// so a restart takes it up as it stood.
abstract class Compaction
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Compaction._({
    this.id,
    required this.chatId,
    required this.cause,
    required this.at,
    bool? dropped,
    _i4xcf3l2.CompactionState? state,
    this.key,
    this.after,
    this.command,
    this.foci,
    this.typed,
    this.asks,
    this.holdsFrom,
    this.handedAt,
  }) : dropped = dropped ?? false,
       state = state ?? _i4xcf3l2.CompactionState.done;

  factory Compaction({
    int? id,
    required int chatId,
    required _i2r63wp3.CompactionCause cause,
    required DateTime at,
    bool? dropped,
    _i4xcf3l2.CompactionState? state,
    String? key,
    String? after,
    String? command,
    List<String>? foci,
    int? typed,
    _i2r63wp3.CompactionCause? asks,
    int? holdsFrom,
    DateTime? handedAt,
  }) = _CompactionImpl;

  factory Compaction.fromJson(Map<String, dynamic> jsonSerialization) {
    return Compaction(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      cause: _i2r63wp3.CompactionCause.fromJson(
        (jsonSerialization['cause'] as String),
      ),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      dropped: jsonSerialization['dropped'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['dropped']),
      state: jsonSerialization['state'] == null
          ? null
          : _i4xcf3l2.CompactionState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      key: jsonSerialization['key'] as String?,
      after: jsonSerialization['after'] as String?,
      command: jsonSerialization['command'] as String?,
      foci: jsonSerialization['foci'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['foci'],
            ),
      typed: jsonSerialization['typed'] as int?,
      asks: jsonSerialization['asks'] == null
          ? null
          : _i2r63wp3.CompactionCause.fromJson(
              (jsonSerialization['asks'] as String),
            ),
      holdsFrom: jsonSerialization['holdsFrom'] as int?,
      handedAt: jsonSerialization['handedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['handedAt']),
    );
  }

  static final t = CompactionTable();

  static const db = CompactionRepository._();

  @override
  int? id;

  int chatId;

  _i2r63wp3.CompactionCause cause;

  /// When the server sent it; for a dropped one, its idle stretch's start.
  DateTime at;

  /// Whether it is the idle rule's attempt, dropped since the agent wasn't
  /// ready (§22): no `/compact` went in and it names no line, but its idle
  /// stretch has had its turn, before a restart too.
  bool dropped;

  /// Where it stands (S165).
  _i4xcf3l2.CompactionState? state;

  /// Its own key, random and never reused (S165); null before S165.
  String? key;

  /// The key of the compaction whose completion answers it (S165): one
  /// asked while that one was frozen or handed to hc.
  String? after;

  /// What it types, fixed at its freeze (S165).
  String? command;

  /// The focus of each agent's ask it answers, in order (S165).
  List<String>? foci;

  /// How many of [foci] its command took as its instructions (S165).
  int? typed;

  /// The ask it answers, an agent's over yours, or null for none (S165).
  _i2r63wp3.CompactionCause? asks;

  /// The held line's seq from which what comes for its agent waits
  /// behind it (S165); null for none.
  int? holdsFrom;

  /// When it was handed to hc (S165): its lines and their cause go by it.
  DateTime? handedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Compaction]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Compaction copyWith({
    int? id,
    int? chatId,
    _i2r63wp3.CompactionCause? cause,
    DateTime? at,
    bool? dropped,
    _i4xcf3l2.CompactionState? state,
    String? key,
    String? after,
    String? command,
    List<String>? foci = const _is.$UndefinedList<String>(),
    int? typed,
    _i2r63wp3.CompactionCause? asks,
    int? holdsFrom,
    DateTime? handedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Compaction',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'at': at.toJson(),
      'dropped': dropped,
      if (state != null) 'state': state?.toJson(),
      if (key != null) 'key': key,
      if (after != null) 'after': after,
      if (command != null) 'command': command,
      if (foci != null) 'foci': foci?.toJson(),
      if (typed != null) 'typed': typed,
      if (asks != null) 'asks': asks?.toJson(),
      if (holdsFrom != null) 'holdsFrom': holdsFrom,
      if (handedAt != null) 'handedAt': handedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Compaction',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'at': at.toJson(),
      'dropped': dropped,
    };
  }

  static CompactionInclude include() {
    return CompactionInclude._();
  }

  static CompactionIncludeList includeList({
    _is.WhereExpressionBuilder<CompactionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    CompactionInclude? include,
  }) {
    return CompactionIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _CompactionImpl extends Compaction {
  _CompactionImpl({
    int? id,
    required int chatId,
    required _i2r63wp3.CompactionCause cause,
    required DateTime at,
    bool? dropped,
    _i4xcf3l2.CompactionState? state,
    String? key,
    String? after,
    String? command,
    List<String>? foci,
    int? typed,
    _i2r63wp3.CompactionCause? asks,
    int? holdsFrom,
    DateTime? handedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         cause: cause,
         at: at,
         dropped: dropped,
         state: state,
         key: key,
         after: after,
         command: command,
         foci: foci,
         typed: typed,
         asks: asks,
         holdsFrom: holdsFrom,
         handedAt: handedAt,
       );

  /// Returns a shallow copy of this [Compaction]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Compaction copyWith({
    Object? id = _Undefined,
    int? chatId,
    _i2r63wp3.CompactionCause? cause,
    DateTime? at,
    bool? dropped,
    Object? state = _Undefined,
    Object? key = _Undefined,
    Object? after = _Undefined,
    Object? command = _Undefined,
    List<String>? foci = const _is.$UndefinedList<String>(),
    Object? typed = _Undefined,
    Object? asks = _Undefined,
    Object? holdsFrom = _Undefined,
    DateTime? handedAt = const _is.$UndefinedDateTime(),
  }) {
    return Compaction(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      cause: cause ?? this.cause,
      at: at ?? this.at,
      dropped: dropped ?? this.dropped,
      state: state is _i4xcf3l2.CompactionState? ? state : this.state,
      key: key is String? ? key : this.key,
      after: after is String? ? after : this.after,
      command: command is String? ? command : this.command,
      foci: foci is _is.UndefinedSentinel
          ? this.foci?.map((e0) => e0).toList()
          : foci,
      typed: typed is int? ? typed : this.typed,
      asks: asks is _i2r63wp3.CompactionCause? ? asks : this.asks,
      holdsFrom: holdsFrom is int? ? holdsFrom : this.holdsFrom,
      handedAt: handedAt is _is.UndefinedSentinel ? this.handedAt : handedAt,
    );
  }
}

class CompactionUpdateTable extends _is.UpdateTable<CompactionTable> {
  CompactionUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_i2r63wp3.CompactionCause, _i2r63wp3.CompactionCause> cause(
    _i2r63wp3.CompactionCause value,
  ) => _is.ColumnValue(
    table.cause,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<bool, bool> dropped(bool value) => _is.ColumnValue(
    table.dropped,
    value,
  );

  _is.ColumnValue<_i4xcf3l2.CompactionState, _i4xcf3l2.CompactionState> state(
    _i4xcf3l2.CompactionState? value,
  ) => _is.ColumnValue(
    table.state,
    value,
  );

  _is.ColumnValue<String, String> key(String? value) => _is.ColumnValue(
    table.key,
    value,
  );

  _is.ColumnValue<String, String> after(String? value) => _is.ColumnValue(
    table.after,
    value,
  );

  _is.ColumnValue<String, String> command(String? value) => _is.ColumnValue(
    table.command,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> foci(List<String>? value) =>
      _is.ColumnValue(
        table.foci,
        value,
      );

  _is.ColumnValue<int, int> typed(int? value) => _is.ColumnValue(
    table.typed,
    value,
  );

  _is.ColumnValue<_i2r63wp3.CompactionCause, _i2r63wp3.CompactionCause> asks(
    _i2r63wp3.CompactionCause? value,
  ) => _is.ColumnValue(
    table.asks,
    value,
  );

  _is.ColumnValue<int, int> holdsFrom(int? value) => _is.ColumnValue(
    table.holdsFrom,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> handedAt(DateTime? value) =>
      _is.ColumnValue(
        table.handedAt,
        value,
      );
}

class CompactionTable extends _is.Table<int?> {
  CompactionTable({super.tableRelation}) : super(tableName: 'compaction') {
    updateTable = CompactionUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    cause = _is.ColumnEnum(
      'cause',
      this,
      _is.EnumSerialization.byName,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    dropped = _is.ColumnBool(
      'dropped',
      this,
      hasDefault: true,
    );
    state = _is.ColumnEnum(
      'state',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    key = _is.ColumnString(
      'key',
      this,
    );
    after = _is.ColumnString(
      'after',
      this,
    );
    command = _is.ColumnString(
      'command',
      this,
    );
    foci = _is.ColumnSerializable<List<String>>(
      'foci',
      this,
    );
    typed = _is.ColumnInt(
      'typed',
      this,
    );
    asks = _is.ColumnEnum(
      'asks',
      this,
      _is.EnumSerialization.byName,
    );
    holdsFrom = _is.ColumnInt(
      'holdsFrom',
      this,
    );
    handedAt = _is.ColumnDateTime(
      'handedAt',
      this,
    );
  }

  late final CompactionUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnEnum<_i2r63wp3.CompactionCause> cause;

  /// When the server sent it; for a dropped one, its idle stretch's start.
  late final _is.ColumnDateTime at;

  /// Whether it is the idle rule's attempt, dropped since the agent wasn't
  /// ready (§22): no `/compact` went in and it names no line, but its idle
  /// stretch has had its turn, before a restart too.
  late final _is.ColumnBool dropped;

  /// Where it stands (S165).
  late final _is.ColumnEnum<_i4xcf3l2.CompactionState> state;

  /// Its own key, random and never reused (S165); null before S165.
  late final _is.ColumnString key;

  /// The key of the compaction whose completion answers it (S165): one
  /// asked while that one was frozen or handed to hc.
  late final _is.ColumnString after;

  /// What it types, fixed at its freeze (S165).
  late final _is.ColumnString command;

  /// The focus of each agent's ask it answers, in order (S165).
  late final _is.ColumnSerializable<List<String>> foci;

  /// How many of [foci] its command took as its instructions (S165).
  late final _is.ColumnInt typed;

  /// The ask it answers, an agent's over yours, or null for none (S165).
  late final _is.ColumnEnum<_i2r63wp3.CompactionCause> asks;

  /// The held line's seq from which what comes for its agent waits
  /// behind it (S165); null for none.
  late final _is.ColumnInt holdsFrom;

  /// When it was handed to hc (S165): its lines and their cause go by it.
  late final _is.ColumnDateTime handedAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    cause,
    at,
    dropped,
    state,
    key,
    after,
    command,
    foci,
    typed,
    asks,
    holdsFrom,
    handedAt,
  ];
}

class CompactionInclude extends _is.IncludeObject {
  CompactionInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Compaction.t;
}

class CompactionIncludeList extends _is.IncludeList {
  CompactionIncludeList._({
    _is.WhereExpressionBuilder<CompactionTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Compaction.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Compaction.t;
}

class CompactionRepository {
  const CompactionRepository._();

  /// Returns a list of [Compaction]s matching the given query parameters.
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
  Future<List<Compaction>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CompactionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Compaction>(
      where: where?.call(Compaction.t),
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Compaction]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Compaction.t`.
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
  _ida.Stream<List<Compaction>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CompactionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Compaction>(
      where: where?.call(Compaction.t),
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Compaction] matching the given query parameters.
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
  Future<Compaction?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CompactionTable>? where,
    int? offset,
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Compaction>(
      where: where?.call(Compaction.t),
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Compaction] by its [id] or null if no such row exists.
  Future<Compaction?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Compaction>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Compaction]s in the list and returns the inserted rows.
  ///
  /// The returned [Compaction]s will have their `id` fields set.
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
  Future<List<Compaction>> insert(
    _is.DatabaseSession session,
    List<Compaction> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Compaction>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Compaction] and returns the inserted row.
  ///
  /// The returned [Compaction] will have its `id` field set.
  Future<Compaction> insertRow(
    _is.DatabaseSession session,
    Compaction row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Compaction>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Compaction]s in the list and returns the resulting rows.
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
  /// The returned [Compaction]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Compaction>> upsert(
    _is.DatabaseSession session,
    List<Compaction> rows, {
    required _is.ColumnSelections<CompactionTable> conflictColumns,
    _is.ColumnSelections<CompactionTable>? updateColumns,
    _is.WhereExpressionBuilder<CompactionTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Compaction>(
      rows,
      conflictColumns: conflictColumns(Compaction.t),
      updateColumns: updateColumns?.call(Compaction.t),
      updateWhere: updateWhere?.call(Compaction.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Compaction] and returns the resulting row.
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
  /// The returned [Compaction] will have its `id` field set.
  Future<Compaction?> upsertRow(
    _is.DatabaseSession session,
    Compaction row, {
    required _is.ColumnSelections<CompactionTable> conflictColumns,
    _is.ColumnSelections<CompactionTable>? updateColumns,
    _is.WhereExpressionBuilder<CompactionTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Compaction>(
      row,
      conflictColumns: conflictColumns(Compaction.t),
      updateColumns: updateColumns?.call(Compaction.t),
      updateWhere: updateWhere?.call(Compaction.t),
      transaction: transaction,
    );
  }

  /// Updates all [Compaction]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Compaction>> update(
    _is.DatabaseSession session,
    List<Compaction> rows, {
    _is.ColumnSelections<CompactionTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Compaction>(
      rows,
      columns: columns?.call(Compaction.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Compaction]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Compaction> updateRow(
    _is.DatabaseSession session,
    Compaction row, {
    _is.ColumnSelections<CompactionTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Compaction>(
      row,
      columns: columns?.call(Compaction.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Compaction] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Compaction?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<CompactionUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Compaction>(
      id,
      columnValues: columnValues(Compaction.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Compaction]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Compaction>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<CompactionUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<CompactionTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Compaction>(
      columnValues: columnValues(Compaction.t.updateTable),
      where: where(Compaction.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Compaction]s in the list and returns the deleted rows.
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
  Future<List<Compaction>> delete(
    _is.DatabaseSession session,
    List<Compaction> rows, {
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Compaction>(
      rows,
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Compaction].
  Future<Compaction> deleteRow(
    _is.DatabaseSession session,
    Compaction row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Compaction>(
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
  Future<List<Compaction>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CompactionTable> where,
    _is.OrderByBuilder<CompactionTable>? orderBy,
    _is.OrderByListBuilder<CompactionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Compaction>(
      where: where(Compaction.t),
      orderBy: orderBy?.call(Compaction.t),
      orderByList: orderByList?.call(Compaction.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<CompactionTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Compaction>(
      where: where?.call(Compaction.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Compaction] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<CompactionTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Compaction>(
      where: where(Compaction.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
