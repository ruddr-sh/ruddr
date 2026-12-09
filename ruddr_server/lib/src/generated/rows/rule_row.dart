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
import '../rows/rule_row_status.dart' as _i52hu2h8;

/// A settled rule as a row (S372; checks.md, 1 · A settled rule stays
/// open until it's built, and 3 · A rule for every place is checked in
/// each): its doc, section and rule in a few words, its place where the
/// rule names several, the decision it comes from, where it stands, the
/// unit that builds it and its evidence, kept by Ruddr per project. The
/// navigator writes it as a page settles and its doc is written, a brief
/// names it in its `Builds:` line, a land marks it landed, and the
/// navigator marks it built, a gap or changed on purpose. Rows stay: a
/// number is never given twice in a doc.
abstract class RuleRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  RuleRow._({
    this.id,
    required this.projectId,
    required this.doc,
    required this.number,
    required this.section,
    required this.rule,
    this.place,
    this.decision,
    required this.status,
    this.unit,
    this.coordinatorChatId,
    this.commit,
    this.evidence,
    required this.addedAt,
    this.toldAt,
  });

  factory RuleRow({
    int? id,
    required int projectId,
    required String doc,
    required int number,
    required String section,
    required String rule,
    String? place,
    String? decision,
    required _i52hu2h8.RuleRowStatus status,
    String? unit,
    int? coordinatorChatId,
    String? commit,
    String? evidence,
    required DateTime addedAt,
    DateTime? toldAt,
  }) = _RuleRowImpl;

  factory RuleRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return RuleRow(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      doc: jsonSerialization['doc'] as String,
      number: jsonSerialization['number'] as int,
      section: jsonSerialization['section'] as String,
      rule: jsonSerialization['rule'] as String,
      place: jsonSerialization['place'] as String?,
      decision: jsonSerialization['decision'] as String?,
      status: _i52hu2h8.RuleRowStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      unit: jsonSerialization['unit'] as String?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
      commit: jsonSerialization['commit'] as String?,
      evidence: jsonSerialization['evidence'] as String?,
      addedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['addedAt']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
    );
  }

  static final t = RuleRowTable();

  static const db = RuleRowRepository._();

  @override
  int? id;

  /// Its place, as a decision's ([ChatPlace.place]): its team's project's
  /// id, or, for a team in no project, its coordinator's chat's id
  /// negated.
  int projectId;

  /// Its doc, as `state.md`.
  String doc;

  /// Its number in its doc, from 1 in the order its rows were written: its
  /// id is `<doc>#<number>`, as `state.md#12`.
  int number;

  /// Its section in its doc; empty for none.
  String section;

  /// The rule, in a few words.
  String rule;

  /// Its place where the rule names several, a row each (checks.md, 3):
  /// a device, an agent, a way in, or the server's half or the app's;
  /// null for none.
  String? place;

  /// The decision it comes from, as written, its id first, as
  /// `state-r3/p1 A`; null for none.
  String? decision;

  _i52hu2h8.RuleRowStatus status;

  /// The unit whose brief named it last in its `Builds:` line, by its
  /// name in [coordinatorChatId]'s team; null for none.
  String? unit;

  /// The coordinator who hears of it (S372; checks.md, 1): that of the
  /// team whose unit named it last, else of the one that wrote it; null
  /// once its chat is deleted.
  int? coordinatorChatId;

  /// The commit its unit landed as, as `1a2b3c4`; null before its land,
  /// or for a land that named none.
  String? commit;

  /// Built, a gap or changed on purpose: what shows it, a file:line, a
  /// capture, or the later decision or doc that changed it.
  String? evidence;

  DateTime addedAt;

  /// When its coordinator heard of it as it stands, open a day after its
  /// decision settled or a gap, so it hears once; null while it hasn't,
  /// and again once it stands otherwise.
  DateTime? toldAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [RuleRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  RuleRow copyWith({
    int? id,
    int? projectId,
    String? doc,
    int? number,
    String? section,
    String? rule,
    String? place,
    String? decision,
    _i52hu2h8.RuleRowStatus? status,
    String? unit,
    int? coordinatorChatId,
    String? commit,
    String? evidence,
    DateTime? addedAt,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RuleRow',
      if (id != null) 'id': id,
      'projectId': projectId,
      'doc': doc,
      'number': number,
      'section': section,
      'rule': rule,
      if (place != null) 'place': place,
      if (decision != null) 'decision': decision,
      'status': status.toJson(),
      if (unit != null) 'unit': unit,
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (commit != null) 'commit': commit,
      if (evidence != null) 'evidence': evidence,
      'addedAt': addedAt.toJson(),
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static RuleRowInclude include() {
    return RuleRowInclude._();
  }

  static RuleRowIncludeList includeList({
    _is.WhereExpressionBuilder<RuleRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    RuleRowInclude? include,
  }) {
    return RuleRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RuleRowImpl extends RuleRow {
  _RuleRowImpl({
    int? id,
    required int projectId,
    required String doc,
    required int number,
    required String section,
    required String rule,
    String? place,
    String? decision,
    required _i52hu2h8.RuleRowStatus status,
    String? unit,
    int? coordinatorChatId,
    String? commit,
    String? evidence,
    required DateTime addedAt,
    DateTime? toldAt,
  }) : super._(
         id: id,
         projectId: projectId,
         doc: doc,
         number: number,
         section: section,
         rule: rule,
         place: place,
         decision: decision,
         status: status,
         unit: unit,
         coordinatorChatId: coordinatorChatId,
         commit: commit,
         evidence: evidence,
         addedAt: addedAt,
         toldAt: toldAt,
       );

  /// Returns a shallow copy of this [RuleRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  RuleRow copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? doc,
    int? number,
    String? section,
    String? rule,
    Object? place = _Undefined,
    Object? decision = _Undefined,
    _i52hu2h8.RuleRowStatus? status,
    Object? unit = _Undefined,
    Object? coordinatorChatId = _Undefined,
    Object? commit = _Undefined,
    Object? evidence = _Undefined,
    DateTime? addedAt,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
  }) {
    return RuleRow(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      doc: doc ?? this.doc,
      number: number ?? this.number,
      section: section ?? this.section,
      rule: rule ?? this.rule,
      place: place is String? ? place : this.place,
      decision: decision is String? ? decision : this.decision,
      status: status ?? this.status,
      unit: unit is String? ? unit : this.unit,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      commit: commit is String? ? commit : this.commit,
      evidence: evidence is String? ? evidence : this.evidence,
      addedAt: addedAt ?? this.addedAt,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
    );
  }
}

class RuleRowUpdateTable extends _is.UpdateTable<RuleRowTable> {
  RuleRowUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> doc(String value) => _is.ColumnValue(
    table.doc,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<String, String> section(String value) => _is.ColumnValue(
    table.section,
    value,
  );

  _is.ColumnValue<String, String> rule(String value) => _is.ColumnValue(
    table.rule,
    value,
  );

  _is.ColumnValue<String, String> place(String? value) => _is.ColumnValue(
    table.place,
    value,
  );

  _is.ColumnValue<String, String> decision(String? value) => _is.ColumnValue(
    table.decision,
    value,
  );

  _is.ColumnValue<_i52hu2h8.RuleRowStatus, _i52hu2h8.RuleRowStatus> status(
    _i52hu2h8.RuleRowStatus value,
  ) => _is.ColumnValue(
    table.status,
    value,
  );

  _is.ColumnValue<String, String> unit(String? value) => _is.ColumnValue(
    table.unit,
    value,
  );

  _is.ColumnValue<int, int> coordinatorChatId(int? value) => _is.ColumnValue(
    table.coordinatorChatId,
    value,
  );

  _is.ColumnValue<String, String> commit(String? value) => _is.ColumnValue(
    table.commit,
    value,
  );

  _is.ColumnValue<String, String> evidence(String? value) => _is.ColumnValue(
    table.evidence,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> addedAt(DateTime value) =>
      _is.ColumnValue(
        table.addedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );
}

class RuleRowTable extends _is.Table<int?> {
  RuleRowTable({super.tableRelation}) : super(tableName: 'rule_row') {
    updateTable = RuleRowUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    doc = _is.ColumnString(
      'doc',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    section = _is.ColumnString(
      'section',
      this,
    );
    rule = _is.ColumnString(
      'rule',
      this,
    );
    place = _is.ColumnString(
      'place',
      this,
    );
    decision = _is.ColumnString(
      'decision',
      this,
    );
    status = _is.ColumnEnum(
      'status',
      this,
      _is.EnumSerialization.byName,
    );
    unit = _is.ColumnString(
      'unit',
      this,
    );
    coordinatorChatId = _is.ColumnInt(
      'coordinatorChatId',
      this,
    );
    commit = _is.ColumnString(
      'commit',
      this,
    );
    evidence = _is.ColumnString(
      'evidence',
      this,
    );
    addedAt = _is.ColumnDateTime(
      'addedAt',
      this,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
  }

  late final RuleRowUpdateTable updateTable;

  /// Its place, as a decision's ([ChatPlace.place]): its team's project's
  /// id, or, for a team in no project, its coordinator's chat's id
  /// negated.
  late final _is.ColumnInt projectId;

  /// Its doc, as `state.md`.
  late final _is.ColumnString doc;

  /// Its number in its doc, from 1 in the order its rows were written: its
  /// id is `<doc>#<number>`, as `state.md#12`.
  late final _is.ColumnInt number;

  /// Its section in its doc; empty for none.
  late final _is.ColumnString section;

  /// The rule, in a few words.
  late final _is.ColumnString rule;

  /// Its place where the rule names several, a row each (checks.md, 3):
  /// a device, an agent, a way in, or the server's half or the app's;
  /// null for none.
  late final _is.ColumnString place;

  /// The decision it comes from, as written, its id first, as
  /// `state-r3/p1 A`; null for none.
  late final _is.ColumnString decision;

  late final _is.ColumnEnum<_i52hu2h8.RuleRowStatus> status;

  /// The unit whose brief named it last in its `Builds:` line, by its
  /// name in [coordinatorChatId]'s team; null for none.
  late final _is.ColumnString unit;

  /// The coordinator who hears of it (S372; checks.md, 1): that of the
  /// team whose unit named it last, else of the one that wrote it; null
  /// once its chat is deleted.
  late final _is.ColumnInt coordinatorChatId;

  /// The commit its unit landed as, as `1a2b3c4`; null before its land,
  /// or for a land that named none.
  late final _is.ColumnString commit;

  /// Built, a gap or changed on purpose: what shows it, a file:line, a
  /// capture, or the later decision or doc that changed it.
  late final _is.ColumnString evidence;

  late final _is.ColumnDateTime addedAt;

  /// When its coordinator heard of it as it stands, open a day after its
  /// decision settled or a gap, so it hears once; null while it hasn't,
  /// and again once it stands otherwise.
  late final _is.ColumnDateTime toldAt;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    doc,
    number,
    section,
    rule,
    place,
    decision,
    status,
    unit,
    coordinatorChatId,
    commit,
    evidence,
    addedAt,
    toldAt,
  ];
}

class RuleRowInclude extends _is.IncludeObject {
  RuleRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => RuleRow.t;
}

class RuleRowIncludeList extends _is.IncludeList {
  RuleRowIncludeList._({
    _is.WhereExpressionBuilder<RuleRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(RuleRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => RuleRow.t;
}

class RuleRowRepository {
  const RuleRowRepository._();

  /// Returns a list of [RuleRow]s matching the given query parameters.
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
  Future<List<RuleRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RuleRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<RuleRow>(
      where: where?.call(RuleRow.t),
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [RuleRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `RuleRow.t`.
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
  _ida.Stream<List<RuleRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RuleRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<RuleRow>(
      where: where?.call(RuleRow.t),
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [RuleRow] matching the given query parameters.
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
  Future<RuleRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RuleRowTable>? where,
    int? offset,
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<RuleRow>(
      where: where?.call(RuleRow.t),
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [RuleRow] by its [id] or null if no such row exists.
  Future<RuleRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<RuleRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [RuleRow]s in the list and returns the inserted rows.
  ///
  /// The returned [RuleRow]s will have their `id` fields set.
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
  Future<List<RuleRow>> insert(
    _is.DatabaseSession session,
    List<RuleRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<RuleRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [RuleRow] and returns the inserted row.
  ///
  /// The returned [RuleRow] will have its `id` field set.
  Future<RuleRow> insertRow(
    _is.DatabaseSession session,
    RuleRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<RuleRow>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [RuleRow]s in the list and returns the resulting rows.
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
  /// The returned [RuleRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RuleRow>> upsert(
    _is.DatabaseSession session,
    List<RuleRow> rows, {
    required _is.ColumnSelections<RuleRowTable> conflictColumns,
    _is.ColumnSelections<RuleRowTable>? updateColumns,
    _is.WhereExpressionBuilder<RuleRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<RuleRow>(
      rows,
      conflictColumns: conflictColumns(RuleRow.t),
      updateColumns: updateColumns?.call(RuleRow.t),
      updateWhere: updateWhere?.call(RuleRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [RuleRow] and returns the resulting row.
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
  /// The returned [RuleRow] will have its `id` field set.
  Future<RuleRow?> upsertRow(
    _is.DatabaseSession session,
    RuleRow row, {
    required _is.ColumnSelections<RuleRowTable> conflictColumns,
    _is.ColumnSelections<RuleRowTable>? updateColumns,
    _is.WhereExpressionBuilder<RuleRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<RuleRow>(
      row,
      conflictColumns: conflictColumns(RuleRow.t),
      updateColumns: updateColumns?.call(RuleRow.t),
      updateWhere: updateWhere?.call(RuleRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [RuleRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RuleRow>> update(
    _is.DatabaseSession session,
    List<RuleRow> rows, {
    _is.ColumnSelections<RuleRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<RuleRow>(
      rows,
      columns: columns?.call(RuleRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [RuleRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<RuleRow> updateRow(
    _is.DatabaseSession session,
    RuleRow row, {
    _is.ColumnSelections<RuleRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<RuleRow>(
      row,
      columns: columns?.call(RuleRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [RuleRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<RuleRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<RuleRowUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<RuleRow>(
      id,
      columnValues: columnValues(RuleRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [RuleRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<RuleRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<RuleRowUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<RuleRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<RuleRow>(
      columnValues: columnValues(RuleRow.t.updateTable),
      where: where(RuleRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [RuleRow]s in the list and returns the deleted rows.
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
  Future<List<RuleRow>> delete(
    _is.DatabaseSession session,
    List<RuleRow> rows, {
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<RuleRow>(
      rows,
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [RuleRow].
  Future<RuleRow> deleteRow(
    _is.DatabaseSession session,
    RuleRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<RuleRow>(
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
  Future<List<RuleRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RuleRowTable> where,
    _is.OrderByBuilder<RuleRowTable>? orderBy,
    _is.OrderByListBuilder<RuleRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<RuleRow>(
      where: where(RuleRow.t),
      orderBy: orderBy?.call(RuleRow.t),
      orderByList: orderByList?.call(RuleRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<RuleRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<RuleRow>(
      where: where?.call(RuleRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [RuleRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<RuleRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<RuleRow>(
      where: where(RuleRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
