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
import '../units/land_remade.dart' as _ixdqm1gk;

/// One entry of a land, as the reads of what landed find it (S597): by
/// the commit it made, as a review's read asks which units landed its
/// commits, or by its unit and patch, as `ruddr unit show` asks the patch
/// its land made again. Neither reads a land's whole row, whose place and
/// checks cost what the team's history holds. Kept with each write of its
/// land's row; as the units start, those of a land that a server from
/// before it wrote are made again from its row (S730).
abstract class LandEntryIndex
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  LandEntryIndex._({
    this.id,
    required this.landId,
    this.entry,
    this.unit,
    required this.patch,
    this.commit,
    this.remade,
  });

  factory LandEntryIndex({
    int? id,
    required int landId,
    int? entry,
    int? unit,
    required String patch,
    String? commit,
    _ixdqm1gk.LandRemade? remade,
  }) = _LandEntryIndexImpl;

  factory LandEntryIndex.fromJson(Map<String, dynamic> jsonSerialization) {
    return LandEntryIndex(
      id: jsonSerialization['id'] as int?,
      landId: jsonSerialization['landId'] as int,
      entry: jsonSerialization['entry'] as int?,
      unit: jsonSerialization['unit'] as int?,
      patch: jsonSerialization['patch'] as String,
      commit: jsonSerialization['commit'] as String?,
      remade: jsonSerialization['remade'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ixdqm1gk.LandRemade>(
              jsonSerialization['remade'],
            ),
    );
  }

  static final t = LandEntryIndexTable();

  static const db = LandEntryIndexRepository._();

  @override
  int? id;

  /// The land's row.
  int landId;

  /// Its place among its land's entries, from 0; null for a unit of a
  /// land from before S227, whose units landed as one commit, the land's.
  int? entry;

  /// The unit it lands; null for its coordinator's own commit.
  int? unit;

  /// The patch it lands, as its pass named it.
  String patch;

  /// The commit it made, once committed.
  String? commit;

  /// Its patch with its migration (S496) or its generated code (S759) made
  /// again over its land's tip.
  _ixdqm1gk.LandRemade? remade;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [LandEntryIndex]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  LandEntryIndex copyWith({
    int? id,
    int? landId,
    int? entry,
    int? unit,
    String? patch,
    String? commit,
    _ixdqm1gk.LandRemade? remade = const _UndefinedLandEntryIndex$remade(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LandEntryIndex',
      if (id != null) 'id': id,
      'landId': landId,
      if (entry != null) 'entry': entry,
      if (unit != null) 'unit': unit,
      'patch': patch,
      if (commit != null) 'commit': commit,
      if (remade != null) 'remade': remade?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static LandEntryIndexInclude include() {
    return LandEntryIndexInclude._();
  }

  static LandEntryIndexIncludeList includeList({
    _is.WhereExpressionBuilder<LandEntryIndexTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    LandEntryIndexInclude? include,
  }) {
    return LandEntryIndexIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedLandEntryIndex$remade extends _is.UndefinedSentinel
    implements _ixdqm1gk.LandRemade {
  const _UndefinedLandEntryIndex$remade();
}

class _LandEntryIndexImpl extends LandEntryIndex {
  _LandEntryIndexImpl({
    int? id,
    required int landId,
    int? entry,
    int? unit,
    required String patch,
    String? commit,
    _ixdqm1gk.LandRemade? remade,
  }) : super._(
         id: id,
         landId: landId,
         entry: entry,
         unit: unit,
         patch: patch,
         commit: commit,
         remade: remade,
       );

  /// Returns a shallow copy of this [LandEntryIndex]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  LandEntryIndex copyWith({
    Object? id = _Undefined,
    int? landId,
    Object? entry = _Undefined,
    Object? unit = _Undefined,
    String? patch,
    Object? commit = _Undefined,
    _ixdqm1gk.LandRemade? remade = const _UndefinedLandEntryIndex$remade(),
  }) {
    return LandEntryIndex(
      id: id is int? ? id : this.id,
      landId: landId ?? this.landId,
      entry: entry is int? ? entry : this.entry,
      unit: unit is int? ? unit : this.unit,
      patch: patch ?? this.patch,
      commit: commit is String? ? commit : this.commit,
      remade: remade is _is.UndefinedSentinel
          ? this.remade?.copyWith()
          : remade,
    );
  }
}

class LandEntryIndexUpdateTable extends _is.UpdateTable<LandEntryIndexTable> {
  LandEntryIndexUpdateTable(super.table);

  _is.ColumnValue<int, int> landId(int value) => _is.ColumnValue(
    table.landId,
    value,
  );

  _is.ColumnValue<int, int> entry(int? value) => _is.ColumnValue(
    table.entry,
    value,
  );

  _is.ColumnValue<int, int> unit(int? value) => _is.ColumnValue(
    table.unit,
    value,
  );

  _is.ColumnValue<String, String> patch(String value) => _is.ColumnValue(
    table.patch,
    value,
  );

  _is.ColumnValue<String, String> commit(String? value) => _is.ColumnValue(
    table.commit,
    value,
  );

  _is.ColumnValue<_ixdqm1gk.LandRemade, _ixdqm1gk.LandRemade> remade(
    _ixdqm1gk.LandRemade? value,
  ) => _is.ColumnValue(
    table.remade,
    value,
  );
}

class LandEntryIndexTable extends _is.Table<int?> {
  LandEntryIndexTable({super.tableRelation})
    : super(tableName: 'land_entry_index') {
    updateTable = LandEntryIndexUpdateTable(this);
    landId = _is.ColumnInt(
      'landId',
      this,
    );
    entry = _is.ColumnInt(
      'entry',
      this,
    );
    unit = _is.ColumnInt(
      'unit',
      this,
    );
    patch = _is.ColumnString(
      'patch',
      this,
    );
    commit = _is.ColumnString(
      'commit',
      this,
    );
    remade = _is.ColumnSerializable<_ixdqm1gk.LandRemade>(
      'remade',
      this,
    );
  }

  late final LandEntryIndexUpdateTable updateTable;

  /// The land's row.
  late final _is.ColumnInt landId;

  /// Its place among its land's entries, from 0; null for a unit of a
  /// land from before S227, whose units landed as one commit, the land's.
  late final _is.ColumnInt entry;

  /// The unit it lands; null for its coordinator's own commit.
  late final _is.ColumnInt unit;

  /// The patch it lands, as its pass named it.
  late final _is.ColumnString patch;

  /// The commit it made, once committed.
  late final _is.ColumnString commit;

  /// Its patch with its migration (S496) or its generated code (S759) made
  /// again over its land's tip.
  late final _is.ColumnSerializable<_ixdqm1gk.LandRemade> remade;

  @override
  List<_is.Column> get columns => [
    id,
    landId,
    entry,
    unit,
    patch,
    commit,
    remade,
  ];
}

class LandEntryIndexInclude extends _is.IncludeObject {
  LandEntryIndexInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => LandEntryIndex.t;
}

class LandEntryIndexIncludeList extends _is.IncludeList {
  LandEntryIndexIncludeList._({
    _is.WhereExpressionBuilder<LandEntryIndexTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(LandEntryIndex.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => LandEntryIndex.t;
}

class LandEntryIndexRepository {
  const LandEntryIndexRepository._();

  /// Returns a list of [LandEntryIndex]s matching the given query parameters.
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
  Future<List<LandEntryIndex>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<LandEntryIndexTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<LandEntryIndex>(
      where: where?.call(LandEntryIndex.t),
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [LandEntryIndex]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `LandEntryIndex.t`.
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
  _ida.Stream<List<LandEntryIndex>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<LandEntryIndexTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<LandEntryIndex>(
      where: where?.call(LandEntryIndex.t),
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [LandEntryIndex] matching the given query parameters.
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
  Future<LandEntryIndex?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<LandEntryIndexTable>? where,
    int? offset,
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<LandEntryIndex>(
      where: where?.call(LandEntryIndex.t),
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [LandEntryIndex] by its [id] or null if no such row exists.
  Future<LandEntryIndex?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<LandEntryIndex>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [LandEntryIndex]s in the list and returns the inserted rows.
  ///
  /// The returned [LandEntryIndex]s will have their `id` fields set.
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
  Future<List<LandEntryIndex>> insert(
    _is.DatabaseSession session,
    List<LandEntryIndex> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<LandEntryIndex>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [LandEntryIndex] and returns the inserted row.
  ///
  /// The returned [LandEntryIndex] will have its `id` field set.
  Future<LandEntryIndex> insertRow(
    _is.DatabaseSession session,
    LandEntryIndex row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<LandEntryIndex>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [LandEntryIndex]s in the list and returns the resulting rows.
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
  /// The returned [LandEntryIndex]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<LandEntryIndex>> upsert(
    _is.DatabaseSession session,
    List<LandEntryIndex> rows, {
    required _is.ColumnSelections<LandEntryIndexTable> conflictColumns,
    _is.ColumnSelections<LandEntryIndexTable>? updateColumns,
    _is.WhereExpressionBuilder<LandEntryIndexTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<LandEntryIndex>(
      rows,
      conflictColumns: conflictColumns(LandEntryIndex.t),
      updateColumns: updateColumns?.call(LandEntryIndex.t),
      updateWhere: updateWhere?.call(LandEntryIndex.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [LandEntryIndex] and returns the resulting row.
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
  /// The returned [LandEntryIndex] will have its `id` field set.
  Future<LandEntryIndex?> upsertRow(
    _is.DatabaseSession session,
    LandEntryIndex row, {
    required _is.ColumnSelections<LandEntryIndexTable> conflictColumns,
    _is.ColumnSelections<LandEntryIndexTable>? updateColumns,
    _is.WhereExpressionBuilder<LandEntryIndexTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<LandEntryIndex>(
      row,
      conflictColumns: conflictColumns(LandEntryIndex.t),
      updateColumns: updateColumns?.call(LandEntryIndex.t),
      updateWhere: updateWhere?.call(LandEntryIndex.t),
      transaction: transaction,
    );
  }

  /// Updates all [LandEntryIndex]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<LandEntryIndex>> update(
    _is.DatabaseSession session,
    List<LandEntryIndex> rows, {
    _is.ColumnSelections<LandEntryIndexTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<LandEntryIndex>(
      rows,
      columns: columns?.call(LandEntryIndex.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [LandEntryIndex]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<LandEntryIndex> updateRow(
    _is.DatabaseSession session,
    LandEntryIndex row, {
    _is.ColumnSelections<LandEntryIndexTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<LandEntryIndex>(
      row,
      columns: columns?.call(LandEntryIndex.t),
      transaction: transaction,
    );
  }

  /// Updates a single [LandEntryIndex] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<LandEntryIndex?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<LandEntryIndexUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<LandEntryIndex>(
      id,
      columnValues: columnValues(LandEntryIndex.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [LandEntryIndex]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<LandEntryIndex>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<LandEntryIndexUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<LandEntryIndexTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<LandEntryIndex>(
      columnValues: columnValues(LandEntryIndex.t.updateTable),
      where: where(LandEntryIndex.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [LandEntryIndex]s in the list and returns the deleted rows.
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
  Future<List<LandEntryIndex>> delete(
    _is.DatabaseSession session,
    List<LandEntryIndex> rows, {
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<LandEntryIndex>(
      rows,
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [LandEntryIndex].
  Future<LandEntryIndex> deleteRow(
    _is.DatabaseSession session,
    LandEntryIndex row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<LandEntryIndex>(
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
  Future<List<LandEntryIndex>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<LandEntryIndexTable> where,
    _is.OrderByBuilder<LandEntryIndexTable>? orderBy,
    _is.OrderByListBuilder<LandEntryIndexTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<LandEntryIndex>(
      where: where(LandEntryIndex.t),
      orderBy: orderBy?.call(LandEntryIndex.t),
      orderByList: orderByList?.call(LandEntryIndex.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<LandEntryIndexTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<LandEntryIndex>(
      where: where?.call(LandEntryIndex.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [LandEntryIndex] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<LandEntryIndexTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<LandEntryIndex>(
      where: where(LandEntryIndex.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
