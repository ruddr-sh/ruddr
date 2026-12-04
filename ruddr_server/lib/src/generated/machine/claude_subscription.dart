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
import '../machine/subscription_plan.dart' as _idjx4ap3;
import '../machine/usage_window.dart' as _iig8yivk;

/// One of Claude's subscriptions other than Main (S203; subscriptions.md,
/// One setup): its name, and the token `claude setup-token` gave as it
/// signed in as that account, which a chat that runs on it gets as its
/// process starts, never in a command line or hc's records. Main is the
/// stored login, and has no row. Never sent: the wire gives each as a
/// ProviderSubscription, with no token. One removed keeps its row, its
/// token gone, so its id is never another's: a chat, a terminal's label
/// and a reading that name it never name a subscription added after.
abstract class ClaudeSubscription
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ClaudeSubscription._({
    this.id,
    required this.name,
    required this.token,
    required this.addedAt,
    required this.tokenEndsAt,
    this.removedAt,
    this.windows,
    this.readAt,
    this.plan,
    this.planAskedAt,
    this.planQuestionId,
  });

  factory ClaudeSubscription({
    int? id,
    required String name,
    required String token,
    required DateTime addedAt,
    required DateTime tokenEndsAt,
    DateTime? removedAt,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? planAskedAt,
    int? planQuestionId,
  }) = _ClaudeSubscriptionImpl;

  factory ClaudeSubscription.fromJson(Map<String, dynamic> jsonSerialization) {
    return ClaudeSubscription(
      id: jsonSerialization['id'] as int?,
      name: jsonSerialization['name'] as String,
      token: jsonSerialization['token'] as String,
      addedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['addedAt']),
      tokenEndsAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['tokenEndsAt'],
      ),
      removedAt: jsonSerialization['removedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['removedAt']),
      windows: jsonSerialization['windows'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iig8yivk.UsageWindow>>(
              jsonSerialization['windows'],
            ),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      plan: jsonSerialization['plan'] == null
          ? null
          : _idjx4ap3.SubscriptionPlan.fromJson(
              (jsonSerialization['plan'] as String),
            ),
      planAskedAt: jsonSerialization['planAskedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['planAskedAt'],
            ),
      planQuestionId: jsonSerialization['planQuestionId'] as int?,
    );
  }

  static final t = ClaudeSubscriptionTable();

  static const db = ClaudeSubscriptionRepository._();

  @override
  int? id;

  /// Its name, as you gave it, such as Second: one of its own, never Main.
  String name;

  /// Its token, a secret, server-only as the class is: never sent, logged
  /// or put in a mail; empty once it's removed.
  String token;

  /// When it was added, its token checked.
  DateTime addedAt;

  /// When its token ends: a year after it was added, as `claude
  /// setup-token`'s tokens last.
  DateTime tokenEndsAt;

  /// When you removed it; null while it's kept. Its name is free again
  /// from then.
  DateTime? removedAt;

  /// Its windows as last read (S315): its status lines' newest, its
  /// chats' or its read's with no message, written as they change and read
  /// back at the server's start, so a restart shows what showed before it
  /// until a newer reading; null for none read. One added before S223
  /// holds its token's check's (L222) until then.
  List<_iig8yivk.UsageWindow>? windows;

  /// When [windows] were read; null for none.
  DateTime? readAt;

  /// Its plan (S222), as you gave it at Add or on its row, or answered the
  /// server's question; null while unset, as for one added before S222.
  /// Add guesses nothing.
  _idjx4ap3.SubscriptionPlan? plan;

  /// When the server asked its plan (S222): the time of the first reading
  /// of an unset one, so a restart never asks for it again; null for none
  /// asked. No reading asks a set one (S245).
  DateTime? planAskedAt;

  /// The server's decision that asks its plan now (S222), whose answer
  /// sets it; null while none is open.
  int? planQuestionId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ClaudeSubscription]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ClaudeSubscription copyWith({
    int? id,
    String? name,
    String? token,
    DateTime? addedAt,
    DateTime? tokenEndsAt,
    DateTime? removedAt = const _is.$UndefinedDateTime(),
    List<_iig8yivk.UsageWindow>? windows =
        const _is.$UndefinedList<_iig8yivk.UsageWindow>(),
    DateTime? readAt = const _is.$UndefinedDateTime(),
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? planAskedAt = const _is.$UndefinedDateTime(),
    int? planQuestionId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ClaudeSubscription',
      if (id != null) 'id': id,
      'name': name,
      'token': token,
      'addedAt': addedAt.toJson(),
      'tokenEndsAt': tokenEndsAt.toJson(),
      if (removedAt != null) 'removedAt': removedAt?.toJson(),
      if (windows != null)
        'windows': windows?.toJson(valueToJson: (v) => v.toJson()),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (plan != null) 'plan': plan?.toJson(),
      if (planAskedAt != null) 'planAskedAt': planAskedAt?.toJson(),
      if (planQuestionId != null) 'planQuestionId': planQuestionId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ClaudeSubscriptionInclude include() {
    return ClaudeSubscriptionInclude._();
  }

  static ClaudeSubscriptionIncludeList includeList({
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    ClaudeSubscriptionInclude? include,
  }) {
    return ClaudeSubscriptionIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ClaudeSubscriptionImpl extends ClaudeSubscription {
  _ClaudeSubscriptionImpl({
    int? id,
    required String name,
    required String token,
    required DateTime addedAt,
    required DateTime tokenEndsAt,
    DateTime? removedAt,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? planAskedAt,
    int? planQuestionId,
  }) : super._(
         id: id,
         name: name,
         token: token,
         addedAt: addedAt,
         tokenEndsAt: tokenEndsAt,
         removedAt: removedAt,
         windows: windows,
         readAt: readAt,
         plan: plan,
         planAskedAt: planAskedAt,
         planQuestionId: planQuestionId,
       );

  /// Returns a shallow copy of this [ClaudeSubscription]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ClaudeSubscription copyWith({
    Object? id = _Undefined,
    String? name,
    String? token,
    DateTime? addedAt,
    DateTime? tokenEndsAt,
    DateTime? removedAt = const _is.$UndefinedDateTime(),
    List<_iig8yivk.UsageWindow>? windows =
        const _is.$UndefinedList<_iig8yivk.UsageWindow>(),
    DateTime? readAt = const _is.$UndefinedDateTime(),
    Object? plan = _Undefined,
    DateTime? planAskedAt = const _is.$UndefinedDateTime(),
    Object? planQuestionId = _Undefined,
  }) {
    return ClaudeSubscription(
      id: id is int? ? id : this.id,
      name: name ?? this.name,
      token: token ?? this.token,
      addedAt: addedAt ?? this.addedAt,
      tokenEndsAt: tokenEndsAt ?? this.tokenEndsAt,
      removedAt: removedAt is _is.UndefinedSentinel
          ? this.removedAt
          : removedAt,
      windows: windows is _is.UndefinedSentinel
          ? this.windows?.map((e0) => e0.copyWith()).toList()
          : windows,
      readAt: readAt is _is.UndefinedSentinel ? this.readAt : readAt,
      plan: plan is _idjx4ap3.SubscriptionPlan? ? plan : this.plan,
      planAskedAt: planAskedAt is _is.UndefinedSentinel
          ? this.planAskedAt
          : planAskedAt,
      planQuestionId: planQuestionId is int?
          ? planQuestionId
          : this.planQuestionId,
    );
  }
}

class ClaudeSubscriptionUpdateTable
    extends _is.UpdateTable<ClaudeSubscriptionTable> {
  ClaudeSubscriptionUpdateTable(super.table);

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> token(String value) => _is.ColumnValue(
    table.token,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> addedAt(DateTime value) =>
      _is.ColumnValue(
        table.addedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> tokenEndsAt(DateTime value) =>
      _is.ColumnValue(
        table.tokenEndsAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> removedAt(DateTime? value) =>
      _is.ColumnValue(
        table.removedAt,
        value,
      );

  _is.ColumnValue<List<_iig8yivk.UsageWindow>, List<_iig8yivk.UsageWindow>>
  windows(List<_iig8yivk.UsageWindow>? value) => _is.ColumnValue(
    table.windows,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> readAt(DateTime? value) =>
      _is.ColumnValue(
        table.readAt,
        value,
      );

  _is.ColumnValue<_idjx4ap3.SubscriptionPlan, _idjx4ap3.SubscriptionPlan> plan(
    _idjx4ap3.SubscriptionPlan? value,
  ) => _is.ColumnValue(
    table.plan,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> planAskedAt(DateTime? value) =>
      _is.ColumnValue(
        table.planAskedAt,
        value,
      );

  _is.ColumnValue<int, int> planQuestionId(int? value) => _is.ColumnValue(
    table.planQuestionId,
    value,
  );
}

class ClaudeSubscriptionTable extends _is.Table<int?> {
  ClaudeSubscriptionTable({super.tableRelation})
    : super(tableName: 'claude_subscription') {
    updateTable = ClaudeSubscriptionUpdateTable(this);
    name = _is.ColumnString(
      'name',
      this,
    );
    token = _is.ColumnString(
      'token',
      this,
    );
    addedAt = _is.ColumnDateTime(
      'addedAt',
      this,
    );
    tokenEndsAt = _is.ColumnDateTime(
      'tokenEndsAt',
      this,
    );
    removedAt = _is.ColumnDateTime(
      'removedAt',
      this,
    );
    windows = _is.ColumnSerializable<List<_iig8yivk.UsageWindow>>(
      'windows',
      this,
    );
    readAt = _is.ColumnDateTime(
      'readAt',
      this,
    );
    plan = _is.ColumnEnum(
      'plan',
      this,
      _is.EnumSerialization.byName,
    );
    planAskedAt = _is.ColumnDateTime(
      'planAskedAt',
      this,
    );
    planQuestionId = _is.ColumnInt(
      'planQuestionId',
      this,
    );
  }

  late final ClaudeSubscriptionUpdateTable updateTable;

  /// Its name, as you gave it, such as Second: one of its own, never Main.
  late final _is.ColumnString name;

  /// Its token, a secret, server-only as the class is: never sent, logged
  /// or put in a mail; empty once it's removed.
  late final _is.ColumnString token;

  /// When it was added, its token checked.
  late final _is.ColumnDateTime addedAt;

  /// When its token ends: a year after it was added, as `claude
  /// setup-token`'s tokens last.
  late final _is.ColumnDateTime tokenEndsAt;

  /// When you removed it; null while it's kept. Its name is free again
  /// from then.
  late final _is.ColumnDateTime removedAt;

  /// Its windows as last read (S315): its status lines' newest, its
  /// chats' or its read's with no message, written as they change and read
  /// back at the server's start, so a restart shows what showed before it
  /// until a newer reading; null for none read. One added before S223
  /// holds its token's check's (L222) until then.
  late final _is.ColumnSerializable<List<_iig8yivk.UsageWindow>> windows;

  /// When [windows] were read; null for none.
  late final _is.ColumnDateTime readAt;

  /// Its plan (S222), as you gave it at Add or on its row, or answered the
  /// server's question; null while unset, as for one added before S222.
  /// Add guesses nothing.
  late final _is.ColumnEnum<_idjx4ap3.SubscriptionPlan> plan;

  /// When the server asked its plan (S222): the time of the first reading
  /// of an unset one, so a restart never asks for it again; null for none
  /// asked. No reading asks a set one (S245).
  late final _is.ColumnDateTime planAskedAt;

  /// The server's decision that asks its plan now (S222), whose answer
  /// sets it; null while none is open.
  late final _is.ColumnInt planQuestionId;

  @override
  List<_is.Column> get columns => [
    id,
    name,
    token,
    addedAt,
    tokenEndsAt,
    removedAt,
    windows,
    readAt,
    plan,
    planAskedAt,
    planQuestionId,
  ];
}

class ClaudeSubscriptionInclude extends _is.IncludeObject {
  ClaudeSubscriptionInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ClaudeSubscription.t;
}

class ClaudeSubscriptionIncludeList extends _is.IncludeList {
  ClaudeSubscriptionIncludeList._({
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ClaudeSubscription.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ClaudeSubscription.t;
}

class ClaudeSubscriptionRepository {
  const ClaudeSubscriptionRepository._();

  /// Returns a list of [ClaudeSubscription]s matching the given query parameters.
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
  Future<List<ClaudeSubscription>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ClaudeSubscription>(
      where: where?.call(ClaudeSubscription.t),
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ClaudeSubscription]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ClaudeSubscription.t`.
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
  _ida.Stream<List<ClaudeSubscription>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ClaudeSubscription>(
      where: where?.call(ClaudeSubscription.t),
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ClaudeSubscription] matching the given query parameters.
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
  Future<ClaudeSubscription?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? where,
    int? offset,
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ClaudeSubscription>(
      where: where?.call(ClaudeSubscription.t),
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ClaudeSubscription] by its [id] or null if no such row exists.
  Future<ClaudeSubscription?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ClaudeSubscription>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ClaudeSubscription]s in the list and returns the inserted rows.
  ///
  /// The returned [ClaudeSubscription]s will have their `id` fields set.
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
  Future<List<ClaudeSubscription>> insert(
    _is.DatabaseSession session,
    List<ClaudeSubscription> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ClaudeSubscription>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ClaudeSubscription] and returns the inserted row.
  ///
  /// The returned [ClaudeSubscription] will have its `id` field set.
  Future<ClaudeSubscription> insertRow(
    _is.DatabaseSession session,
    ClaudeSubscription row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ClaudeSubscription>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ClaudeSubscription]s in the list and returns the resulting rows.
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
  /// The returned [ClaudeSubscription]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ClaudeSubscription>> upsert(
    _is.DatabaseSession session,
    List<ClaudeSubscription> rows, {
    required _is.ColumnSelections<ClaudeSubscriptionTable> conflictColumns,
    _is.ColumnSelections<ClaudeSubscriptionTable>? updateColumns,
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ClaudeSubscription>(
      rows,
      conflictColumns: conflictColumns(ClaudeSubscription.t),
      updateColumns: updateColumns?.call(ClaudeSubscription.t),
      updateWhere: updateWhere?.call(ClaudeSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ClaudeSubscription] and returns the resulting row.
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
  /// The returned [ClaudeSubscription] will have its `id` field set.
  Future<ClaudeSubscription?> upsertRow(
    _is.DatabaseSession session,
    ClaudeSubscription row, {
    required _is.ColumnSelections<ClaudeSubscriptionTable> conflictColumns,
    _is.ColumnSelections<ClaudeSubscriptionTable>? updateColumns,
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ClaudeSubscription>(
      row,
      conflictColumns: conflictColumns(ClaudeSubscription.t),
      updateColumns: updateColumns?.call(ClaudeSubscription.t),
      updateWhere: updateWhere?.call(ClaudeSubscription.t),
      transaction: transaction,
    );
  }

  /// Updates all [ClaudeSubscription]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ClaudeSubscription>> update(
    _is.DatabaseSession session,
    List<ClaudeSubscription> rows, {
    _is.ColumnSelections<ClaudeSubscriptionTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ClaudeSubscription>(
      rows,
      columns: columns?.call(ClaudeSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ClaudeSubscription]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ClaudeSubscription> updateRow(
    _is.DatabaseSession session,
    ClaudeSubscription row, {
    _is.ColumnSelections<ClaudeSubscriptionTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ClaudeSubscription>(
      row,
      columns: columns?.call(ClaudeSubscription.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ClaudeSubscription] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ClaudeSubscription?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ClaudeSubscriptionUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ClaudeSubscription>(
      id,
      columnValues: columnValues(ClaudeSubscription.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ClaudeSubscription]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ClaudeSubscription>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ClaudeSubscriptionUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<ClaudeSubscriptionTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ClaudeSubscription>(
      columnValues: columnValues(ClaudeSubscription.t.updateTable),
      where: where(ClaudeSubscription.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ClaudeSubscription]s in the list and returns the deleted rows.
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
  Future<List<ClaudeSubscription>> delete(
    _is.DatabaseSession session,
    List<ClaudeSubscription> rows, {
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ClaudeSubscription>(
      rows,
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ClaudeSubscription].
  Future<ClaudeSubscription> deleteRow(
    _is.DatabaseSession session,
    ClaudeSubscription row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ClaudeSubscription>(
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
  Future<List<ClaudeSubscription>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ClaudeSubscriptionTable> where,
    _is.OrderByBuilder<ClaudeSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<ClaudeSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ClaudeSubscription>(
      where: where(ClaudeSubscription.t),
      orderBy: orderBy?.call(ClaudeSubscription.t),
      orderByList: orderByList?.call(ClaudeSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ClaudeSubscriptionTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ClaudeSubscription>(
      where: where?.call(ClaudeSubscription.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ClaudeSubscription] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ClaudeSubscriptionTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ClaudeSubscription>(
      where: where(ClaudeSubscription.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
