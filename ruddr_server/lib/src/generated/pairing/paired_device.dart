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
import '../calls/device_platform.dart' as _i8jthai3;
import '../pairing/pairing_way.dart' as _irc0ls7y;

/// An app paired with this server (S269; platform.md, Answering as you):
/// the SHA-256 of the token it was given at pairing, never the token, which
/// the app keeps in its own keychain and sends with each call. A call in
/// your voice is taken only with a token one of these rows holds.
abstract class PairedDevice
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PairedDevice._({
    this.id,
    required this.tokenHash,
    required this.way,
    required this.platform,
    required this.pairedAt,
    this.endpointId,
    this.model,
    this.lastHereAt,
    this.claimHash,
  });

  factory PairedDevice({
    int? id,
    required String tokenHash,
    required _irc0ls7y.PairingWay way,
    required _i8jthai3.DevicePlatform platform,
    required DateTime pairedAt,
    String? endpointId,
    String? model,
    DateTime? lastHereAt,
    String? claimHash,
  }) = _PairedDeviceImpl;

  factory PairedDevice.fromJson(Map<String, dynamic> jsonSerialization) {
    return PairedDevice(
      id: jsonSerialization['id'] as int?,
      tokenHash: jsonSerialization['tokenHash'] as String,
      way: _irc0ls7y.PairingWay.fromJson((jsonSerialization['way'] as String)),
      platform: _i8jthai3.DevicePlatform.fromJson(
        (jsonSerialization['platform'] as String),
      ),
      pairedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['pairedAt'],
      ),
      endpointId: jsonSerialization['endpointId'] as String?,
      model: jsonSerialization['model'] as String?,
      lastHereAt: jsonSerialization['lastHereAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastHereAt']),
      claimHash: jsonSerialization['claimHash'] as String?,
    );
  }

  static final t = PairedDeviceTable();

  static const db = PairedDeviceRepository._();

  @override
  int? id;

  /// Its token's SHA-256, in hex.
  String tokenHash;

  /// How it was paired.
  _irc0ls7y.PairingWay way;

  /// What its app runs on, as it said when it claimed.
  _i8jthai3.DevicePlatform platform;

  DateTime pairedAt;

  /// Its EndpointId, as it said when it claimed (S477; anywhere.md, How
  /// the two meet): its own Anywhere key's Ed25519 public key, as
  /// base64url, which a phone has and a desktop doesn't. Null for one
  /// that named none.
  String? endpointId;

  /// Its model, as its app tells it as it claims and each time it opens its
  /// pairing's watch (S574; phone.md, On your own Wi-Fi), as `Pixel 9`. Null
  /// for one that told none: a desktop, or a phone whose app is from before.
  String? model;

  /// When it was last here (S574): as its last watch of the pairing closed,
  /// or, while it's here now, as it opened. Null for one paired before this
  /// that hasn't been here since.
  DateTime? lastHereAt;

  /// The SHA-256 of the secret its claim named (A537), in hex, never the
  /// secret, while no call came with its token yet: the claim asked again
  /// with that secret, its answer lost on the way, is given a token of its
  /// own again. Null from the first call that carries its token on, and for
  /// a claim that named none.
  String? claimHash;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PairedDevice]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PairedDevice copyWith({
    int? id,
    String? tokenHash,
    _irc0ls7y.PairingWay? way,
    _i8jthai3.DevicePlatform? platform,
    DateTime? pairedAt,
    String? endpointId,
    String? model,
    DateTime? lastHereAt = const _is.$UndefinedDateTime(),
    String? claimHash,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PairedDevice',
      if (id != null) 'id': id,
      'tokenHash': tokenHash,
      'way': way.toJson(),
      'platform': platform.toJson(),
      'pairedAt': pairedAt.toJson(),
      if (endpointId != null) 'endpointId': endpointId,
      if (model != null) 'model': model,
      if (lastHereAt != null) 'lastHereAt': lastHereAt?.toJson(),
      if (claimHash != null) 'claimHash': claimHash,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PairedDevice',
      if (id != null) 'id': id,
      'tokenHash': tokenHash,
      'way': way.toJson(),
      'platform': platform.toJson(),
      'pairedAt': pairedAt.toJson(),
      if (endpointId != null) 'endpointId': endpointId,
      if (model != null) 'model': model,
      if (lastHereAt != null) 'lastHereAt': lastHereAt?.toJson(),
      if (claimHash != null) 'claimHash': claimHash,
    };
  }

  static PairedDeviceInclude include() {
    return PairedDeviceInclude._();
  }

  static PairedDeviceIncludeList includeList({
    _is.WhereExpressionBuilder<PairedDeviceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    PairedDeviceInclude? include,
  }) {
    return PairedDeviceIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PairedDeviceImpl extends PairedDevice {
  _PairedDeviceImpl({
    int? id,
    required String tokenHash,
    required _irc0ls7y.PairingWay way,
    required _i8jthai3.DevicePlatform platform,
    required DateTime pairedAt,
    String? endpointId,
    String? model,
    DateTime? lastHereAt,
    String? claimHash,
  }) : super._(
         id: id,
         tokenHash: tokenHash,
         way: way,
         platform: platform,
         pairedAt: pairedAt,
         endpointId: endpointId,
         model: model,
         lastHereAt: lastHereAt,
         claimHash: claimHash,
       );

  /// Returns a shallow copy of this [PairedDevice]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PairedDevice copyWith({
    Object? id = _Undefined,
    String? tokenHash,
    _irc0ls7y.PairingWay? way,
    _i8jthai3.DevicePlatform? platform,
    DateTime? pairedAt,
    Object? endpointId = _Undefined,
    Object? model = _Undefined,
    DateTime? lastHereAt = const _is.$UndefinedDateTime(),
    Object? claimHash = _Undefined,
  }) {
    return PairedDevice(
      id: id is int? ? id : this.id,
      tokenHash: tokenHash ?? this.tokenHash,
      way: way ?? this.way,
      platform: platform ?? this.platform,
      pairedAt: pairedAt ?? this.pairedAt,
      endpointId: endpointId is String? ? endpointId : this.endpointId,
      model: model is String? ? model : this.model,
      lastHereAt: lastHereAt is _is.UndefinedSentinel
          ? this.lastHereAt
          : lastHereAt,
      claimHash: claimHash is String? ? claimHash : this.claimHash,
    );
  }
}

class PairedDeviceUpdateTable extends _is.UpdateTable<PairedDeviceTable> {
  PairedDeviceUpdateTable(super.table);

  _is.ColumnValue<String, String> tokenHash(String value) => _is.ColumnValue(
    table.tokenHash,
    value,
  );

  _is.ColumnValue<_irc0ls7y.PairingWay, _irc0ls7y.PairingWay> way(
    _irc0ls7y.PairingWay value,
  ) => _is.ColumnValue(
    table.way,
    value,
  );

  _is.ColumnValue<_i8jthai3.DevicePlatform, _i8jthai3.DevicePlatform> platform(
    _i8jthai3.DevicePlatform value,
  ) => _is.ColumnValue(
    table.platform,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> pairedAt(DateTime value) =>
      _is.ColumnValue(
        table.pairedAt,
        value,
      );

  _is.ColumnValue<String, String> endpointId(String? value) => _is.ColumnValue(
    table.endpointId,
    value,
  );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> lastHereAt(DateTime? value) =>
      _is.ColumnValue(
        table.lastHereAt,
        value,
      );

  _is.ColumnValue<String, String> claimHash(String? value) => _is.ColumnValue(
    table.claimHash,
    value,
  );
}

class PairedDeviceTable extends _is.Table<int?> {
  PairedDeviceTable({super.tableRelation}) : super(tableName: 'paired_device') {
    updateTable = PairedDeviceUpdateTable(this);
    tokenHash = _is.ColumnString(
      'tokenHash',
      this,
    );
    way = _is.ColumnEnum(
      'way',
      this,
      _is.EnumSerialization.byName,
    );
    platform = _is.ColumnEnum(
      'platform',
      this,
      _is.EnumSerialization.byName,
    );
    pairedAt = _is.ColumnDateTime(
      'pairedAt',
      this,
    );
    endpointId = _is.ColumnString(
      'endpointId',
      this,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    lastHereAt = _is.ColumnDateTime(
      'lastHereAt',
      this,
    );
    claimHash = _is.ColumnString(
      'claimHash',
      this,
    );
  }

  late final PairedDeviceUpdateTable updateTable;

  /// Its token's SHA-256, in hex.
  late final _is.ColumnString tokenHash;

  /// How it was paired.
  late final _is.ColumnEnum<_irc0ls7y.PairingWay> way;

  /// What its app runs on, as it said when it claimed.
  late final _is.ColumnEnum<_i8jthai3.DevicePlatform> platform;

  late final _is.ColumnDateTime pairedAt;

  /// Its EndpointId, as it said when it claimed (S477; anywhere.md, How
  /// the two meet): its own Anywhere key's Ed25519 public key, as
  /// base64url, which a phone has and a desktop doesn't. Null for one
  /// that named none.
  late final _is.ColumnString endpointId;

  /// Its model, as its app tells it as it claims and each time it opens its
  /// pairing's watch (S574; phone.md, On your own Wi-Fi), as `Pixel 9`. Null
  /// for one that told none: a desktop, or a phone whose app is from before.
  late final _is.ColumnString model;

  /// When it was last here (S574): as its last watch of the pairing closed,
  /// or, while it's here now, as it opened. Null for one paired before this
  /// that hasn't been here since.
  late final _is.ColumnDateTime lastHereAt;

  /// The SHA-256 of the secret its claim named (A537), in hex, never the
  /// secret, while no call came with its token yet: the claim asked again
  /// with that secret, its answer lost on the way, is given a token of its
  /// own again. Null from the first call that carries its token on, and for
  /// a claim that named none.
  late final _is.ColumnString claimHash;

  @override
  List<_is.Column> get columns => [
    id,
    tokenHash,
    way,
    platform,
    pairedAt,
    endpointId,
    model,
    lastHereAt,
    claimHash,
  ];
}

class PairedDeviceInclude extends _is.IncludeObject {
  PairedDeviceInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PairedDevice.t;
}

class PairedDeviceIncludeList extends _is.IncludeList {
  PairedDeviceIncludeList._({
    _is.WhereExpressionBuilder<PairedDeviceTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PairedDevice.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PairedDevice.t;
}

class PairedDeviceRepository {
  const PairedDeviceRepository._();

  /// Returns a list of [PairedDevice]s matching the given query parameters.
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
  Future<List<PairedDevice>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PairedDeviceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PairedDevice>(
      where: where?.call(PairedDevice.t),
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PairedDevice]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PairedDevice.t`.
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
  _ida.Stream<List<PairedDevice>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PairedDeviceTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PairedDevice>(
      where: where?.call(PairedDevice.t),
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PairedDevice] matching the given query parameters.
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
  Future<PairedDevice?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PairedDeviceTable>? where,
    int? offset,
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PairedDevice>(
      where: where?.call(PairedDevice.t),
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PairedDevice] by its [id] or null if no such row exists.
  Future<PairedDevice?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PairedDevice>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PairedDevice]s in the list and returns the inserted rows.
  ///
  /// The returned [PairedDevice]s will have their `id` fields set.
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
  Future<List<PairedDevice>> insert(
    _is.DatabaseSession session,
    List<PairedDevice> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PairedDevice>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PairedDevice] and returns the inserted row.
  ///
  /// The returned [PairedDevice] will have its `id` field set.
  Future<PairedDevice> insertRow(
    _is.DatabaseSession session,
    PairedDevice row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PairedDevice>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PairedDevice]s in the list and returns the resulting rows.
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
  /// The returned [PairedDevice]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PairedDevice>> upsert(
    _is.DatabaseSession session,
    List<PairedDevice> rows, {
    required _is.ColumnSelections<PairedDeviceTable> conflictColumns,
    _is.ColumnSelections<PairedDeviceTable>? updateColumns,
    _is.WhereExpressionBuilder<PairedDeviceTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PairedDevice>(
      rows,
      conflictColumns: conflictColumns(PairedDevice.t),
      updateColumns: updateColumns?.call(PairedDevice.t),
      updateWhere: updateWhere?.call(PairedDevice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PairedDevice] and returns the resulting row.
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
  /// The returned [PairedDevice] will have its `id` field set.
  Future<PairedDevice?> upsertRow(
    _is.DatabaseSession session,
    PairedDevice row, {
    required _is.ColumnSelections<PairedDeviceTable> conflictColumns,
    _is.ColumnSelections<PairedDeviceTable>? updateColumns,
    _is.WhereExpressionBuilder<PairedDeviceTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PairedDevice>(
      row,
      conflictColumns: conflictColumns(PairedDevice.t),
      updateColumns: updateColumns?.call(PairedDevice.t),
      updateWhere: updateWhere?.call(PairedDevice.t),
      transaction: transaction,
    );
  }

  /// Updates all [PairedDevice]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PairedDevice>> update(
    _is.DatabaseSession session,
    List<PairedDevice> rows, {
    _is.ColumnSelections<PairedDeviceTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PairedDevice>(
      rows,
      columns: columns?.call(PairedDevice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PairedDevice]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PairedDevice> updateRow(
    _is.DatabaseSession session,
    PairedDevice row, {
    _is.ColumnSelections<PairedDeviceTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PairedDevice>(
      row,
      columns: columns?.call(PairedDevice.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PairedDevice] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PairedDevice?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PairedDeviceUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PairedDevice>(
      id,
      columnValues: columnValues(PairedDevice.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PairedDevice]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PairedDevice>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PairedDeviceUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PairedDeviceTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PairedDevice>(
      columnValues: columnValues(PairedDevice.t.updateTable),
      where: where(PairedDevice.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PairedDevice]s in the list and returns the deleted rows.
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
  Future<List<PairedDevice>> delete(
    _is.DatabaseSession session,
    List<PairedDevice> rows, {
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PairedDevice>(
      rows,
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PairedDevice].
  Future<PairedDevice> deleteRow(
    _is.DatabaseSession session,
    PairedDevice row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PairedDevice>(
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
  Future<List<PairedDevice>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PairedDeviceTable> where,
    _is.OrderByBuilder<PairedDeviceTable>? orderBy,
    _is.OrderByListBuilder<PairedDeviceTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PairedDevice>(
      where: where(PairedDevice.t),
      orderBy: orderBy?.call(PairedDevice.t),
      orderByList: orderByList?.call(PairedDevice.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PairedDeviceTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PairedDevice>(
      where: where?.call(PairedDevice.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PairedDevice] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PairedDeviceTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PairedDevice>(
      where: where(PairedDevice.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
