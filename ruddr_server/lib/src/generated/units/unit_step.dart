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
import '../units/unit_step_kind.dart' as _iu6em1oa;

/// One step of a unit (S79), with its time: what `ruddr unit show` lists,
/// and what the state's items draw. A question, an answer, a done's note
/// and findings keep their text on the unit.
abstract class UnitStep
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  UnitStep._({
    this.id,
    required this.unitId,
    required this.at,
    required this.kind,
    required this.by,
    required this.round,
    this.text,
    this.patchSha,
    this.base,
    this.over,
  });

  factory UnitStep({
    int? id,
    required int unitId,
    required DateTime at,
    required _iu6em1oa.UnitStepKind kind,
    required String by,
    required int round,
    String? text,
    String? patchSha,
    String? base,
    List<String>? over,
  }) = _UnitStepImpl;

  factory UnitStep.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnitStep(
      id: jsonSerialization['id'] as int?,
      unitId: jsonSerialization['unitId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      kind: _iu6em1oa.UnitStepKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      by: jsonSerialization['by'] as String,
      round: jsonSerialization['round'] as int,
      text: jsonSerialization['text'] as String?,
      patchSha: jsonSerialization['patchSha'] as String?,
      base: jsonSerialization['base'] as String?,
      over: jsonSerialization['over'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['over'],
            ),
    );
  }

  static final t = UnitStepTable();

  static const db = UnitStepRepository._();

  @override
  int? id;

  int unitId;

  DateTime at;

  _iu6em1oa.UnitStepKind kind;

  /// Who took it: a member's name, or `coordinator`; `ruddr` for the
  /// server's own.
  String by;

  /// The unit's round then.
  int round;

  String? text;

  String? patchSha;

  /// A done's: the commit its patch was checked on as it was handed in,
  /// its place's HEAD then, where a team's review reads its round once
  /// HEAD moved on (S131); null for another step, and a done from before.
  String? base;

  /// A done's: the units it was checked over, the one on the branch
  /// first, each as `<unit>:<round>`, its round then (S131), and since
  /// S513 `:<sha256>`, that of the patch it was checked over then; null
  /// for another step, and a done from before.
  List<String>? over;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [UnitStep]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  UnitStep copyWith({
    int? id,
    int? unitId,
    DateTime? at,
    _iu6em1oa.UnitStepKind? kind,
    String? by,
    int? round,
    String? text,
    String? patchSha,
    String? base,
    List<String>? over = const _is.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnitStep',
      if (id != null) 'id': id,
      'unitId': unitId,
      'at': at.toJson(),
      'kind': kind.toJson(),
      'by': by,
      'round': round,
      if (text != null) 'text': text,
      if (patchSha != null) 'patchSha': patchSha,
      if (base != null) 'base': base,
      if (over != null) 'over': over?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UnitStep',
      if (id != null) 'id': id,
      'unitId': unitId,
      'at': at.toJson(),
      'kind': kind.toJson(),
      'by': by,
      'round': round,
      if (text != null) 'text': text,
      if (patchSha != null) 'patchSha': patchSha,
      if (base != null) 'base': base,
      if (over != null) 'over': over?.toJson(),
    };
  }

  static UnitStepInclude include() {
    return UnitStepInclude._();
  }

  static UnitStepIncludeList includeList({
    _is.WhereExpressionBuilder<UnitStepTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    UnitStepInclude? include,
  }) {
    return UnitStepIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UnitStepImpl extends UnitStep {
  _UnitStepImpl({
    int? id,
    required int unitId,
    required DateTime at,
    required _iu6em1oa.UnitStepKind kind,
    required String by,
    required int round,
    String? text,
    String? patchSha,
    String? base,
    List<String>? over,
  }) : super._(
         id: id,
         unitId: unitId,
         at: at,
         kind: kind,
         by: by,
         round: round,
         text: text,
         patchSha: patchSha,
         base: base,
         over: over,
       );

  /// Returns a shallow copy of this [UnitStep]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  UnitStep copyWith({
    Object? id = _Undefined,
    int? unitId,
    DateTime? at,
    _iu6em1oa.UnitStepKind? kind,
    String? by,
    int? round,
    Object? text = _Undefined,
    Object? patchSha = _Undefined,
    Object? base = _Undefined,
    List<String>? over = const _is.$UndefinedList<String>(),
  }) {
    return UnitStep(
      id: id is int? ? id : this.id,
      unitId: unitId ?? this.unitId,
      at: at ?? this.at,
      kind: kind ?? this.kind,
      by: by ?? this.by,
      round: round ?? this.round,
      text: text is String? ? text : this.text,
      patchSha: patchSha is String? ? patchSha : this.patchSha,
      base: base is String? ? base : this.base,
      over: over is _is.UndefinedSentinel
          ? this.over?.map((e0) => e0).toList()
          : over,
    );
  }
}

class UnitStepUpdateTable extends _is.UpdateTable<UnitStepTable> {
  UnitStepUpdateTable(super.table);

  _is.ColumnValue<int, int> unitId(int value) => _is.ColumnValue(
    table.unitId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<_iu6em1oa.UnitStepKind, _iu6em1oa.UnitStepKind> kind(
    _iu6em1oa.UnitStepKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<String, String> by(String value) => _is.ColumnValue(
    table.by,
    value,
  );

  _is.ColumnValue<int, int> round(int value) => _is.ColumnValue(
    table.round,
    value,
  );

  _is.ColumnValue<String, String> text(String? value) => _is.ColumnValue(
    table.text,
    value,
  );

  _is.ColumnValue<String, String> patchSha(String? value) => _is.ColumnValue(
    table.patchSha,
    value,
  );

  _is.ColumnValue<String, String> base(String? value) => _is.ColumnValue(
    table.base,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> over(List<String>? value) =>
      _is.ColumnValue(
        table.over,
        value,
      );
}

class UnitStepTable extends _is.Table<int?> {
  UnitStepTable({super.tableRelation}) : super(tableName: 'unit_step') {
    updateTable = UnitStepUpdateTable(this);
    unitId = _is.ColumnInt(
      'unitId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    by = _is.ColumnString(
      'by',
      this,
    );
    round = _is.ColumnInt(
      'round',
      this,
    );
    text = _is.ColumnString(
      'text',
      this,
    );
    patchSha = _is.ColumnString(
      'patchSha',
      this,
    );
    base = _is.ColumnString(
      'base',
      this,
    );
    over = _is.ColumnSerializable<List<String>>(
      'over',
      this,
    );
  }

  late final UnitStepUpdateTable updateTable;

  late final _is.ColumnInt unitId;

  late final _is.ColumnDateTime at;

  late final _is.ColumnEnum<_iu6em1oa.UnitStepKind> kind;

  /// Who took it: a member's name, or `coordinator`; `ruddr` for the
  /// server's own.
  late final _is.ColumnString by;

  /// The unit's round then.
  late final _is.ColumnInt round;

  late final _is.ColumnString text;

  late final _is.ColumnString patchSha;

  /// A done's: the commit its patch was checked on as it was handed in,
  /// its place's HEAD then, where a team's review reads its round once
  /// HEAD moved on (S131); null for another step, and a done from before.
  late final _is.ColumnString base;

  /// A done's: the units it was checked over, the one on the branch
  /// first, each as `<unit>:<round>`, its round then (S131), and since
  /// S513 `:<sha256>`, that of the patch it was checked over then; null
  /// for another step, and a done from before.
  late final _is.ColumnSerializable<List<String>> over;

  @override
  List<_is.Column> get columns => [
    id,
    unitId,
    at,
    kind,
    by,
    round,
    text,
    patchSha,
    base,
    over,
  ];
}

class UnitStepInclude extends _is.IncludeObject {
  UnitStepInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => UnitStep.t;
}

class UnitStepIncludeList extends _is.IncludeList {
  UnitStepIncludeList._({
    _is.WhereExpressionBuilder<UnitStepTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(UnitStep.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => UnitStep.t;
}

class UnitStepRepository {
  const UnitStepRepository._();

  /// Returns a list of [UnitStep]s matching the given query parameters.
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
  Future<List<UnitStep>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitStepTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<UnitStep>(
      where: where?.call(UnitStep.t),
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [UnitStep]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `UnitStep.t`.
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
  _ida.Stream<List<UnitStep>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitStepTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<UnitStep>(
      where: where?.call(UnitStep.t),
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [UnitStep] matching the given query parameters.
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
  Future<UnitStep?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitStepTable>? where,
    int? offset,
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<UnitStep>(
      where: where?.call(UnitStep.t),
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [UnitStep] by its [id] or null if no such row exists.
  Future<UnitStep?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<UnitStep>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [UnitStep]s in the list and returns the inserted rows.
  ///
  /// The returned [UnitStep]s will have their `id` fields set.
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
  Future<List<UnitStep>> insert(
    _is.DatabaseSession session,
    List<UnitStep> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<UnitStep>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [UnitStep] and returns the inserted row.
  ///
  /// The returned [UnitStep] will have its `id` field set.
  Future<UnitStep> insertRow(
    _is.DatabaseSession session,
    UnitStep row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<UnitStep>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [UnitStep]s in the list and returns the resulting rows.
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
  /// The returned [UnitStep]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitStep>> upsert(
    _is.DatabaseSession session,
    List<UnitStep> rows, {
    required _is.ColumnSelections<UnitStepTable> conflictColumns,
    _is.ColumnSelections<UnitStepTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitStepTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<UnitStep>(
      rows,
      conflictColumns: conflictColumns(UnitStep.t),
      updateColumns: updateColumns?.call(UnitStep.t),
      updateWhere: updateWhere?.call(UnitStep.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [UnitStep] and returns the resulting row.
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
  /// The returned [UnitStep] will have its `id` field set.
  Future<UnitStep?> upsertRow(
    _is.DatabaseSession session,
    UnitStep row, {
    required _is.ColumnSelections<UnitStepTable> conflictColumns,
    _is.ColumnSelections<UnitStepTable>? updateColumns,
    _is.WhereExpressionBuilder<UnitStepTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<UnitStep>(
      row,
      conflictColumns: conflictColumns(UnitStep.t),
      updateColumns: updateColumns?.call(UnitStep.t),
      updateWhere: updateWhere?.call(UnitStep.t),
      transaction: transaction,
    );
  }

  /// Updates all [UnitStep]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitStep>> update(
    _is.DatabaseSession session,
    List<UnitStep> rows, {
    _is.ColumnSelections<UnitStepTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<UnitStep>(
      rows,
      columns: columns?.call(UnitStep.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [UnitStep]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<UnitStep> updateRow(
    _is.DatabaseSession session,
    UnitStep row, {
    _is.ColumnSelections<UnitStepTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<UnitStep>(
      row,
      columns: columns?.call(UnitStep.t),
      transaction: transaction,
    );
  }

  /// Updates a single [UnitStep] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<UnitStep?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<UnitStepUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<UnitStep>(
      id,
      columnValues: columnValues(UnitStep.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [UnitStep]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<UnitStep>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<UnitStepUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<UnitStepTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<UnitStep>(
      columnValues: columnValues(UnitStep.t.updateTable),
      where: where(UnitStep.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [UnitStep]s in the list and returns the deleted rows.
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
  Future<List<UnitStep>> delete(
    _is.DatabaseSession session,
    List<UnitStep> rows, {
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<UnitStep>(
      rows,
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [UnitStep].
  Future<UnitStep> deleteRow(
    _is.DatabaseSession session,
    UnitStep row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<UnitStep>(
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
  Future<List<UnitStep>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitStepTable> where,
    _is.OrderByBuilder<UnitStepTable>? orderBy,
    _is.OrderByListBuilder<UnitStepTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<UnitStep>(
      where: where(UnitStep.t),
      orderBy: orderBy?.call(UnitStep.t),
      orderByList: orderByList?.call(UnitStep.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<UnitStepTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<UnitStep>(
      where: where?.call(UnitStep.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [UnitStep] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<UnitStepTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<UnitStep>(
      where: where(UnitStep.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
