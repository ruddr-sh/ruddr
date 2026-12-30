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
import '../machine/disk_trouble_kind.dart' as _il4jk1ms;

/// A time your PC's disk took no writes, or had little left (S749;
/// loading.md, A disk that takes no writes). One that took no writes is
/// written once it's over, as nothing could be before; one with little left
/// as it begins, so a restart calls your phone no second time.
abstract class DiskOutage
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  DiskOutage._({
    this.id,
    required this.kind,
    required this.since,
    this.until,
    this.drive,
    required this.chatIds,
    this.pushedTo,
  });

  factory DiskOutage({
    int? id,
    required _il4jk1ms.DiskTroubleKind kind,
    required DateTime since,
    DateTime? until,
    String? drive,
    required List<int> chatIds,
    List<int>? pushedTo,
  }) = _DiskOutageImpl;

  factory DiskOutage.fromJson(Map<String, dynamic> jsonSerialization) {
    return DiskOutage(
      id: jsonSerialization['id'] as int?,
      kind: _il4jk1ms.DiskTroubleKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      since: _is.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      until: jsonSerialization['until'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['until']),
      drive: jsonSerialization['drive'] as String?,
      chatIds: _i9eg9cwp.Protocol().deserialize<List<int>>(
        jsonSerialization['chatIds'],
      ),
      pushedTo: jsonSerialization['pushedTo'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<int>>(
              jsonSerialization['pushedTo'],
            ),
    );
  }

  static final t = DiskOutageTable();

  static const db = DiskOutageRepository._();

  @override
  int? id;

  _il4jk1ms.DiskTroubleKind kind;

  DateTime since;

  /// When it was over; null while it lasts.
  DateTime? until;

  /// The drive that had little left, as its system names it, "C:" (S920):
  /// it's over once your agents' work stands on another. Null for one that
  /// took no writes, for a disk with no name, and in a row from before S920.
  String? drive;

  /// The chats something was lost in, each of which says from when to when.
  List<int> chatIds;

  /// The devices your phone's call reached, by their `device` rows' ids,
  /// until its gone went to them; null for none.
  List<int>? pushedTo;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [DiskOutage]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  DiskOutage copyWith({
    int? id,
    _il4jk1ms.DiskTroubleKind? kind,
    DateTime? since,
    DateTime? until = const _is.$UndefinedDateTime(),
    String? drive,
    List<int>? chatIds,
    List<int>? pushedTo = const _is.$UndefinedList<int>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DiskOutage',
      if (id != null) 'id': id,
      'kind': kind.toJson(),
      'since': since.toJson(),
      if (until != null) 'until': until?.toJson(),
      if (drive != null) 'drive': drive,
      'chatIds': chatIds.toJson(),
      if (pushedTo != null) 'pushedTo': pushedTo?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static DiskOutageInclude include() {
    return DiskOutageInclude._();
  }

  static DiskOutageIncludeList includeList({
    _is.WhereExpressionBuilder<DiskOutageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    DiskOutageInclude? include,
  }) {
    return DiskOutageIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DiskOutageImpl extends DiskOutage {
  _DiskOutageImpl({
    int? id,
    required _il4jk1ms.DiskTroubleKind kind,
    required DateTime since,
    DateTime? until,
    String? drive,
    required List<int> chatIds,
    List<int>? pushedTo,
  }) : super._(
         id: id,
         kind: kind,
         since: since,
         until: until,
         drive: drive,
         chatIds: chatIds,
         pushedTo: pushedTo,
       );

  /// Returns a shallow copy of this [DiskOutage]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  DiskOutage copyWith({
    Object? id = _Undefined,
    _il4jk1ms.DiskTroubleKind? kind,
    DateTime? since,
    DateTime? until = const _is.$UndefinedDateTime(),
    Object? drive = _Undefined,
    List<int>? chatIds,
    List<int>? pushedTo = const _is.$UndefinedList<int>(),
  }) {
    return DiskOutage(
      id: id is int? ? id : this.id,
      kind: kind ?? this.kind,
      since: since ?? this.since,
      until: until is _is.UndefinedSentinel ? this.until : until,
      drive: drive is String? ? drive : this.drive,
      chatIds: chatIds ?? this.chatIds.map((e0) => e0).toList(),
      pushedTo: pushedTo is _is.UndefinedSentinel
          ? this.pushedTo?.map((e0) => e0).toList()
          : pushedTo,
    );
  }
}

class DiskOutageUpdateTable extends _is.UpdateTable<DiskOutageTable> {
  DiskOutageUpdateTable(super.table);

  _is.ColumnValue<_il4jk1ms.DiskTroubleKind, _il4jk1ms.DiskTroubleKind> kind(
    _il4jk1ms.DiskTroubleKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> since(DateTime value) => _is.ColumnValue(
    table.since,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> until(DateTime? value) => _is.ColumnValue(
    table.until,
    value,
  );

  _is.ColumnValue<String, String> drive(String? value) => _is.ColumnValue(
    table.drive,
    value,
  );

  _is.ColumnValue<List<int>, List<int>> chatIds(List<int> value) =>
      _is.ColumnValue(
        table.chatIds,
        value,
      );

  _is.ColumnValue<List<int>, List<int>> pushedTo(List<int>? value) =>
      _is.ColumnValue(
        table.pushedTo,
        value,
      );
}

class DiskOutageTable extends _is.Table<int?> {
  DiskOutageTable({super.tableRelation}) : super(tableName: 'disk_outage') {
    updateTable = DiskOutageUpdateTable(this);
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    since = _is.ColumnDateTime(
      'since',
      this,
    );
    until = _is.ColumnDateTime(
      'until',
      this,
    );
    drive = _is.ColumnString(
      'drive',
      this,
    );
    chatIds = _is.ColumnSerializable<List<int>>(
      'chatIds',
      this,
    );
    pushedTo = _is.ColumnSerializable<List<int>>(
      'pushedTo',
      this,
    );
  }

  late final DiskOutageUpdateTable updateTable;

  late final _is.ColumnEnum<_il4jk1ms.DiskTroubleKind> kind;

  late final _is.ColumnDateTime since;

  /// When it was over; null while it lasts.
  late final _is.ColumnDateTime until;

  /// The drive that had little left, as its system names it, "C:" (S920):
  /// it's over once your agents' work stands on another. Null for one that
  /// took no writes, for a disk with no name, and in a row from before S920.
  late final _is.ColumnString drive;

  /// The chats something was lost in, each of which says from when to when.
  late final _is.ColumnSerializable<List<int>> chatIds;

  /// The devices your phone's call reached, by their `device` rows' ids,
  /// until its gone went to them; null for none.
  late final _is.ColumnSerializable<List<int>> pushedTo;

  @override
  List<_is.Column> get columns => [
    id,
    kind,
    since,
    until,
    drive,
    chatIds,
    pushedTo,
  ];
}

class DiskOutageInclude extends _is.IncludeObject {
  DiskOutageInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => DiskOutage.t;
}

class DiskOutageIncludeList extends _is.IncludeList {
  DiskOutageIncludeList._({
    _is.WhereExpressionBuilder<DiskOutageTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(DiskOutage.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => DiskOutage.t;
}

class DiskOutageRepository {
  const DiskOutageRepository._();

  /// Returns a list of [DiskOutage]s matching the given query parameters.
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
  Future<List<DiskOutage>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DiskOutageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<DiskOutage>(
      where: where?.call(DiskOutage.t),
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [DiskOutage]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `DiskOutage.t`.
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
  _ida.Stream<List<DiskOutage>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DiskOutageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<DiskOutage>(
      where: where?.call(DiskOutage.t),
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [DiskOutage] matching the given query parameters.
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
  Future<DiskOutage?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DiskOutageTable>? where,
    int? offset,
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<DiskOutage>(
      where: where?.call(DiskOutage.t),
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [DiskOutage] by its [id] or null if no such row exists.
  Future<DiskOutage?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<DiskOutage>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [DiskOutage]s in the list and returns the inserted rows.
  ///
  /// The returned [DiskOutage]s will have their `id` fields set.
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
  Future<List<DiskOutage>> insert(
    _is.DatabaseSession session,
    List<DiskOutage> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<DiskOutage>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [DiskOutage] and returns the inserted row.
  ///
  /// The returned [DiskOutage] will have its `id` field set.
  Future<DiskOutage> insertRow(
    _is.DatabaseSession session,
    DiskOutage row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<DiskOutage>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [DiskOutage]s in the list and returns the resulting rows.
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
  /// The returned [DiskOutage]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<DiskOutage>> upsert(
    _is.DatabaseSession session,
    List<DiskOutage> rows, {
    required _is.ColumnSelections<DiskOutageTable> conflictColumns,
    _is.ColumnSelections<DiskOutageTable>? updateColumns,
    _is.WhereExpressionBuilder<DiskOutageTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<DiskOutage>(
      rows,
      conflictColumns: conflictColumns(DiskOutage.t),
      updateColumns: updateColumns?.call(DiskOutage.t),
      updateWhere: updateWhere?.call(DiskOutage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [DiskOutage] and returns the resulting row.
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
  /// The returned [DiskOutage] will have its `id` field set.
  Future<DiskOutage?> upsertRow(
    _is.DatabaseSession session,
    DiskOutage row, {
    required _is.ColumnSelections<DiskOutageTable> conflictColumns,
    _is.ColumnSelections<DiskOutageTable>? updateColumns,
    _is.WhereExpressionBuilder<DiskOutageTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<DiskOutage>(
      row,
      conflictColumns: conflictColumns(DiskOutage.t),
      updateColumns: updateColumns?.call(DiskOutage.t),
      updateWhere: updateWhere?.call(DiskOutage.t),
      transaction: transaction,
    );
  }

  /// Updates all [DiskOutage]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<DiskOutage>> update(
    _is.DatabaseSession session,
    List<DiskOutage> rows, {
    _is.ColumnSelections<DiskOutageTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<DiskOutage>(
      rows,
      columns: columns?.call(DiskOutage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [DiskOutage]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<DiskOutage> updateRow(
    _is.DatabaseSession session,
    DiskOutage row, {
    _is.ColumnSelections<DiskOutageTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<DiskOutage>(
      row,
      columns: columns?.call(DiskOutage.t),
      transaction: transaction,
    );
  }

  /// Updates a single [DiskOutage] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<DiskOutage?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<DiskOutageUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<DiskOutage>(
      id,
      columnValues: columnValues(DiskOutage.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [DiskOutage]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<DiskOutage>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<DiskOutageUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<DiskOutageTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<DiskOutage>(
      columnValues: columnValues(DiskOutage.t.updateTable),
      where: where(DiskOutage.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [DiskOutage]s in the list and returns the deleted rows.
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
  Future<List<DiskOutage>> delete(
    _is.DatabaseSession session,
    List<DiskOutage> rows, {
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<DiskOutage>(
      rows,
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [DiskOutage].
  Future<DiskOutage> deleteRow(
    _is.DatabaseSession session,
    DiskOutage row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<DiskOutage>(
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
  Future<List<DiskOutage>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<DiskOutageTable> where,
    _is.OrderByBuilder<DiskOutageTable>? orderBy,
    _is.OrderByListBuilder<DiskOutageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<DiskOutage>(
      where: where(DiskOutage.t),
      orderBy: orderBy?.call(DiskOutage.t),
      orderByList: orderByList?.call(DiskOutage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<DiskOutageTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<DiskOutage>(
      where: where?.call(DiskOutage.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [DiskOutage] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<DiskOutageTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<DiskOutage>(
      where: where(DiskOutage.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
