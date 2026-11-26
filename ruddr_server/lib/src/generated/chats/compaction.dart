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
import '../transcripts/compaction_cause.dart' as _i2r63wp3;

/// A compaction a chat's record typed (SPEC §22; compaction.md, One path):
/// its history, which only the record's store writes, from the record, as
/// its `/compact` is handed to hc and as it ends. Nothing reads it for where
/// a compaction stands, which is its record's alone: its line takes its
/// cause from it, and a Not seen one shows as its own line. A row with no
/// content.
abstract class Compaction
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Compaction._({
    this.id,
    required this.chatId,
    required this.cause,
    required this.at,
    this.unit,
    this.focus,
    this.seen,
    this.endedAt,
    this.rec,
  });

  factory Compaction({
    int? id,
    required int chatId,
    required _i2r63wp3.CompactionCause cause,
    required DateTime at,
    String? unit,
    String? focus,
    bool? seen,
    DateTime? endedAt,
    int? rec,
  }) = _CompactionImpl;

  factory Compaction.fromJson(Map<String, dynamic> jsonSerialization) {
    return Compaction(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      cause: _i2r63wp3.CompactionCause.fromJson(
        (jsonSerialization['cause'] as String),
      ),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      unit: jsonSerialization['unit'] as String?,
      focus: jsonSerialization['focus'] as String?,
      seen: jsonSerialization['seen'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['seen']),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
      rec: jsonSerialization['rec'] as int?,
    );
  }

  static final t = CompactionTable();

  static const db = CompactionRepository._();

  @override
  int? id;

  int chatId;

  /// Its first ask's: its line's.
  _i2r63wp3.CompactionCause cause;

  /// When its `/compact` was handed to hc: its line, and that line's cause,
  /// go by it.
  DateTime at;

  /// The unit its first ask compacted for, as `S163`; null for another.
  String? unit;

  /// Its first ask's focus, its coordinator's; null for none.
  String? focus;

  /// How it ended: true on its proof, false when it wasn't seen within its
  /// limit (compaction-path/p2 A); null while it's open.
  bool? seen;

  /// When it ended; null while it's open.
  DateTime? endedAt;

  /// Its record's compaction's id, which its record's next stores find it
  /// by; null for one from before S190.
  int? rec;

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
    String? unit,
    String? focus,
    bool? seen,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    int? rec,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Compaction',
      if (id != null) 'id': id,
      'chatId': chatId,
      'cause': cause.toJson(),
      'at': at.toJson(),
      if (unit != null) 'unit': unit,
      if (focus != null) 'focus': focus,
      if (seen != null) 'seen': seen,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
      if (rec != null) 'rec': rec,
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
      if (unit != null) 'unit': unit,
      if (focus != null) 'focus': focus,
      if (seen != null) 'seen': seen,
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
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
    String? unit,
    String? focus,
    bool? seen,
    DateTime? endedAt,
    int? rec,
  }) : super._(
         id: id,
         chatId: chatId,
         cause: cause,
         at: at,
         unit: unit,
         focus: focus,
         seen: seen,
         endedAt: endedAt,
         rec: rec,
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
    Object? unit = _Undefined,
    Object? focus = _Undefined,
    Object? seen = _Undefined,
    DateTime? endedAt = const _is.$UndefinedDateTime(),
    Object? rec = _Undefined,
  }) {
    return Compaction(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      cause: cause ?? this.cause,
      at: at ?? this.at,
      unit: unit is String? ? unit : this.unit,
      focus: focus is String? ? focus : this.focus,
      seen: seen is bool? ? seen : this.seen,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
      rec: rec is int? ? rec : this.rec,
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

  _is.ColumnValue<String, String> unit(String? value) => _is.ColumnValue(
    table.unit,
    value,
  );

  _is.ColumnValue<String, String> focus(String? value) => _is.ColumnValue(
    table.focus,
    value,
  );

  _is.ColumnValue<bool, bool> seen(bool? value) => _is.ColumnValue(
    table.seen,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );

  _is.ColumnValue<int, int> rec(int? value) => _is.ColumnValue(
    table.rec,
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
    unit = _is.ColumnString(
      'unit',
      this,
    );
    focus = _is.ColumnString(
      'focus',
      this,
    );
    seen = _is.ColumnBool(
      'seen',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
    rec = _is.ColumnInt(
      'rec',
      this,
    );
  }

  late final CompactionUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// Its first ask's: its line's.
  late final _is.ColumnEnum<_i2r63wp3.CompactionCause> cause;

  /// When its `/compact` was handed to hc: its line, and that line's cause,
  /// go by it.
  late final _is.ColumnDateTime at;

  /// The unit its first ask compacted for, as `S163`; null for another.
  late final _is.ColumnString unit;

  /// Its first ask's focus, its coordinator's; null for none.
  late final _is.ColumnString focus;

  /// How it ended: true on its proof, false when it wasn't seen within its
  /// limit (compaction-path/p2 A); null while it's open.
  late final _is.ColumnBool seen;

  /// When it ended; null while it's open.
  late final _is.ColumnDateTime endedAt;

  /// Its record's compaction's id, which its record's next stores find it
  /// by; null for one from before S190.
  late final _is.ColumnInt rec;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    cause,
    at,
    unit,
    focus,
    seen,
    endedAt,
    rec,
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
