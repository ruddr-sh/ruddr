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

/// What a chat's agent does by itself at a time that comes back, as the
/// week's posts every Sunday at 10:00 (S682; routines.md): its agent set
/// it with `ruddr routine set`, for its own chat alone. The app lists it,
/// switches it off and on, and deletes it (`routines.watch`).
abstract class Routine
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Routine._({
    this.id,
    required this.chatId,
    required this.name,
    required this.instructions,
    this.runs,
    this.days,
    this.times,
    this.clockOffset,
    this.nextAt,
    required this.active,
    this.startsFresh,
    this.cron,
    this.dueAt,
    this.startedFresh,
    this.deletedAt,
  });

  factory Routine({
    int? id,
    required int chatId,
    required String name,
    required String instructions,
    String? runs,
    String? days,
    List<int>? times,
    int? clockOffset,
    DateTime? nextAt,
    required bool active,
    bool? startsFresh,
    String? cron,
    DateTime? dueAt,
    bool? startedFresh,
    DateTime? deletedAt,
  }) = _RoutineImpl;

  factory Routine.fromJson(Map<String, dynamic> jsonSerialization) {
    return Routine(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String,
      instructions: jsonSerialization['instructions'] as String,
      runs: jsonSerialization['runs'] as String?,
      days: jsonSerialization['days'] as String?,
      times: jsonSerialization['times'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['times'],
            ),
      clockOffset: jsonSerialization['clockOffset'] as int?,
      nextAt: jsonSerialization['nextAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['nextAt']),
      active: _is.BoolJsonExtension.fromJson(jsonSerialization['active']),
      startsFresh: jsonSerialization['startsFresh'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['startsFresh']),
      cron: jsonSerialization['cron'] as String?,
      dueAt: jsonSerialization['dueAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['dueAt']),
      startedFresh: jsonSerialization['startedFresh'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['startedFresh']),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
    );
  }

  static final t = RoutineTable();

  static const db = RoutineRepository._();

  @override
  int? id;

  /// The chat whose agent set it, which its runs open turns in: it goes
  /// with the chat, stops while it's archived, and stays through a fresh
  /// start and a move to another agent.
  int chatId;

  /// Its name, which names it in its chat's thread, its lists and its
  /// agent's calls: one routine's in its chat, and never changed.
  String name;

  /// What its agent gets at each run, whole, in Markdown.
  String instructions;

  /// When it runs, in words, on the PC's clock: "Sundays at 10:00". Made
  /// from its cron each time it's read; null for a cron Ruddr has no words
  /// for, whose next run alone says it.
  String? runs;

  /// The days its words name, "Sundays", where they name times of day too:
  /// the app says them with [times], written as its own device writes the
  /// hour, in its words' place. Null where they name none, and from a server
  /// before it, whose words stand as they come.
  String? days;

  /// Those times of day, each in minutes after midnight on the PC's clock;
  /// null with [days].
  List<int>? times;

  /// How many minutes the PC's clock, which its words' time of day is on,
  /// stands from UTC at its next run, so that a phone in another zone says
  /// whose time it is. Null where its words name no time of day, and from a
  /// server before it.
  int? clockOffset;

  /// When it runs next, in UTC; null while it's off.
  DateTime? nextAt;

  /// Whether it's on: its switch.
  bool active;

  /// Whether each of its runs starts its chat fresh first, as its agent
  /// set it with `--fresh` (S705): a run then reads its own instructions,
  /// and not the whole conversation. A run goes on in the conversation where
  /// a fresh start would end what its agent left running. Null for one whose
  /// runs all do, and from a server before it.
  bool? startsFresh;

  /// Its five cron fields, as its agent wrote them, read on the PC's
  /// clock.
  String? cron;

  /// The latest of its times that came and wasn't told its agent yet, in
  /// UTC: its run is owed, once, however many came meanwhile. Null for
  /// none.
  DateTime? dueAt;

  /// Whether its chat started fresh for the run it owes, which goes in
  /// next; null for none, and with no run owed.
  bool? startedFresh;

  /// When it was deleted, kept a while for Undo; null for one that
  /// stands.
  DateTime? deletedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Routine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Routine copyWith({
    int? id,
    int? chatId,
    String? name,
    String? instructions,
    String? runs,
    String? days,
    List<int>? times = const _is.$UndefinedList<int>(),
    int? clockOffset,
    DateTime? nextAt = const _is.$UndefinedDateTime(),
    bool? active,
    bool? startsFresh,
    String? cron,
    DateTime? dueAt = const _is.$UndefinedDateTime(),
    bool? startedFresh,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Routine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'name': name,
      'instructions': instructions,
      if (runs != null) 'runs': runs,
      if (days != null) 'days': days,
      if (times != null) 'times': times?.toJson(),
      if (clockOffset != null) 'clockOffset': clockOffset,
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'active': active,
      if (startsFresh != null) 'startsFresh': startsFresh,
      if (cron != null) 'cron': cron,
      if (dueAt != null) 'dueAt': dueAt?.toJson(),
      if (startedFresh != null) 'startedFresh': startedFresh,
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Routine',
      if (id != null) 'id': id,
      'chatId': chatId,
      'name': name,
      'instructions': instructions,
      if (runs != null) 'runs': runs,
      if (days != null) 'days': days,
      if (times != null) 'times': times?.toJson(),
      if (clockOffset != null) 'clockOffset': clockOffset,
      if (nextAt != null) 'nextAt': nextAt?.toJson(),
      'active': active,
      if (startsFresh != null) 'startsFresh': startsFresh,
    };
  }

  static RoutineInclude include() {
    return RoutineInclude._();
  }

  static RoutineIncludeList includeList({
    _is.WhereExpressionBuilder<RoutineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    RoutineInclude? include,
  }) {
    return RoutineIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoutineImpl extends Routine {
  _RoutineImpl({
    int? id,
    required int chatId,
    required String name,
    required String instructions,
    String? runs,
    String? days,
    List<int>? times,
    int? clockOffset,
    DateTime? nextAt,
    required bool active,
    bool? startsFresh,
    String? cron,
    DateTime? dueAt,
    bool? startedFresh,
    DateTime? deletedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         name: name,
         instructions: instructions,
         runs: runs,
         days: days,
         times: times,
         clockOffset: clockOffset,
         nextAt: nextAt,
         active: active,
         startsFresh: startsFresh,
         cron: cron,
         dueAt: dueAt,
         startedFresh: startedFresh,
         deletedAt: deletedAt,
       );

  /// Returns a shallow copy of this [Routine]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Routine copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? name,
    String? instructions,
    Object? runs = _Undefined,
    Object? days = _Undefined,
    List<int>? times = const _is.$UndefinedList<int>(),
    Object? clockOffset = _Undefined,
    DateTime? nextAt = const _is.$UndefinedDateTime(),
    bool? active,
    Object? startsFresh = _Undefined,
    Object? cron = _Undefined,
    DateTime? dueAt = const _is.$UndefinedDateTime(),
    Object? startedFresh = _Undefined,
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
  }) {
    return Routine(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      name: name ?? this.name,
      instructions: instructions ?? this.instructions,
      runs: runs is String? ? runs : this.runs,
      days: days is String? ? days : this.days,
      times: times is _is.UndefinedSentinel
          ? this.times?.map((e0) => e0).toList()
          : times,
      clockOffset: clockOffset is int? ? clockOffset : this.clockOffset,
      nextAt: nextAt is _is.UndefinedSentinel ? this.nextAt : nextAt,
      active: active ?? this.active,
      startsFresh: startsFresh is bool? ? startsFresh : this.startsFresh,
      cron: cron is String? ? cron : this.cron,
      dueAt: dueAt is _is.UndefinedSentinel ? this.dueAt : dueAt,
      startedFresh: startedFresh is bool? ? startedFresh : this.startedFresh,
      deletedAt: deletedAt is _is.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
    );
  }
}

class RoutineUpdateTable extends _is.UpdateTable<RoutineTable> {
  RoutineUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> instructions(String value) => _is.ColumnValue(
    table.instructions,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> nextAt(DateTime? value) =>
      _is.ColumnValue(
        table.nextAt,
        value,
      );

  _is.ColumnValue<bool, bool> active(bool value) => _is.ColumnValue(
    table.active,
    value,
  );

  _is.ColumnValue<bool, bool> startsFresh(bool? value) => _is.ColumnValue(
    table.startsFresh,
    value,
  );

  _is.ColumnValue<String, String> cron(String? value) => _is.ColumnValue(
    table.cron,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> dueAt(DateTime? value) => _is.ColumnValue(
    table.dueAt,
    value,
  );

  _is.ColumnValue<bool, bool> startedFresh(bool? value) => _is.ColumnValue(
    table.startedFresh,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> deletedAt(DateTime? value) =>
      _is.ColumnValue(
        table.deletedAt,
        value,
      );
}

class RoutineTable extends _is.Table<int?> {
  RoutineTable({super.tableRelation}) : super(tableName: 'routine') {
    updateTable = RoutineUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    instructions = _is.ColumnString(
      'instructions',
      this,
    );
    nextAt = _is.ColumnDateTime(
      'nextAt',
      this,
    );
    active = _is.ColumnBool(
      'active',
      this,
    );
    startsFresh = _is.ColumnBool(
      'startsFresh',
      this,
    );
    cron = _is.ColumnString(
      'cron',
      this,
    );
    dueAt = _is.ColumnDateTime(
      'dueAt',
      this,
    );
    startedFresh = _is.ColumnBool(
      'startedFresh',
      this,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
      this,
    );
  }

  late final RoutineUpdateTable updateTable;

  /// The chat whose agent set it, which its runs open turns in: it goes
  /// with the chat, stops while it's archived, and stays through a fresh
  /// start and a move to another agent.
  late final _is.ColumnInt chatId;

  /// Its name, which names it in its chat's thread, its lists and its
  /// agent's calls: one routine's in its chat, and never changed.
  late final _is.ColumnString name;

  /// What its agent gets at each run, whole, in Markdown.
  late final _is.ColumnString instructions;

  /// When it runs next, in UTC; null while it's off.
  late final _is.ColumnDateTime nextAt;

  /// Whether it's on: its switch.
  late final _is.ColumnBool active;

  /// Whether each of its runs starts its chat fresh first, as its agent
  /// set it with `--fresh` (S705): a run then reads its own instructions,
  /// and not the whole conversation. A run goes on in the conversation where
  /// a fresh start would end what its agent left running. Null for one whose
  /// runs all do, and from a server before it.
  late final _is.ColumnBool startsFresh;

  /// Its five cron fields, as its agent wrote them, read on the PC's
  /// clock.
  late final _is.ColumnString cron;

  /// The latest of its times that came and wasn't told its agent yet, in
  /// UTC: its run is owed, once, however many came meanwhile. Null for
  /// none.
  late final _is.ColumnDateTime dueAt;

  /// Whether its chat started fresh for the run it owes, which goes in
  /// next; null for none, and with no run owed.
  late final _is.ColumnBool startedFresh;

  /// When it was deleted, kept a while for Undo; null for one that
  /// stands.
  late final _is.ColumnDateTime deletedAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    name,
    instructions,
    nextAt,
    active,
    startsFresh,
    cron,
    dueAt,
    startedFresh,
    deletedAt,
  ];
}

class RoutineInclude extends _is.IncludeObject {
  RoutineInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Routine.t;
}

class RoutineIncludeList extends _is.IncludeList {
  RoutineIncludeList._({
    _is.WhereExpressionBuilder<RoutineTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Routine.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Routine.t;
}

class RoutineRepository {
  const RoutineRepository._();

  /// Returns a list of [Routine]s matching the given query parameters.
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
  Future<List<Routine>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Routine>(
      where: where?.call(Routine.t),
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Routine]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Routine.t`.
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
  _ida.Stream<List<Routine>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Routine>(
      where: where?.call(Routine.t),
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Routine] matching the given query parameters.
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
  Future<Routine?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineTable>? where,
    int? offset,
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Routine>(
      where: where?.call(Routine.t),
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Routine] by its [id] or null if no such row exists.
  Future<Routine?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Routine>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Routine]s in the list and returns the inserted rows.
  ///
  /// The returned [Routine]s will have their `id` fields set.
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
  Future<List<Routine>> insert(
    _is.DatabaseSession session,
    List<Routine> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Routine>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Routine] and returns the inserted row.
  ///
  /// The returned [Routine] will have its `id` field set.
  Future<Routine> insertRow(
    _is.DatabaseSession session,
    Routine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Routine>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Routine]s in the list and returns the resulting rows.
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
  /// The returned [Routine]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Routine>> upsert(
    _is.DatabaseSession session,
    List<Routine> rows, {
    required _is.ColumnSelections<RoutineTable> conflictColumns,
    _is.ColumnSelections<RoutineTable>? updateColumns,
    _is.WhereExpressionBuilder<RoutineTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Routine>(
      rows,
      conflictColumns: conflictColumns(Routine.t),
      updateColumns: updateColumns?.call(Routine.t),
      updateWhere: updateWhere?.call(Routine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Routine] and returns the resulting row.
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
  /// The returned [Routine] will have its `id` field set.
  Future<Routine?> upsertRow(
    _is.DatabaseSession session,
    Routine row, {
    required _is.ColumnSelections<RoutineTable> conflictColumns,
    _is.ColumnSelections<RoutineTable>? updateColumns,
    _is.WhereExpressionBuilder<RoutineTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Routine>(
      row,
      conflictColumns: conflictColumns(Routine.t),
      updateColumns: updateColumns?.call(Routine.t),
      updateWhere: updateWhere?.call(Routine.t),
      transaction: transaction,
    );
  }

  /// Updates all [Routine]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Routine>> update(
    _is.DatabaseSession session,
    List<Routine> rows, {
    _is.ColumnSelections<RoutineTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Routine>(
      rows,
      columns: columns?.call(Routine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Routine]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Routine> updateRow(
    _is.DatabaseSession session,
    Routine row, {
    _is.ColumnSelections<RoutineTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Routine>(
      row,
      columns: columns?.call(Routine.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Routine] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Routine?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<RoutineUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Routine>(
      id,
      columnValues: columnValues(Routine.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Routine]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Routine>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<RoutineUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<RoutineTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Routine>(
      columnValues: columnValues(Routine.t.updateTable),
      where: where(Routine.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Routine]s in the list and returns the deleted rows.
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
  Future<List<Routine>> delete(
    _is.DatabaseSession session,
    List<Routine> rows, {
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Routine>(
      rows,
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Routine].
  Future<Routine> deleteRow(
    _is.DatabaseSession session,
    Routine row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Routine>(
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
  Future<List<Routine>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RoutineTable> where,
    _is.OrderByBuilder<RoutineTable>? orderBy,
    _is.OrderByListBuilder<RoutineTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Routine>(
      where: where(Routine.t),
      orderBy: orderBy?.call(Routine.t),
      orderByList: orderByList?.call(Routine.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RoutineTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Routine>(
      where: where?.call(Routine.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Routine] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RoutineTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Routine>(
      where: where(Routine.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
