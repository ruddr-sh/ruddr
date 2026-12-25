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
import '../units/unread_cause.dart' as _ico3g3c5;
import '../units/wake_kind.dart' as _iiqwh2v0;

/// An agent's ask to be woken (S157): once a land of a unit of its team
/// ends, another agent rests, a set time comes (S297), or a try it asked
/// for ends (S679). It fires once, in the transaction of what fires it: its
/// line is owed to the agent that asked as a unit's line is, and goes in
/// once, typed as a line of a `<ruddr-watch>` message. One the server
/// writes itself, that the code of a review of the agent's can't be read
/// (S712), is fired as it's written.
abstract class WakeAsk
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  WakeAsk._({
    this.id,
    required this.chatId,
    required this.kind,
    this.unitId,
    this.restChatId,
    required this.target,
    this.cause,
    this.wakesAt,
    required this.at,
    this.line,
    this.firedAt,
    this.toldAt,
    this.droppedAt,
  });

  factory WakeAsk({
    int? id,
    required int chatId,
    required _iiqwh2v0.WakeKind kind,
    int? unitId,
    int? restChatId,
    required String target,
    _ico3g3c5.UnreadCause? cause,
    DateTime? wakesAt,
    required DateTime at,
    String? line,
    DateTime? firedAt,
    DateTime? toldAt,
    DateTime? droppedAt,
  }) = _WakeAskImpl;

  factory WakeAsk.fromJson(Map<String, dynamic> jsonSerialization) {
    return WakeAsk(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      kind: _iiqwh2v0.WakeKind.fromJson((jsonSerialization['kind'] as String)),
      unitId: jsonSerialization['unitId'] as int?,
      restChatId: jsonSerialization['restChatId'] as int?,
      target: jsonSerialization['target'] as String,
      cause: jsonSerialization['cause'] == null
          ? null
          : _ico3g3c5.UnreadCause.fromJson(
              (jsonSerialization['cause'] as String),
            ),
      wakesAt: jsonSerialization['wakesAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wakesAt']),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      line: jsonSerialization['line'] as String?,
      firedAt: jsonSerialization['firedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['firedAt']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
      droppedAt: jsonSerialization['droppedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['droppedAt']),
    );
  }

  static final t = WakeAskTable();

  static const db = WakeAskRepository._();

  @override
  int? id;

  /// The chat whose agent asked, the one it wakes.
  int chatId;

  _iiqwh2v0.WakeKind kind;

  /// A land's: the unit whose land it waits for.
  int? unitId;

  /// A rest's: the chat whose agent it waits for to rest.
  int? restChatId;

  /// What it waits for as the ask named it: the unit's name, as `S154`,
  /// the agent's, as `reviewer` or `chat:12`, the time's, as `11:00`, or
  /// the try's, as `try 12`; a review's, its topic (S712).
  String target;

  /// A review's: what kept its code from coming in (S712).
  _ico3g3c5.UnreadCause? cause;

  /// A time's: when it fires (S297).
  DateTime? wakesAt;

  DateTime at;

  /// Its line once it fired, as `wake w3 · S154 landed as f79b83e`; null
  /// while it waits.
  String? line;

  DateTime? firedAt;

  /// When its line went in, typed and taken by hc; null while it's owed.
  DateTime? toldAt;

  /// When its agent dropped it, before it fired (S297): it waits no more,
  /// and its row stays, so a stall can name it as the wait that ended
  /// then. Null for one never dropped.
  DateTime? droppedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [WakeAsk]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WakeAsk copyWith({
    int? id,
    int? chatId,
    _iiqwh2v0.WakeKind? kind,
    int? unitId,
    int? restChatId,
    String? target,
    _ico3g3c5.UnreadCause? cause,
    DateTime? wakesAt = const _is.$UndefinedDateTime(),
    DateTime? at,
    String? line,
    DateTime? firedAt = const _is.$UndefinedDateTime(),
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    DateTime? droppedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WakeAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'kind': kind.toJson(),
      if (unitId != null) 'unitId': unitId,
      if (restChatId != null) 'restChatId': restChatId,
      'target': target,
      if (cause != null) 'cause': cause?.toJson(),
      if (wakesAt != null) 'wakesAt': wakesAt?.toJson(),
      'at': at.toJson(),
      if (line != null) 'line': line,
      if (firedAt != null) 'firedAt': firedAt?.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WakeAsk',
      if (id != null) 'id': id,
      'chatId': chatId,
      'kind': kind.toJson(),
      if (unitId != null) 'unitId': unitId,
      if (restChatId != null) 'restChatId': restChatId,
      'target': target,
      if (wakesAt != null) 'wakesAt': wakesAt?.toJson(),
      'at': at.toJson(),
      if (line != null) 'line': line,
      if (firedAt != null) 'firedAt': firedAt?.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
    };
  }

  static WakeAskInclude include() {
    return WakeAskInclude._();
  }

  static WakeAskIncludeList includeList({
    _is.WhereExpressionBuilder<WakeAskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    WakeAskInclude? include,
  }) {
    return WakeAskIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WakeAskImpl extends WakeAsk {
  _WakeAskImpl({
    int? id,
    required int chatId,
    required _iiqwh2v0.WakeKind kind,
    int? unitId,
    int? restChatId,
    required String target,
    _ico3g3c5.UnreadCause? cause,
    DateTime? wakesAt,
    required DateTime at,
    String? line,
    DateTime? firedAt,
    DateTime? toldAt,
    DateTime? droppedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         kind: kind,
         unitId: unitId,
         restChatId: restChatId,
         target: target,
         cause: cause,
         wakesAt: wakesAt,
         at: at,
         line: line,
         firedAt: firedAt,
         toldAt: toldAt,
         droppedAt: droppedAt,
       );

  /// Returns a shallow copy of this [WakeAsk]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WakeAsk copyWith({
    Object? id = _Undefined,
    int? chatId,
    _iiqwh2v0.WakeKind? kind,
    Object? unitId = _Undefined,
    Object? restChatId = _Undefined,
    String? target,
    Object? cause = _Undefined,
    DateTime? wakesAt = const _is.$UndefinedDateTime(),
    DateTime? at,
    Object? line = _Undefined,
    DateTime? firedAt = const _is.$UndefinedDateTime(),
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    DateTime? droppedAt = const _is.$UndefinedDateTime(),
  }) {
    return WakeAsk(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      kind: kind ?? this.kind,
      unitId: unitId is int? ? unitId : this.unitId,
      restChatId: restChatId is int? ? restChatId : this.restChatId,
      target: target ?? this.target,
      cause: cause is _ico3g3c5.UnreadCause? ? cause : this.cause,
      wakesAt: wakesAt is _is.UndefinedSentinel ? this.wakesAt : wakesAt,
      at: at ?? this.at,
      line: line is String? ? line : this.line,
      firedAt: firedAt is _is.UndefinedSentinel ? this.firedAt : firedAt,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
      droppedAt: droppedAt is _is.UndefinedSentinel
          ? this.droppedAt
          : droppedAt,
    );
  }
}

class WakeAskUpdateTable extends _is.UpdateTable<WakeAskTable> {
  WakeAskUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_iiqwh2v0.WakeKind, _iiqwh2v0.WakeKind> kind(
    _iiqwh2v0.WakeKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<int, int> unitId(int? value) => _is.ColumnValue(
    table.unitId,
    value,
  );

  _is.ColumnValue<int, int> restChatId(int? value) => _is.ColumnValue(
    table.restChatId,
    value,
  );

  _is.ColumnValue<String, String> target(String value) => _is.ColumnValue(
    table.target,
    value,
  );

  _is.ColumnValue<_ico3g3c5.UnreadCause, _ico3g3c5.UnreadCause> cause(
    _ico3g3c5.UnreadCause? value,
  ) => _is.ColumnValue(
    table.cause,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> wakesAt(DateTime? value) =>
      _is.ColumnValue(
        table.wakesAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<String, String> line(String? value) => _is.ColumnValue(
    table.line,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> firedAt(DateTime? value) =>
      _is.ColumnValue(
        table.firedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> droppedAt(DateTime? value) =>
      _is.ColumnValue(
        table.droppedAt,
        value,
      );
}

class WakeAskTable extends _is.Table<int?> {
  WakeAskTable({super.tableRelation}) : super(tableName: 'wake_ask') {
    updateTable = WakeAskUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    unitId = _is.ColumnInt(
      'unitId',
      this,
    );
    restChatId = _is.ColumnInt(
      'restChatId',
      this,
    );
    target = _is.ColumnString(
      'target',
      this,
    );
    cause = _is.ColumnEnum(
      'cause',
      this,
      _is.EnumSerialization.byName,
    );
    wakesAt = _is.ColumnDateTime(
      'wakesAt',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    line = _is.ColumnString(
      'line',
      this,
    );
    firedAt = _is.ColumnDateTime(
      'firedAt',
      this,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
    droppedAt = _is.ColumnDateTime(
      'droppedAt',
      this,
    );
  }

  late final WakeAskUpdateTable updateTable;

  /// The chat whose agent asked, the one it wakes.
  late final _is.ColumnInt chatId;

  late final _is.ColumnEnum<_iiqwh2v0.WakeKind> kind;

  /// A land's: the unit whose land it waits for.
  late final _is.ColumnInt unitId;

  /// A rest's: the chat whose agent it waits for to rest.
  late final _is.ColumnInt restChatId;

  /// What it waits for as the ask named it: the unit's name, as `S154`,
  /// the agent's, as `reviewer` or `chat:12`, the time's, as `11:00`, or
  /// the try's, as `try 12`; a review's, its topic (S712).
  late final _is.ColumnString target;

  /// A review's: what kept its code from coming in (S712).
  late final _is.ColumnEnum<_ico3g3c5.UnreadCause> cause;

  /// A time's: when it fires (S297).
  late final _is.ColumnDateTime wakesAt;

  late final _is.ColumnDateTime at;

  /// Its line once it fired, as `wake w3 · S154 landed as f79b83e`; null
  /// while it waits.
  late final _is.ColumnString line;

  late final _is.ColumnDateTime firedAt;

  /// When its line went in, typed and taken by hc; null while it's owed.
  late final _is.ColumnDateTime toldAt;

  /// When its agent dropped it, before it fired (S297): it waits no more,
  /// and its row stays, so a stall can name it as the wait that ended
  /// then. Null for one never dropped.
  late final _is.ColumnDateTime droppedAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    kind,
    unitId,
    restChatId,
    target,
    cause,
    wakesAt,
    at,
    line,
    firedAt,
    toldAt,
    droppedAt,
  ];
}

class WakeAskInclude extends _is.IncludeObject {
  WakeAskInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => WakeAsk.t;
}

class WakeAskIncludeList extends _is.IncludeList {
  WakeAskIncludeList._({
    _is.WhereExpressionBuilder<WakeAskTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(WakeAsk.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => WakeAsk.t;
}

class WakeAskRepository {
  const WakeAskRepository._();

  /// Returns a list of [WakeAsk]s matching the given query parameters.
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
  Future<List<WakeAsk>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WakeAskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<WakeAsk>(
      where: where?.call(WakeAsk.t),
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [WakeAsk]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `WakeAsk.t`.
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
  _ida.Stream<List<WakeAsk>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WakeAskTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<WakeAsk>(
      where: where?.call(WakeAsk.t),
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [WakeAsk] matching the given query parameters.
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
  Future<WakeAsk?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WakeAskTable>? where,
    int? offset,
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<WakeAsk>(
      where: where?.call(WakeAsk.t),
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [WakeAsk] by its [id] or null if no such row exists.
  Future<WakeAsk?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<WakeAsk>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [WakeAsk]s in the list and returns the inserted rows.
  ///
  /// The returned [WakeAsk]s will have their `id` fields set.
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
  Future<List<WakeAsk>> insert(
    _is.DatabaseSession session,
    List<WakeAsk> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<WakeAsk>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [WakeAsk] and returns the inserted row.
  ///
  /// The returned [WakeAsk] will have its `id` field set.
  Future<WakeAsk> insertRow(
    _is.DatabaseSession session,
    WakeAsk row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<WakeAsk>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [WakeAsk]s in the list and returns the resulting rows.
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
  /// The returned [WakeAsk]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WakeAsk>> upsert(
    _is.DatabaseSession session,
    List<WakeAsk> rows, {
    required _is.ColumnSelections<WakeAskTable> conflictColumns,
    _is.ColumnSelections<WakeAskTable>? updateColumns,
    _is.WhereExpressionBuilder<WakeAskTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<WakeAsk>(
      rows,
      conflictColumns: conflictColumns(WakeAsk.t),
      updateColumns: updateColumns?.call(WakeAsk.t),
      updateWhere: updateWhere?.call(WakeAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [WakeAsk] and returns the resulting row.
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
  /// The returned [WakeAsk] will have its `id` field set.
  Future<WakeAsk?> upsertRow(
    _is.DatabaseSession session,
    WakeAsk row, {
    required _is.ColumnSelections<WakeAskTable> conflictColumns,
    _is.ColumnSelections<WakeAskTable>? updateColumns,
    _is.WhereExpressionBuilder<WakeAskTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<WakeAsk>(
      row,
      conflictColumns: conflictColumns(WakeAsk.t),
      updateColumns: updateColumns?.call(WakeAsk.t),
      updateWhere: updateWhere?.call(WakeAsk.t),
      transaction: transaction,
    );
  }

  /// Updates all [WakeAsk]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WakeAsk>> update(
    _is.DatabaseSession session,
    List<WakeAsk> rows, {
    _is.ColumnSelections<WakeAskTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<WakeAsk>(
      rows,
      columns: columns?.call(WakeAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [WakeAsk]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<WakeAsk> updateRow(
    _is.DatabaseSession session,
    WakeAsk row, {
    _is.ColumnSelections<WakeAskTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<WakeAsk>(
      row,
      columns: columns?.call(WakeAsk.t),
      transaction: transaction,
    );
  }

  /// Updates a single [WakeAsk] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<WakeAsk?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<WakeAskUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<WakeAsk>(
      id,
      columnValues: columnValues(WakeAsk.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [WakeAsk]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<WakeAsk>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<WakeAskUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<WakeAskTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<WakeAsk>(
      columnValues: columnValues(WakeAsk.t.updateTable),
      where: where(WakeAsk.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [WakeAsk]s in the list and returns the deleted rows.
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
  Future<List<WakeAsk>> delete(
    _is.DatabaseSession session,
    List<WakeAsk> rows, {
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<WakeAsk>(
      rows,
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [WakeAsk].
  Future<WakeAsk> deleteRow(
    _is.DatabaseSession session,
    WakeAsk row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<WakeAsk>(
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
  Future<List<WakeAsk>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WakeAskTable> where,
    _is.OrderByBuilder<WakeAskTable>? orderBy,
    _is.OrderByListBuilder<WakeAskTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<WakeAsk>(
      where: where(WakeAsk.t),
      orderBy: orderBy?.call(WakeAsk.t),
      orderByList: orderByList?.call(WakeAsk.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<WakeAskTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<WakeAsk>(
      where: where?.call(WakeAsk.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [WakeAsk] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<WakeAskTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<WakeAsk>(
      where: where(WakeAsk.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
