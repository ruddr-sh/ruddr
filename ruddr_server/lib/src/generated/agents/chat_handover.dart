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
import '../agents/agent_kind.dart' as _i36msw6e;

/// One move of a chat to another agent (S650; other-agents.md, *A chat
/// moves to another agent*): the line that parts what each agent wrote,
/// and what the agent that left keeps, its session and what it ran on,
/// for when the chat goes back to it.
abstract class ChatHandover
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatHandover._({
    this.id,
    required this.chatId,
    required this.at,
    this.inAt,
    required this.from,
    required this.to,
    required this.model,
    required this.effort,
    this.by,
    this.fromSession,
    this.fromModel,
    this.fromEffort,
    this.fromPermissionMode,
    this.fromSubscriptionId,
    bool? fromLaunchKept,
    this.fromRole,
    this.fromRoleBody,
    this.fromPinnedAt,
    this.fromPinnedBy,
    this.fromSubscriptionPickedAt,
    this.fromFreshFrom,
    this.fromSkillsHash,
    this.fromLeftOutHash,
    this.saidTo,
    this.failure,
    bool? refused,
    this.toldAt,
    this.notedAt,
    this.ended,
    this.endedAt,
  }) : fromLaunchKept = fromLaunchKept ?? false,
       refused = refused ?? false;

  factory ChatHandover({
    int? id,
    required int chatId,
    required DateTime at,
    DateTime? inAt,
    required _i36msw6e.AgentKind from,
    required _i36msw6e.AgentKind to,
    required String model,
    required String effort,
    String? by,
    String? fromSession,
    String? fromModel,
    String? fromEffort,
    String? fromPermissionMode,
    int? fromSubscriptionId,
    bool? fromLaunchKept,
    String? fromRole,
    String? fromRoleBody,
    DateTime? fromPinnedAt,
    String? fromPinnedBy,
    DateTime? fromSubscriptionPickedAt,
    String? fromFreshFrom,
    String? fromSkillsHash,
    String? fromLeftOutHash,
    int? saidTo,
    String? failure,
    bool? refused,
    DateTime? toldAt,
    DateTime? notedAt,
    List<String>? ended,
    DateTime? endedAt,
  }) = _ChatHandoverImpl;

  factory ChatHandover.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatHandover(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      inAt: jsonSerialization['inAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['inAt']),
      from: _i36msw6e.AgentKind.fromJson((jsonSerialization['from'] as String)),
      to: _i36msw6e.AgentKind.fromJson((jsonSerialization['to'] as String)),
      model: jsonSerialization['model'] as String,
      effort: jsonSerialization['effort'] as String,
      by: jsonSerialization['by'] as String?,
      fromSession: jsonSerialization['fromSession'] as String?,
      fromModel: jsonSerialization['fromModel'] as String?,
      fromEffort: jsonSerialization['fromEffort'] as String?,
      fromPermissionMode: jsonSerialization['fromPermissionMode'] as String?,
      fromSubscriptionId: jsonSerialization['fromSubscriptionId'] as int?,
      fromLaunchKept: jsonSerialization['fromLaunchKept'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['fromLaunchKept']),
      fromRole: jsonSerialization['fromRole'] as String?,
      fromRoleBody: jsonSerialization['fromRoleBody'] as String?,
      fromPinnedAt: jsonSerialization['fromPinnedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['fromPinnedAt'],
            ),
      fromPinnedBy: jsonSerialization['fromPinnedBy'] as String?,
      fromSubscriptionPickedAt:
          jsonSerialization['fromSubscriptionPickedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['fromSubscriptionPickedAt'],
            ),
      fromFreshFrom: jsonSerialization['fromFreshFrom'] as String?,
      fromSkillsHash: jsonSerialization['fromSkillsHash'] as String?,
      fromLeftOutHash: jsonSerialization['fromLeftOutHash'] as String?,
      saidTo: jsonSerialization['saidTo'] as int?,
      failure: jsonSerialization['failure'] as String?,
      refused: jsonSerialization['refused'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['refused']),
      toldAt: jsonSerialization['toldAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['toldAt']),
      notedAt: jsonSerialization['notedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['notedAt']),
      ended: jsonSerialization['ended'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['ended'],
            ),
      endedAt: jsonSerialization['endedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['endedAt']),
    );
  }

  static final t = ChatHandoverTable();

  static const db = ChatHandoverRepository._();

  @override
  int? id;

  int chatId;

  /// When the move began, its first agent stopped, in UTC: its line's
  /// time.
  DateTime at;

  /// When its next agent came in, in UTC; null while it moves, and for a
  /// move that failed, which shows no line.
  DateTime? inAt;

  _i36msw6e.AgentKind from;

  _i36msw6e.AgentKind to;

  /// What [to] runs on, the model by its card's name.
  String model;

  String effort;

  /// Who picked it: `coordinator` for a member's coordinator; null for
  /// you.
  String? by;

  /// What [from] left: the session it ran, the model, effort and
  /// permission mode it ran with, and the subscription it ran on, its
  /// id, null for Main; the chat goes back to them.
  String? fromSession;

  String? fromModel;

  String? fromEffort;

  String? fromPermissionMode;

  int? fromSubscriptionId;

  /// The rest of the row [from] left, that the move writes over: its
  /// launch's choice kept, its role and that role's words, its pin, by
  /// whom, its subscription's pick, the session its Start fresh came
  /// from, and its skills' hashes. A move that fails puts them back, and
  /// the chat is [from]'s as it was.
  bool fromLaunchKept;

  String? fromRole;

  String? fromRoleBody;

  DateTime? fromPinnedAt;

  String? fromPinnedBy;

  DateTime? fromSubscriptionPickedAt;

  String? fromFreshFrom;

  String? fromSkillsHash;

  String? fromLeftOutHash;

  /// Where what was said ended as [from] left (S649's mark): what it
  /// missed starts there when the chat goes back to it; null for none
  /// known.
  int? saidTo;

  /// Why its next agent didn't come in, for a move that failed, which
  /// shows no line and keeps nothing for going back: the chat is
  /// [from]'s again. Null for every other.
  String? failure;

  /// Whether it failed before [from] stopped (S738): refused as its
  /// message came, as for an agent that isn't signed in, for a member
  /// alone, whose coordinator is told. Nothing of the chat changed.
  bool refused;

  /// When its line went into a member's coordinator's agent, typed in;
  /// null while it's owed, and set as it's written for a chat of no
  /// team.
  DateTime? toldAt;

  /// When its first message went into [to], the note ahead of it
  /// (S650, page 112's `#gets-a`); null while it's owed.
  DateTime? notedAt;

  /// The commands [from] had left running, which ended with its terminal
  /// (S707), as its record names each, oldest first: what the note tells
  /// [to] of them. Null for none.
  List<String>? ended;

  /// When that terminal ended, where that was before the move, as one you
  /// paused; null for one the move itself stopped, at [at].
  DateTime? endedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatHandover]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatHandover copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    DateTime? inAt = const _is.$UndefinedDateTime(),
    _i36msw6e.AgentKind? from,
    _i36msw6e.AgentKind? to,
    String? model,
    String? effort,
    String? by,
    String? fromSession,
    String? fromModel,
    String? fromEffort,
    String? fromPermissionMode,
    int? fromSubscriptionId,
    bool? fromLaunchKept,
    String? fromRole,
    String? fromRoleBody,
    DateTime? fromPinnedAt = const _is.$UndefinedDateTime(),
    String? fromPinnedBy,
    DateTime? fromSubscriptionPickedAt = const _is.$UndefinedDateTime(),
    String? fromFreshFrom,
    String? fromSkillsHash,
    String? fromLeftOutHash,
    int? saidTo,
    String? failure,
    bool? refused,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    DateTime? notedAt = const _is.$UndefinedDateTime(),
    List<String>? ended = const _is.$UndefinedList<String>(),
    DateTime? endedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatHandover',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      if (inAt != null) 'inAt': inAt?.toJson(),
      'from': from.toJson(),
      'to': to.toJson(),
      'model': model,
      'effort': effort,
      if (by != null) 'by': by,
      if (fromSession != null) 'fromSession': fromSession,
      if (fromModel != null) 'fromModel': fromModel,
      if (fromEffort != null) 'fromEffort': fromEffort,
      if (fromPermissionMode != null) 'fromPermissionMode': fromPermissionMode,
      if (fromSubscriptionId != null) 'fromSubscriptionId': fromSubscriptionId,
      'fromLaunchKept': fromLaunchKept,
      if (fromRole != null) 'fromRole': fromRole,
      if (fromRoleBody != null) 'fromRoleBody': fromRoleBody,
      if (fromPinnedAt != null) 'fromPinnedAt': fromPinnedAt?.toJson(),
      if (fromPinnedBy != null) 'fromPinnedBy': fromPinnedBy,
      if (fromSubscriptionPickedAt != null)
        'fromSubscriptionPickedAt': fromSubscriptionPickedAt?.toJson(),
      if (fromFreshFrom != null) 'fromFreshFrom': fromFreshFrom,
      if (fromSkillsHash != null) 'fromSkillsHash': fromSkillsHash,
      if (fromLeftOutHash != null) 'fromLeftOutHash': fromLeftOutHash,
      if (saidTo != null) 'saidTo': saidTo,
      if (failure != null) 'failure': failure,
      'refused': refused,
      if (toldAt != null) 'toldAt': toldAt?.toJson(),
      if (notedAt != null) 'notedAt': notedAt?.toJson(),
      if (ended != null) 'ended': ended?.toJson(),
      if (endedAt != null) 'endedAt': endedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChatHandoverInclude include() {
    return ChatHandoverInclude._();
  }

  static ChatHandoverIncludeList includeList({
    _is.WhereExpressionBuilder<ChatHandoverTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    ChatHandoverInclude? include,
  }) {
    return ChatHandoverIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatHandoverImpl extends ChatHandover {
  _ChatHandoverImpl({
    int? id,
    required int chatId,
    required DateTime at,
    DateTime? inAt,
    required _i36msw6e.AgentKind from,
    required _i36msw6e.AgentKind to,
    required String model,
    required String effort,
    String? by,
    String? fromSession,
    String? fromModel,
    String? fromEffort,
    String? fromPermissionMode,
    int? fromSubscriptionId,
    bool? fromLaunchKept,
    String? fromRole,
    String? fromRoleBody,
    DateTime? fromPinnedAt,
    String? fromPinnedBy,
    DateTime? fromSubscriptionPickedAt,
    String? fromFreshFrom,
    String? fromSkillsHash,
    String? fromLeftOutHash,
    int? saidTo,
    String? failure,
    bool? refused,
    DateTime? toldAt,
    DateTime? notedAt,
    List<String>? ended,
    DateTime? endedAt,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         inAt: inAt,
         from: from,
         to: to,
         model: model,
         effort: effort,
         by: by,
         fromSession: fromSession,
         fromModel: fromModel,
         fromEffort: fromEffort,
         fromPermissionMode: fromPermissionMode,
         fromSubscriptionId: fromSubscriptionId,
         fromLaunchKept: fromLaunchKept,
         fromRole: fromRole,
         fromRoleBody: fromRoleBody,
         fromPinnedAt: fromPinnedAt,
         fromPinnedBy: fromPinnedBy,
         fromSubscriptionPickedAt: fromSubscriptionPickedAt,
         fromFreshFrom: fromFreshFrom,
         fromSkillsHash: fromSkillsHash,
         fromLeftOutHash: fromLeftOutHash,
         saidTo: saidTo,
         failure: failure,
         refused: refused,
         toldAt: toldAt,
         notedAt: notedAt,
         ended: ended,
         endedAt: endedAt,
       );

  /// Returns a shallow copy of this [ChatHandover]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatHandover copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    DateTime? inAt = const _is.$UndefinedDateTime(),
    _i36msw6e.AgentKind? from,
    _i36msw6e.AgentKind? to,
    String? model,
    String? effort,
    Object? by = _Undefined,
    Object? fromSession = _Undefined,
    Object? fromModel = _Undefined,
    Object? fromEffort = _Undefined,
    Object? fromPermissionMode = _Undefined,
    Object? fromSubscriptionId = _Undefined,
    bool? fromLaunchKept,
    Object? fromRole = _Undefined,
    Object? fromRoleBody = _Undefined,
    DateTime? fromPinnedAt = const _is.$UndefinedDateTime(),
    Object? fromPinnedBy = _Undefined,
    DateTime? fromSubscriptionPickedAt = const _is.$UndefinedDateTime(),
    Object? fromFreshFrom = _Undefined,
    Object? fromSkillsHash = _Undefined,
    Object? fromLeftOutHash = _Undefined,
    Object? saidTo = _Undefined,
    Object? failure = _Undefined,
    bool? refused,
    DateTime? toldAt = const _is.$UndefinedDateTime(),
    DateTime? notedAt = const _is.$UndefinedDateTime(),
    List<String>? ended = const _is.$UndefinedList<String>(),
    DateTime? endedAt = const _is.$UndefinedDateTime(),
  }) {
    return ChatHandover(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      inAt: inAt is _is.UndefinedSentinel ? this.inAt : inAt,
      from: from ?? this.from,
      to: to ?? this.to,
      model: model ?? this.model,
      effort: effort ?? this.effort,
      by: by is String? ? by : this.by,
      fromSession: fromSession is String? ? fromSession : this.fromSession,
      fromModel: fromModel is String? ? fromModel : this.fromModel,
      fromEffort: fromEffort is String? ? fromEffort : this.fromEffort,
      fromPermissionMode: fromPermissionMode is String?
          ? fromPermissionMode
          : this.fromPermissionMode,
      fromSubscriptionId: fromSubscriptionId is int?
          ? fromSubscriptionId
          : this.fromSubscriptionId,
      fromLaunchKept: fromLaunchKept ?? this.fromLaunchKept,
      fromRole: fromRole is String? ? fromRole : this.fromRole,
      fromRoleBody: fromRoleBody is String? ? fromRoleBody : this.fromRoleBody,
      fromPinnedAt: fromPinnedAt is _is.UndefinedSentinel
          ? this.fromPinnedAt
          : fromPinnedAt,
      fromPinnedBy: fromPinnedBy is String? ? fromPinnedBy : this.fromPinnedBy,
      fromSubscriptionPickedAt:
          fromSubscriptionPickedAt is _is.UndefinedSentinel
          ? this.fromSubscriptionPickedAt
          : fromSubscriptionPickedAt,
      fromFreshFrom: fromFreshFrom is String?
          ? fromFreshFrom
          : this.fromFreshFrom,
      fromSkillsHash: fromSkillsHash is String?
          ? fromSkillsHash
          : this.fromSkillsHash,
      fromLeftOutHash: fromLeftOutHash is String?
          ? fromLeftOutHash
          : this.fromLeftOutHash,
      saidTo: saidTo is int? ? saidTo : this.saidTo,
      failure: failure is String? ? failure : this.failure,
      refused: refused ?? this.refused,
      toldAt: toldAt is _is.UndefinedSentinel ? this.toldAt : toldAt,
      notedAt: notedAt is _is.UndefinedSentinel ? this.notedAt : notedAt,
      ended: ended is _is.UndefinedSentinel
          ? this.ended?.map((e0) => e0).toList()
          : ended,
      endedAt: endedAt is _is.UndefinedSentinel ? this.endedAt : endedAt,
    );
  }
}

class ChatHandoverUpdateTable extends _is.UpdateTable<ChatHandoverTable> {
  ChatHandoverUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> inAt(DateTime? value) => _is.ColumnValue(
    table.inAt,
    value,
  );

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> from(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.from,
    value,
  );

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> to(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.to,
    value,
  );

  _is.ColumnValue<String, String> model(String value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<String, String> effort(String value) => _is.ColumnValue(
    table.effort,
    value,
  );

  _is.ColumnValue<String, String> by(String? value) => _is.ColumnValue(
    table.by,
    value,
  );

  _is.ColumnValue<String, String> fromSession(String? value) => _is.ColumnValue(
    table.fromSession,
    value,
  );

  _is.ColumnValue<String, String> fromModel(String? value) => _is.ColumnValue(
    table.fromModel,
    value,
  );

  _is.ColumnValue<String, String> fromEffort(String? value) => _is.ColumnValue(
    table.fromEffort,
    value,
  );

  _is.ColumnValue<String, String> fromPermissionMode(String? value) =>
      _is.ColumnValue(
        table.fromPermissionMode,
        value,
      );

  _is.ColumnValue<int, int> fromSubscriptionId(int? value) => _is.ColumnValue(
    table.fromSubscriptionId,
    value,
  );

  _is.ColumnValue<bool, bool> fromLaunchKept(bool value) => _is.ColumnValue(
    table.fromLaunchKept,
    value,
  );

  _is.ColumnValue<String, String> fromRole(String? value) => _is.ColumnValue(
    table.fromRole,
    value,
  );

  _is.ColumnValue<String, String> fromRoleBody(String? value) =>
      _is.ColumnValue(
        table.fromRoleBody,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> fromPinnedAt(DateTime? value) =>
      _is.ColumnValue(
        table.fromPinnedAt,
        value,
      );

  _is.ColumnValue<String, String> fromPinnedBy(String? value) =>
      _is.ColumnValue(
        table.fromPinnedBy,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> fromSubscriptionPickedAt(
    DateTime? value,
  ) => _is.ColumnValue(
    table.fromSubscriptionPickedAt,
    value,
  );

  _is.ColumnValue<String, String> fromFreshFrom(String? value) =>
      _is.ColumnValue(
        table.fromFreshFrom,
        value,
      );

  _is.ColumnValue<String, String> fromSkillsHash(String? value) =>
      _is.ColumnValue(
        table.fromSkillsHash,
        value,
      );

  _is.ColumnValue<String, String> fromLeftOutHash(String? value) =>
      _is.ColumnValue(
        table.fromLeftOutHash,
        value,
      );

  _is.ColumnValue<int, int> saidTo(int? value) => _is.ColumnValue(
    table.saidTo,
    value,
  );

  _is.ColumnValue<String, String> failure(String? value) => _is.ColumnValue(
    table.failure,
    value,
  );

  _is.ColumnValue<bool, bool> refused(bool value) => _is.ColumnValue(
    table.refused,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> toldAt(DateTime? value) =>
      _is.ColumnValue(
        table.toldAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> notedAt(DateTime? value) =>
      _is.ColumnValue(
        table.notedAt,
        value,
      );

  _is.ColumnValue<List<String>, List<String>> ended(List<String>? value) =>
      _is.ColumnValue(
        table.ended,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> endedAt(DateTime? value) =>
      _is.ColumnValue(
        table.endedAt,
        value,
      );
}

class ChatHandoverTable extends _is.Table<int?> {
  ChatHandoverTable({super.tableRelation}) : super(tableName: 'chat_handover') {
    updateTable = ChatHandoverUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    inAt = _is.ColumnDateTime(
      'inAt',
      this,
    );
    from = _is.ColumnEnum(
      'from',
      this,
      _is.EnumSerialization.byName,
    );
    to = _is.ColumnEnum(
      'to',
      this,
      _is.EnumSerialization.byName,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    effort = _is.ColumnString(
      'effort',
      this,
    );
    by = _is.ColumnString(
      'by',
      this,
    );
    fromSession = _is.ColumnString(
      'fromSession',
      this,
    );
    fromModel = _is.ColumnString(
      'fromModel',
      this,
    );
    fromEffort = _is.ColumnString(
      'fromEffort',
      this,
    );
    fromPermissionMode = _is.ColumnString(
      'fromPermissionMode',
      this,
    );
    fromSubscriptionId = _is.ColumnInt(
      'fromSubscriptionId',
      this,
    );
    fromLaunchKept = _is.ColumnBool(
      'fromLaunchKept',
      this,
      hasDefault: true,
    );
    fromRole = _is.ColumnString(
      'fromRole',
      this,
    );
    fromRoleBody = _is.ColumnString(
      'fromRoleBody',
      this,
    );
    fromPinnedAt = _is.ColumnDateTime(
      'fromPinnedAt',
      this,
    );
    fromPinnedBy = _is.ColumnString(
      'fromPinnedBy',
      this,
    );
    fromSubscriptionPickedAt = _is.ColumnDateTime(
      'fromSubscriptionPickedAt',
      this,
    );
    fromFreshFrom = _is.ColumnString(
      'fromFreshFrom',
      this,
    );
    fromSkillsHash = _is.ColumnString(
      'fromSkillsHash',
      this,
    );
    fromLeftOutHash = _is.ColumnString(
      'fromLeftOutHash',
      this,
    );
    saidTo = _is.ColumnInt(
      'saidTo',
      this,
    );
    failure = _is.ColumnString(
      'failure',
      this,
    );
    refused = _is.ColumnBool(
      'refused',
      this,
      hasDefault: true,
    );
    toldAt = _is.ColumnDateTime(
      'toldAt',
      this,
    );
    notedAt = _is.ColumnDateTime(
      'notedAt',
      this,
    );
    ended = _is.ColumnSerializable<List<String>>(
      'ended',
      this,
    );
    endedAt = _is.ColumnDateTime(
      'endedAt',
      this,
    );
  }

  late final ChatHandoverUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// When the move began, its first agent stopped, in UTC: its line's
  /// time.
  late final _is.ColumnDateTime at;

  /// When its next agent came in, in UTC; null while it moves, and for a
  /// move that failed, which shows no line.
  late final _is.ColumnDateTime inAt;

  late final _is.ColumnEnum<_i36msw6e.AgentKind> from;

  late final _is.ColumnEnum<_i36msw6e.AgentKind> to;

  /// What [to] runs on, the model by its card's name.
  late final _is.ColumnString model;

  late final _is.ColumnString effort;

  /// Who picked it: `coordinator` for a member's coordinator; null for
  /// you.
  late final _is.ColumnString by;

  /// What [from] left: the session it ran, the model, effort and
  /// permission mode it ran with, and the subscription it ran on, its
  /// id, null for Main; the chat goes back to them.
  late final _is.ColumnString fromSession;

  late final _is.ColumnString fromModel;

  late final _is.ColumnString fromEffort;

  late final _is.ColumnString fromPermissionMode;

  late final _is.ColumnInt fromSubscriptionId;

  /// The rest of the row [from] left, that the move writes over: its
  /// launch's choice kept, its role and that role's words, its pin, by
  /// whom, its subscription's pick, the session its Start fresh came
  /// from, and its skills' hashes. A move that fails puts them back, and
  /// the chat is [from]'s as it was.
  late final _is.ColumnBool fromLaunchKept;

  late final _is.ColumnString fromRole;

  late final _is.ColumnString fromRoleBody;

  late final _is.ColumnDateTime fromPinnedAt;

  late final _is.ColumnString fromPinnedBy;

  late final _is.ColumnDateTime fromSubscriptionPickedAt;

  late final _is.ColumnString fromFreshFrom;

  late final _is.ColumnString fromSkillsHash;

  late final _is.ColumnString fromLeftOutHash;

  /// Where what was said ended as [from] left (S649's mark): what it
  /// missed starts there when the chat goes back to it; null for none
  /// known.
  late final _is.ColumnInt saidTo;

  /// Why its next agent didn't come in, for a move that failed, which
  /// shows no line and keeps nothing for going back: the chat is
  /// [from]'s again. Null for every other.
  late final _is.ColumnString failure;

  /// Whether it failed before [from] stopped (S738): refused as its
  /// message came, as for an agent that isn't signed in, for a member
  /// alone, whose coordinator is told. Nothing of the chat changed.
  late final _is.ColumnBool refused;

  /// When its line went into a member's coordinator's agent, typed in;
  /// null while it's owed, and set as it's written for a chat of no
  /// team.
  late final _is.ColumnDateTime toldAt;

  /// When its first message went into [to], the note ahead of it
  /// (S650, page 112's `#gets-a`); null while it's owed.
  late final _is.ColumnDateTime notedAt;

  /// The commands [from] had left running, which ended with its terminal
  /// (S707), as its record names each, oldest first: what the note tells
  /// [to] of them. Null for none.
  late final _is.ColumnSerializable<List<String>> ended;

  /// When that terminal ended, where that was before the move, as one you
  /// paused; null for one the move itself stopped, at [at].
  late final _is.ColumnDateTime endedAt;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    inAt,
    from,
    to,
    model,
    effort,
    by,
    fromSession,
    fromModel,
    fromEffort,
    fromPermissionMode,
    fromSubscriptionId,
    fromLaunchKept,
    fromRole,
    fromRoleBody,
    fromPinnedAt,
    fromPinnedBy,
    fromSubscriptionPickedAt,
    fromFreshFrom,
    fromSkillsHash,
    fromLeftOutHash,
    saidTo,
    failure,
    refused,
    toldAt,
    notedAt,
    ended,
    endedAt,
  ];
}

class ChatHandoverInclude extends _is.IncludeObject {
  ChatHandoverInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatHandover.t;
}

class ChatHandoverIncludeList extends _is.IncludeList {
  ChatHandoverIncludeList._({
    _is.WhereExpressionBuilder<ChatHandoverTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatHandover.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatHandover.t;
}

class ChatHandoverRepository {
  const ChatHandoverRepository._();

  /// Returns a list of [ChatHandover]s matching the given query parameters.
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
  Future<List<ChatHandover>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatHandoverTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatHandover>(
      where: where?.call(ChatHandover.t),
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatHandover]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatHandover.t`.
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
  _ida.Stream<List<ChatHandover>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatHandoverTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatHandover>(
      where: where?.call(ChatHandover.t),
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatHandover] matching the given query parameters.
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
  Future<ChatHandover?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatHandoverTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatHandover>(
      where: where?.call(ChatHandover.t),
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatHandover] by its [id] or null if no such row exists.
  Future<ChatHandover?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatHandover>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatHandover]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatHandover]s will have their `id` fields set.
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
  Future<List<ChatHandover>> insert(
    _is.DatabaseSession session,
    List<ChatHandover> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatHandover>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatHandover] and returns the inserted row.
  ///
  /// The returned [ChatHandover] will have its `id` field set.
  Future<ChatHandover> insertRow(
    _is.DatabaseSession session,
    ChatHandover row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatHandover>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatHandover]s in the list and returns the resulting rows.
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
  /// The returned [ChatHandover]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatHandover>> upsert(
    _is.DatabaseSession session,
    List<ChatHandover> rows, {
    required _is.ColumnSelections<ChatHandoverTable> conflictColumns,
    _is.ColumnSelections<ChatHandoverTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatHandoverTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatHandover>(
      rows,
      conflictColumns: conflictColumns(ChatHandover.t),
      updateColumns: updateColumns?.call(ChatHandover.t),
      updateWhere: updateWhere?.call(ChatHandover.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatHandover] and returns the resulting row.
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
  /// The returned [ChatHandover] will have its `id` field set.
  Future<ChatHandover?> upsertRow(
    _is.DatabaseSession session,
    ChatHandover row, {
    required _is.ColumnSelections<ChatHandoverTable> conflictColumns,
    _is.ColumnSelections<ChatHandoverTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatHandoverTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatHandover>(
      row,
      conflictColumns: conflictColumns(ChatHandover.t),
      updateColumns: updateColumns?.call(ChatHandover.t),
      updateWhere: updateWhere?.call(ChatHandover.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatHandover]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatHandover>> update(
    _is.DatabaseSession session,
    List<ChatHandover> rows, {
    _is.ColumnSelections<ChatHandoverTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatHandover>(
      rows,
      columns: columns?.call(ChatHandover.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatHandover]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatHandover> updateRow(
    _is.DatabaseSession session,
    ChatHandover row, {
    _is.ColumnSelections<ChatHandoverTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatHandover>(
      row,
      columns: columns?.call(ChatHandover.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatHandover] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatHandover?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatHandoverUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatHandover>(
      id,
      columnValues: columnValues(ChatHandover.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatHandover]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatHandover>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatHandoverUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatHandoverTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatHandover>(
      columnValues: columnValues(ChatHandover.t.updateTable),
      where: where(ChatHandover.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatHandover]s in the list and returns the deleted rows.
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
  Future<List<ChatHandover>> delete(
    _is.DatabaseSession session,
    List<ChatHandover> rows, {
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatHandover>(
      rows,
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatHandover].
  Future<ChatHandover> deleteRow(
    _is.DatabaseSession session,
    ChatHandover row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatHandover>(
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
  Future<List<ChatHandover>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatHandoverTable> where,
    _is.OrderByBuilder<ChatHandoverTable>? orderBy,
    _is.OrderByListBuilder<ChatHandoverTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatHandover>(
      where: where(ChatHandover.t),
      orderBy: orderBy?.call(ChatHandover.t),
      orderByList: orderByList?.call(ChatHandover.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatHandoverTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatHandover>(
      where: where?.call(ChatHandover.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatHandover] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatHandoverTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatHandover>(
      where: where(ChatHandover.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
