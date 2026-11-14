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
import '../pages/pages_style.dart' as _ingl0p8j;

/// The style your lists of pages take, kept as yours (S93; pages.md, One
/// style everywhere): one row for the desktop and one for the phone, each
/// written as you change it there; none while you haven't, a list.
abstract class PagesStyleChoice
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PagesStyleChoice._({
    this.id,
    required this.phone,
    required this.style,
  });

  factory PagesStyleChoice({
    int? id,
    required bool phone,
    required _ingl0p8j.PagesStyle style,
  }) = _PagesStyleChoiceImpl;

  factory PagesStyleChoice.fromJson(Map<String, dynamic> jsonSerialization) {
    return PagesStyleChoice(
      id: jsonSerialization['id'] as int?,
      phone: _is.BoolJsonExtension.fromJson(jsonSerialization['phone']),
      style: _ingl0p8j.PagesStyle.fromJson(
        (jsonSerialization['style'] as String),
      ),
    );
  }

  static final t = PagesStyleChoiceTable();

  static const db = PagesStyleChoiceRepository._();

  @override
  int? id;

  /// Whether it's the phone's, else the desktop's.
  bool phone;

  _ingl0p8j.PagesStyle style;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PagesStyleChoice]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PagesStyleChoice copyWith({
    int? id,
    bool? phone,
    _ingl0p8j.PagesStyle? style,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PagesStyleChoice',
      if (id != null) 'id': id,
      'phone': phone,
      'style': style.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PagesStyleChoiceInclude include() {
    return PagesStyleChoiceInclude._();
  }

  static PagesStyleChoiceIncludeList includeList({
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    PagesStyleChoiceInclude? include,
  }) {
    return PagesStyleChoiceIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PagesStyleChoiceImpl extends PagesStyleChoice {
  _PagesStyleChoiceImpl({
    int? id,
    required bool phone,
    required _ingl0p8j.PagesStyle style,
  }) : super._(
         id: id,
         phone: phone,
         style: style,
       );

  /// Returns a shallow copy of this [PagesStyleChoice]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PagesStyleChoice copyWith({
    Object? id = _Undefined,
    bool? phone,
    _ingl0p8j.PagesStyle? style,
  }) {
    return PagesStyleChoice(
      id: id is int? ? id : this.id,
      phone: phone ?? this.phone,
      style: style ?? this.style,
    );
  }
}

class PagesStyleChoiceUpdateTable
    extends _is.UpdateTable<PagesStyleChoiceTable> {
  PagesStyleChoiceUpdateTable(super.table);

  _is.ColumnValue<bool, bool> phone(bool value) => _is.ColumnValue(
    table.phone,
    value,
  );

  _is.ColumnValue<_ingl0p8j.PagesStyle, _ingl0p8j.PagesStyle> style(
    _ingl0p8j.PagesStyle value,
  ) => _is.ColumnValue(
    table.style,
    value,
  );
}

class PagesStyleChoiceTable extends _is.Table<int?> {
  PagesStyleChoiceTable({super.tableRelation})
    : super(tableName: 'pages_style_choice') {
    updateTable = PagesStyleChoiceUpdateTable(this);
    phone = _is.ColumnBool(
      'phone',
      this,
    );
    style = _is.ColumnEnum(
      'style',
      this,
      _is.EnumSerialization.byName,
    );
  }

  late final PagesStyleChoiceUpdateTable updateTable;

  /// Whether it's the phone's, else the desktop's.
  late final _is.ColumnBool phone;

  late final _is.ColumnEnum<_ingl0p8j.PagesStyle> style;

  @override
  List<_is.Column> get columns => [
    id,
    phone,
    style,
  ];
}

class PagesStyleChoiceInclude extends _is.IncludeObject {
  PagesStyleChoiceInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PagesStyleChoice.t;
}

class PagesStyleChoiceIncludeList extends _is.IncludeList {
  PagesStyleChoiceIncludeList._({
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PagesStyleChoice.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PagesStyleChoice.t;
}

class PagesStyleChoiceRepository {
  const PagesStyleChoiceRepository._();

  /// Returns a list of [PagesStyleChoice]s matching the given query parameters.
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
  Future<List<PagesStyleChoice>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PagesStyleChoice>(
      where: where?.call(PagesStyleChoice.t),
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PagesStyleChoice]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PagesStyleChoice.t`.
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
  _ida.Stream<List<PagesStyleChoice>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PagesStyleChoice>(
      where: where?.call(PagesStyleChoice.t),
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PagesStyleChoice] matching the given query parameters.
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
  Future<PagesStyleChoice?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? where,
    int? offset,
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PagesStyleChoice>(
      where: where?.call(PagesStyleChoice.t),
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PagesStyleChoice] by its [id] or null if no such row exists.
  Future<PagesStyleChoice?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PagesStyleChoice>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PagesStyleChoice]s in the list and returns the inserted rows.
  ///
  /// The returned [PagesStyleChoice]s will have their `id` fields set.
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
  Future<List<PagesStyleChoice>> insert(
    _is.DatabaseSession session,
    List<PagesStyleChoice> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PagesStyleChoice>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PagesStyleChoice] and returns the inserted row.
  ///
  /// The returned [PagesStyleChoice] will have its `id` field set.
  Future<PagesStyleChoice> insertRow(
    _is.DatabaseSession session,
    PagesStyleChoice row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PagesStyleChoice>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PagesStyleChoice]s in the list and returns the resulting rows.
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
  /// The returned [PagesStyleChoice]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PagesStyleChoice>> upsert(
    _is.DatabaseSession session,
    List<PagesStyleChoice> rows, {
    required _is.ColumnSelections<PagesStyleChoiceTable> conflictColumns,
    _is.ColumnSelections<PagesStyleChoiceTable>? updateColumns,
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PagesStyleChoice>(
      rows,
      conflictColumns: conflictColumns(PagesStyleChoice.t),
      updateColumns: updateColumns?.call(PagesStyleChoice.t),
      updateWhere: updateWhere?.call(PagesStyleChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PagesStyleChoice] and returns the resulting row.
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
  /// The returned [PagesStyleChoice] will have its `id` field set.
  Future<PagesStyleChoice?> upsertRow(
    _is.DatabaseSession session,
    PagesStyleChoice row, {
    required _is.ColumnSelections<PagesStyleChoiceTable> conflictColumns,
    _is.ColumnSelections<PagesStyleChoiceTable>? updateColumns,
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PagesStyleChoice>(
      row,
      conflictColumns: conflictColumns(PagesStyleChoice.t),
      updateColumns: updateColumns?.call(PagesStyleChoice.t),
      updateWhere: updateWhere?.call(PagesStyleChoice.t),
      transaction: transaction,
    );
  }

  /// Updates all [PagesStyleChoice]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PagesStyleChoice>> update(
    _is.DatabaseSession session,
    List<PagesStyleChoice> rows, {
    _is.ColumnSelections<PagesStyleChoiceTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PagesStyleChoice>(
      rows,
      columns: columns?.call(PagesStyleChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PagesStyleChoice]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PagesStyleChoice> updateRow(
    _is.DatabaseSession session,
    PagesStyleChoice row, {
    _is.ColumnSelections<PagesStyleChoiceTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PagesStyleChoice>(
      row,
      columns: columns?.call(PagesStyleChoice.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PagesStyleChoice] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PagesStyleChoice?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PagesStyleChoiceUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PagesStyleChoice>(
      id,
      columnValues: columnValues(PagesStyleChoice.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PagesStyleChoice]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PagesStyleChoice>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PagesStyleChoiceUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<PagesStyleChoiceTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PagesStyleChoice>(
      columnValues: columnValues(PagesStyleChoice.t.updateTable),
      where: where(PagesStyleChoice.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PagesStyleChoice]s in the list and returns the deleted rows.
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
  Future<List<PagesStyleChoice>> delete(
    _is.DatabaseSession session,
    List<PagesStyleChoice> rows, {
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PagesStyleChoice>(
      rows,
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PagesStyleChoice].
  Future<PagesStyleChoice> deleteRow(
    _is.DatabaseSession session,
    PagesStyleChoice row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PagesStyleChoice>(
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
  Future<List<PagesStyleChoice>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PagesStyleChoiceTable> where,
    _is.OrderByBuilder<PagesStyleChoiceTable>? orderBy,
    _is.OrderByListBuilder<PagesStyleChoiceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PagesStyleChoice>(
      where: where(PagesStyleChoice.t),
      orderBy: orderBy?.call(PagesStyleChoice.t),
      orderByList: orderByList?.call(PagesStyleChoice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PagesStyleChoiceTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PagesStyleChoice>(
      where: where?.call(PagesStyleChoice.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PagesStyleChoice] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PagesStyleChoiceTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PagesStyleChoice>(
      where: where(PagesStyleChoice.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
