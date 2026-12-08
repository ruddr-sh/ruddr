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
import '../state/state_item_kind.dart' as _id0ql02t;
import '../state/state_member.dart' as _iy3lt2t0;

/// An item of a chat's state, its pointer row (design page 8, What the
/// agent writes; quiet.md, The state; SPEC §6): a block of `ruddr state
/// set`, or an item of `ruddr state item`, `next`, `fact` or `flag`. The
/// item is its folder in the server's data directory, which holds its
/// versions; this row points at it, and follows it, never ahead of it.
/// A done feature's or fix's row goes, then its folder, as you clear Done;
/// a fact or a flag out of the panel stays, its history kept.
abstract class StateBlock
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  StateBlock._({
    this.id,
    required this.chatId,
    required this.block,
    this.title,
    required this.members,
    required this.latestVersion,
    required this.changedAt,
    this.droppedAt,
    required this.folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    bool? upNext,
    this.waits,
    int? readVersion,
    int? questionsFrom,
    this.goneAt,
  }) : typedUpTo = typedUpTo ?? 0,
       kind = kind ?? _id0ql02t.StateItemKind.fix,
       upNext = upNext ?? false,
       readVersion = readVersion ?? 0,
       questionsFrom = questionsFrom ?? 1;

  factory StateBlock({
    int? id,
    required int chatId,
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required int latestVersion,
    required DateTime changedAt,
    DateTime? droppedAt,
    required String folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    bool? upNext,
    String? waits,
    int? readVersion,
    int? questionsFrom,
    DateTime? goneAt,
  }) = _StateBlockImpl;

  factory StateBlock.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateBlock(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      block: jsonSerialization['block'] as String,
      title: jsonSerialization['title'] as String?,
      members: _i9eg9cwp.Protocol().deserialize<List<_iy3lt2t0.StateMember>>(
        jsonSerialization['members'],
      ),
      latestVersion: jsonSerialization['latestVersion'] as int,
      changedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['changedAt'],
      ),
      droppedAt: jsonSerialization['droppedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['droppedAt']),
      folder: jsonSerialization['folder'] as String,
      typedUpTo: jsonSerialization['typedUpTo'] as int?,
      kind: jsonSerialization['kind'] == null
          ? null
          : _id0ql02t.StateItemKind.fromJson(
              (jsonSerialization['kind'] as String),
            ),
      upNext: jsonSerialization['upNext'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['upNext']),
      waits: jsonSerialization['waits'] as String?,
      readVersion: jsonSerialization['readVersion'] as int?,
      questionsFrom: jsonSerialization['questionsFrom'] as int?,
      goneAt: jsonSerialization['goneAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['goneAt']),
    );
  }

  static final t = StateBlockTable();

  static const db = StateBlockRepository._();

  @override
  int? id;

  /// The chat whose agent writes it.
  int chatId;

  /// Its id in its chat: `now`, the headline, or lowercase letters, digits
  /// and -, as `s24`.
  String block;

  /// Its title, set on its first write and by a later one's --title; null
  /// for `now`. A fact's label.
  String? title;

  /// The members on it, as its latest version names them: none for `now`.
  List<_iy3lt2t0.StateMember> members;

  /// Its latest version's number: `v<N>.md` in its folder, 1 as first
  /// written, one more each write.
  int latestVersion;

  /// When its latest version was written, in UTC.
  DateTime changedAt;

  /// When it was dropped, in UTC: its drop is its latest version. For a
  /// feature or a fix, when it was done; for a fact or a flag, when it
  /// went out of the panel. Null while it's open.
  DateTime? droppedAt;

  /// Its folder, from the data directory: `state/<place>/<chat>/<block>`,
  /// its chat's place its project's id, or, for a chat in no project, the
  /// chat's own id negated (S355).
  String folder;

  /// The number of the latest of your questions on it typed into its
  /// chat's agent, as 3 for q3; 0 for none. Never moved back: each is
  /// typed in once, a restart's included.
  int typedUpTo;

  /// What it is, as its latest version has it: a block of `ruddr state
  /// set` is a fix. `now` is the headline whatever this holds.
  _id0ql02t.StateItemKind kind;

  /// Whether it's up next (`ruddr state next`), not started yet.
  bool upNext;

  /// The decision it waits on (`--waits`), as `sync/p3`, shown while that
  /// decision waits; null for none.
  String? waits;

  /// The newest of its versions you read (`state.read`: ✓ on its row, a
  /// rest or a click on it), for every device; 0 for none. Never moved
  /// back. The chat's mark ([StateSeen], Mark all read) reads every
  /// version up to it as well.
  int readVersion;

  /// The number of its item's first question (S367; state-r3/p1 A): 1, or,
  /// for an item made anew under the id of one gone ([StateService]), one
  /// more than the gone one's last, whose thread its history keeps. A
  /// reply to a question before it is the gone item's: it goes in the
  /// history alone.
  int questionsFrom;

  /// When its item went from its chat's list for good (S367; state-r3/p1
  /// A): done in a chat with no team, read up to its done version. Only
  /// that read sets it; nothing after it, a teammate starting included,
  /// brings the item back, and an item made anew under its id is a new
  /// one, which has none. Null for an item still listed.
  DateTime? goneAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [StateBlock]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  StateBlock copyWith({
    int? id,
    int? chatId,
    String? block,
    String? title,
    List<_iy3lt2t0.StateMember>? members,
    int? latestVersion,
    DateTime? changedAt,
    DateTime? droppedAt = const _is.$UndefinedDateTime(),
    String? folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    bool? upNext,
    String? waits,
    int? readVersion,
    int? questionsFrom,
    DateTime? goneAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateBlock',
      if (id != null) 'id': id,
      'chatId': chatId,
      'block': block,
      if (title != null) 'title': title,
      'members': members.toJson(valueToJson: (v) => v.toJson()),
      'latestVersion': latestVersion,
      'changedAt': changedAt.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      'folder': folder,
      'typedUpTo': typedUpTo,
      'kind': kind.toJson(),
      'upNext': upNext,
      if (waits != null) 'waits': waits,
      'readVersion': readVersion,
      'questionsFrom': questionsFrom,
      if (goneAt != null) 'goneAt': goneAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateBlock',
      if (id != null) 'id': id,
      'chatId': chatId,
      'block': block,
      if (title != null) 'title': title,
      'members': members.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'latestVersion': latestVersion,
      'changedAt': changedAt.toJson(),
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      'folder': folder,
      'typedUpTo': typedUpTo,
      'kind': kind.toJson(),
      'upNext': upNext,
      if (waits != null) 'waits': waits,
      'readVersion': readVersion,
      'questionsFrom': questionsFrom,
      if (goneAt != null) 'goneAt': goneAt?.toJson(),
    };
  }

  static StateBlockInclude include() {
    return StateBlockInclude._();
  }

  static StateBlockIncludeList includeList({
    _is.WhereExpressionBuilder<StateBlockTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    StateBlockInclude? include,
  }) {
    return StateBlockIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateBlockImpl extends StateBlock {
  _StateBlockImpl({
    int? id,
    required int chatId,
    required String block,
    String? title,
    required List<_iy3lt2t0.StateMember> members,
    required int latestVersion,
    required DateTime changedAt,
    DateTime? droppedAt,
    required String folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    bool? upNext,
    String? waits,
    int? readVersion,
    int? questionsFrom,
    DateTime? goneAt,
  }) : super._(
         id: id,
         chatId: chatId,
         block: block,
         title: title,
         members: members,
         latestVersion: latestVersion,
         changedAt: changedAt,
         droppedAt: droppedAt,
         folder: folder,
         typedUpTo: typedUpTo,
         kind: kind,
         upNext: upNext,
         waits: waits,
         readVersion: readVersion,
         questionsFrom: questionsFrom,
         goneAt: goneAt,
       );

  /// Returns a shallow copy of this [StateBlock]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  StateBlock copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? block,
    Object? title = _Undefined,
    List<_iy3lt2t0.StateMember>? members,
    int? latestVersion,
    DateTime? changedAt,
    DateTime? droppedAt = const _is.$UndefinedDateTime(),
    String? folder,
    int? typedUpTo,
    _id0ql02t.StateItemKind? kind,
    bool? upNext,
    Object? waits = _Undefined,
    int? readVersion,
    int? questionsFrom,
    DateTime? goneAt = const _is.$UndefinedDateTime(),
  }) {
    return StateBlock(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      block: block ?? this.block,
      title: title is String? ? title : this.title,
      members: members ?? this.members.map((e0) => e0.copyWith()).toList(),
      latestVersion: latestVersion ?? this.latestVersion,
      changedAt: changedAt ?? this.changedAt,
      droppedAt: droppedAt is _is.UndefinedSentinel
          ? this.droppedAt
          : droppedAt,
      folder: folder ?? this.folder,
      typedUpTo: typedUpTo ?? this.typedUpTo,
      kind: kind ?? this.kind,
      upNext: upNext ?? this.upNext,
      waits: waits is String? ? waits : this.waits,
      readVersion: readVersion ?? this.readVersion,
      questionsFrom: questionsFrom ?? this.questionsFrom,
      goneAt: goneAt is _is.UndefinedSentinel ? this.goneAt : goneAt,
    );
  }
}

class StateBlockUpdateTable extends _is.UpdateTable<StateBlockTable> {
  StateBlockUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> block(String value) => _is.ColumnValue(
    table.block,
    value,
  );

  _is.ColumnValue<String, String> title(String? value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<List<_iy3lt2t0.StateMember>, List<_iy3lt2t0.StateMember>>
  members(List<_iy3lt2t0.StateMember> value) => _is.ColumnValue(
    table.members,
    value,
  );

  _is.ColumnValue<int, int> latestVersion(int value) => _is.ColumnValue(
    table.latestVersion,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> changedAt(DateTime value) =>
      _is.ColumnValue(
        table.changedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> droppedAt(DateTime? value) =>
      _is.ColumnValue(
        table.droppedAt,
        value,
      );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<int, int> typedUpTo(int value) => _is.ColumnValue(
    table.typedUpTo,
    value,
  );

  _is.ColumnValue<_id0ql02t.StateItemKind, _id0ql02t.StateItemKind> kind(
    _id0ql02t.StateItemKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<bool, bool> upNext(bool value) => _is.ColumnValue(
    table.upNext,
    value,
  );

  _is.ColumnValue<String, String> waits(String? value) => _is.ColumnValue(
    table.waits,
    value,
  );

  _is.ColumnValue<int, int> readVersion(int value) => _is.ColumnValue(
    table.readVersion,
    value,
  );

  _is.ColumnValue<int, int> questionsFrom(int value) => _is.ColumnValue(
    table.questionsFrom,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> goneAt(DateTime? value) =>
      _is.ColumnValue(
        table.goneAt,
        value,
      );
}

class StateBlockTable extends _is.Table<int?> {
  StateBlockTable({super.tableRelation}) : super(tableName: 'state_block') {
    updateTable = StateBlockUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    block = _is.ColumnString(
      'block',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    members = _is.ColumnSerializable<List<_iy3lt2t0.StateMember>>(
      'members',
      this,
    );
    latestVersion = _is.ColumnInt(
      'latestVersion',
      this,
    );
    changedAt = _is.ColumnDateTime(
      'changedAt',
      this,
    );
    droppedAt = _is.ColumnDateTime(
      'droppedAt',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    typedUpTo = _is.ColumnInt(
      'typedUpTo',
      this,
      hasDefault: true,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    upNext = _is.ColumnBool(
      'upNext',
      this,
      hasDefault: true,
    );
    waits = _is.ColumnString(
      'waits',
      this,
    );
    readVersion = _is.ColumnInt(
      'readVersion',
      this,
      hasDefault: true,
    );
    questionsFrom = _is.ColumnInt(
      'questionsFrom',
      this,
      hasDefault: true,
    );
    goneAt = _is.ColumnDateTime(
      'goneAt',
      this,
    );
  }

  late final StateBlockUpdateTable updateTable;

  /// The chat whose agent writes it.
  late final _is.ColumnInt chatId;

  /// Its id in its chat: `now`, the headline, or lowercase letters, digits
  /// and -, as `s24`.
  late final _is.ColumnString block;

  /// Its title, set on its first write and by a later one's --title; null
  /// for `now`. A fact's label.
  late final _is.ColumnString title;

  /// The members on it, as its latest version names them: none for `now`.
  late final _is.ColumnSerializable<List<_iy3lt2t0.StateMember>> members;

  /// Its latest version's number: `v<N>.md` in its folder, 1 as first
  /// written, one more each write.
  late final _is.ColumnInt latestVersion;

  /// When its latest version was written, in UTC.
  late final _is.ColumnDateTime changedAt;

  /// When it was dropped, in UTC: its drop is its latest version. For a
  /// feature or a fix, when it was done; for a fact or a flag, when it
  /// went out of the panel. Null while it's open.
  late final _is.ColumnDateTime droppedAt;

  /// Its folder, from the data directory: `state/<place>/<chat>/<block>`,
  /// its chat's place its project's id, or, for a chat in no project, the
  /// chat's own id negated (S355).
  late final _is.ColumnString folder;

  /// The number of the latest of your questions on it typed into its
  /// chat's agent, as 3 for q3; 0 for none. Never moved back: each is
  /// typed in once, a restart's included.
  late final _is.ColumnInt typedUpTo;

  /// What it is, as its latest version has it: a block of `ruddr state
  /// set` is a fix. `now` is the headline whatever this holds.
  late final _is.ColumnEnum<_id0ql02t.StateItemKind> kind;

  /// Whether it's up next (`ruddr state next`), not started yet.
  late final _is.ColumnBool upNext;

  /// The decision it waits on (`--waits`), as `sync/p3`, shown while that
  /// decision waits; null for none.
  late final _is.ColumnString waits;

  /// The newest of its versions you read (`state.read`: ✓ on its row, a
  /// rest or a click on it), for every device; 0 for none. Never moved
  /// back. The chat's mark ([StateSeen], Mark all read) reads every
  /// version up to it as well.
  late final _is.ColumnInt readVersion;

  /// The number of its item's first question (S367; state-r3/p1 A): 1, or,
  /// for an item made anew under the id of one gone ([StateService]), one
  /// more than the gone one's last, whose thread its history keeps. A
  /// reply to a question before it is the gone item's: it goes in the
  /// history alone.
  late final _is.ColumnInt questionsFrom;

  /// When its item went from its chat's list for good (S367; state-r3/p1
  /// A): done in a chat with no team, read up to its done version. Only
  /// that read sets it; nothing after it, a teammate starting included,
  /// brings the item back, and an item made anew under its id is a new
  /// one, which has none. Null for an item still listed.
  late final _is.ColumnDateTime goneAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    block,
    title,
    members,
    latestVersion,
    changedAt,
    droppedAt,
    folder,
    typedUpTo,
    kind,
    upNext,
    waits,
    readVersion,
    questionsFrom,
    goneAt,
  ];
}

class StateBlockInclude extends _is.IncludeObject {
  StateBlockInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => StateBlock.t;
}

class StateBlockIncludeList extends _is.IncludeList {
  StateBlockIncludeList._({
    _is.WhereExpressionBuilder<StateBlockTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(StateBlock.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => StateBlock.t;
}

class StateBlockRepository {
  const StateBlockRepository._();

  /// Returns a list of [StateBlock]s matching the given query parameters.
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
  Future<List<StateBlock>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateBlockTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<StateBlock>(
      where: where?.call(StateBlock.t),
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [StateBlock]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `StateBlock.t`.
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
  _ida.Stream<List<StateBlock>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateBlockTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<StateBlock>(
      where: where?.call(StateBlock.t),
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [StateBlock] matching the given query parameters.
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
  Future<StateBlock?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateBlockTable>? where,
    int? offset,
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<StateBlock>(
      where: where?.call(StateBlock.t),
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [StateBlock] by its [id] or null if no such row exists.
  Future<StateBlock?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<StateBlock>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [StateBlock]s in the list and returns the inserted rows.
  ///
  /// The returned [StateBlock]s will have their `id` fields set.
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
  Future<List<StateBlock>> insert(
    _is.DatabaseSession session,
    List<StateBlock> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<StateBlock>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [StateBlock] and returns the inserted row.
  ///
  /// The returned [StateBlock] will have its `id` field set.
  Future<StateBlock> insertRow(
    _is.DatabaseSession session,
    StateBlock row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<StateBlock>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [StateBlock]s in the list and returns the resulting rows.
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
  /// The returned [StateBlock]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateBlock>> upsert(
    _is.DatabaseSession session,
    List<StateBlock> rows, {
    required _is.ColumnSelections<StateBlockTable> conflictColumns,
    _is.ColumnSelections<StateBlockTable>? updateColumns,
    _is.WhereExpressionBuilder<StateBlockTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<StateBlock>(
      rows,
      conflictColumns: conflictColumns(StateBlock.t),
      updateColumns: updateColumns?.call(StateBlock.t),
      updateWhere: updateWhere?.call(StateBlock.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [StateBlock] and returns the resulting row.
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
  /// The returned [StateBlock] will have its `id` field set.
  Future<StateBlock?> upsertRow(
    _is.DatabaseSession session,
    StateBlock row, {
    required _is.ColumnSelections<StateBlockTable> conflictColumns,
    _is.ColumnSelections<StateBlockTable>? updateColumns,
    _is.WhereExpressionBuilder<StateBlockTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<StateBlock>(
      row,
      conflictColumns: conflictColumns(StateBlock.t),
      updateColumns: updateColumns?.call(StateBlock.t),
      updateWhere: updateWhere?.call(StateBlock.t),
      transaction: transaction,
    );
  }

  /// Updates all [StateBlock]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateBlock>> update(
    _is.DatabaseSession session,
    List<StateBlock> rows, {
    _is.ColumnSelections<StateBlockTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<StateBlock>(
      rows,
      columns: columns?.call(StateBlock.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [StateBlock]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<StateBlock> updateRow(
    _is.DatabaseSession session,
    StateBlock row, {
    _is.ColumnSelections<StateBlockTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<StateBlock>(
      row,
      columns: columns?.call(StateBlock.t),
      transaction: transaction,
    );
  }

  /// Updates a single [StateBlock] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<StateBlock?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<StateBlockUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<StateBlock>(
      id,
      columnValues: columnValues(StateBlock.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [StateBlock]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<StateBlock>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<StateBlockUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<StateBlockTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<StateBlock>(
      columnValues: columnValues(StateBlock.t.updateTable),
      where: where(StateBlock.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [StateBlock]s in the list and returns the deleted rows.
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
  Future<List<StateBlock>> delete(
    _is.DatabaseSession session,
    List<StateBlock> rows, {
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<StateBlock>(
      rows,
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [StateBlock].
  Future<StateBlock> deleteRow(
    _is.DatabaseSession session,
    StateBlock row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<StateBlock>(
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
  Future<List<StateBlock>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateBlockTable> where,
    _is.OrderByBuilder<StateBlockTable>? orderBy,
    _is.OrderByListBuilder<StateBlockTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<StateBlock>(
      where: where(StateBlock.t),
      orderBy: orderBy?.call(StateBlock.t),
      orderByList: orderByList?.call(StateBlock.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<StateBlockTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<StateBlock>(
      where: where?.call(StateBlock.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [StateBlock] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<StateBlockTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<StateBlock>(
      where: where(StateBlock.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
