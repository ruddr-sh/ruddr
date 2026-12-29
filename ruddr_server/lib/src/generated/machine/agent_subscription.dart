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
import '../machine/subscription_plan.dart' as _idjx4ap3;
import '../machine/usage_window.dart' as _iig8yivk;

/// One of an agent's subscriptions other than Main (S203; subscriptions.md,
/// One setup), its agent's by [agentKind] (S319): its name, and its
/// credential, which a chat that runs on it gets as its process starts:
/// Claude's the token `claude setup-token` gave as it signed in as that
/// account, never in a command line or hc's records; Grok's the login file
/// its process names, which its own login writes and refreshes in place.
/// Main is each agent's stored login, and has no row. Never sent: the wire
/// gives each as a ProviderSubscription, with no credential. One removed
/// keeps its row, its credential gone, so its id is never another's: a
/// chat, a terminal's label and a reading that name it never name a
/// subscription added after. Its table keeps the name it had while it held
/// Claude's alone, so the rows from then stay.
abstract class AgentSubscription
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  AgentSubscription._({
    this.id,
    _i36msw6e.AgentKind? agentKind,
    required this.name,
    required this.token,
    this.loginFile,
    required this.addedAt,
    this.tokenEndsAt,
    this.unconfirmedSince,
    this.refusedAt,
    this.refusedWith,
    this.removedAt,
    this.windows,
    this.readAt,
    this.accountWindows,
    this.plan,
    this.planAskedAt,
    this.planQuestionId,
  }) : agentKind = agentKind ?? _i36msw6e.AgentKind.claude;

  factory AgentSubscription({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    required String name,
    required String token,
    String? loginFile,
    required DateTime addedAt,
    DateTime? tokenEndsAt,
    DateTime? unconfirmedSince,
    DateTime? refusedAt,
    int? refusedWith,
    DateTime? removedAt,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
    List<_iig8yivk.UsageWindow>? accountWindows,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? planAskedAt,
    int? planQuestionId,
  }) = _AgentSubscriptionImpl;

  factory AgentSubscription.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentSubscription(
      id: jsonSerialization['id'] as int?,
      agentKind: jsonSerialization['agentKind'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['agentKind'] as String),
            ),
      name: jsonSerialization['name'] as String,
      token: jsonSerialization['token'] as String,
      loginFile: jsonSerialization['loginFile'] as String?,
      addedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['addedAt']),
      tokenEndsAt: jsonSerialization['tokenEndsAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['tokenEndsAt'],
            ),
      unconfirmedSince: jsonSerialization['unconfirmedSince'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['unconfirmedSince'],
            ),
      refusedAt: jsonSerialization['refusedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['refusedAt']),
      refusedWith: jsonSerialization['refusedWith'] as int?,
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
      accountWindows: jsonSerialization['accountWindows'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iig8yivk.UsageWindow>>(
              jsonSerialization['accountWindows'],
            ),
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

  static final t = AgentSubscriptionTable();

  static const db = AgentSubscriptionRepository._();

  @override
  int? id;

  /// The agent whose subscription it is (S319): Claude's, as each was
  /// before, or another's whose program takes one
  /// (AgentProgram.credentialVariable), as Grok's.
  _i36msw6e.AgentKind agentKind;

  /// Its name, as you gave it, such as Second: one of its agent's own,
  /// never Main.
  String name;

  /// Its token, a secret, server-only as the class is: never sent, logged
  /// or put in a mail; empty once it's removed, and for one whose
  /// credential is a login file ([loginFile]).
  String token;

  /// The path of its login file, for an agent whose subscriptions are
  /// login files (AgentProgram.credentialIsFile; S319), as Grok's: in the
  /// server's own folder, readable by you alone; null for a token's, and
  /// once it's removed.
  String? loginFile;

  /// When it was added, its credential checked.
  DateTime addedAt;

  /// When its token ends: a year after it was added, as `claude
  /// setup-token`'s tokens last; null for a login file, which its agent
  /// refreshes itself.
  DateTime? tokenEndsAt;

  /// When it was kept with its token not confirmed (S779): Claude hadn't
  /// answered its check as Add had to answer you. Null once Claude took
  /// it, for a login file, which its own login confirms, and for one from
  /// before S779.
  DateTime? unconfirmedSince;

  /// When Claude refused its token after it was kept unconfirmed (S779):
  /// it's removed from then ([removedAt]), and Providers says why in its
  /// place, until you remove that too or add one again under its name.
  /// Null for any other.
  DateTime? refusedAt;

  /// The status Claude refused its token with, as 401 (S779); null as
  /// [refusedAt] is.
  int? refusedWith;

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

  /// The account's or subscription look's last reading of each window that
  /// can start its pace over, with its own time and early restart. Chat
  /// readings leave these alone. Null before the first such reading.
  List<_iig8yivk.UsageWindow>? accountWindows;

  /// Its plan (S222), as you gave it at Add or on its row, or answered the
  /// server's question; null while unset, as for one added before S222.
  /// Add guesses nothing.
  _idjx4ap3.SubscriptionPlan? plan;

  /// When the server asked its plan (S222): the time of the first reading
  /// of an unset one, so a restart never asks for it again; null for none
  /// asked. No reading asks a set one (S245).
  DateTime? planAskedAt;

  /// The server's decision that asked its plan (S222), whose answer sets
  /// it, and sets it again after your note reopened it (A383); null while
  /// none was asked. Its row setting the plan withdraws it while it's open.
  int? planQuestionId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AgentSubscription]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AgentSubscription copyWith({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    String? name,
    String? token,
    String? loginFile,
    DateTime? addedAt,
    DateTime? tokenEndsAt = const _is.$UndefinedDateTime(),
    DateTime? unconfirmedSince = const _is.$UndefinedDateTime(),
    DateTime? refusedAt = const _is.$UndefinedDateTime(),
    int? refusedWith,
    DateTime? removedAt = const _is.$UndefinedDateTime(),
    List<_iig8yivk.UsageWindow>? windows =
        const _is.$UndefinedList<_iig8yivk.UsageWindow>(),
    DateTime? readAt = const _is.$UndefinedDateTime(),
    List<_iig8yivk.UsageWindow>? accountWindows =
        const _is.$UndefinedList<_iig8yivk.UsageWindow>(),
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? planAskedAt = const _is.$UndefinedDateTime(),
    int? planQuestionId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentSubscription',
      if (id != null) 'id': id,
      'agentKind': agentKind.toJson(),
      'name': name,
      'token': token,
      if (loginFile != null) 'loginFile': loginFile,
      'addedAt': addedAt.toJson(),
      if (tokenEndsAt != null) 'tokenEndsAt': tokenEndsAt?.toJson(),
      if (unconfirmedSince != null)
        'unconfirmedSince': unconfirmedSince?.toJson(),
      if (refusedAt != null) 'refusedAt': refusedAt?.toJson(),
      if (refusedWith != null) 'refusedWith': refusedWith,
      if (removedAt != null) 'removedAt': removedAt?.toJson(),
      if (windows != null)
        'windows': windows?.toJson(valueToJson: (v) => v.toJson()),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (accountWindows != null)
        'accountWindows': accountWindows?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (plan != null) 'plan': plan?.toJson(),
      if (planAskedAt != null) 'planAskedAt': planAskedAt?.toJson(),
      if (planQuestionId != null) 'planQuestionId': planQuestionId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AgentSubscriptionInclude include() {
    return AgentSubscriptionInclude._();
  }

  static AgentSubscriptionIncludeList includeList({
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    AgentSubscriptionInclude? include,
  }) {
    return AgentSubscriptionIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentSubscriptionImpl extends AgentSubscription {
  _AgentSubscriptionImpl({
    int? id,
    _i36msw6e.AgentKind? agentKind,
    required String name,
    required String token,
    String? loginFile,
    required DateTime addedAt,
    DateTime? tokenEndsAt,
    DateTime? unconfirmedSince,
    DateTime? refusedAt,
    int? refusedWith,
    DateTime? removedAt,
    List<_iig8yivk.UsageWindow>? windows,
    DateTime? readAt,
    List<_iig8yivk.UsageWindow>? accountWindows,
    _idjx4ap3.SubscriptionPlan? plan,
    DateTime? planAskedAt,
    int? planQuestionId,
  }) : super._(
         id: id,
         agentKind: agentKind,
         name: name,
         token: token,
         loginFile: loginFile,
         addedAt: addedAt,
         tokenEndsAt: tokenEndsAt,
         unconfirmedSince: unconfirmedSince,
         refusedAt: refusedAt,
         refusedWith: refusedWith,
         removedAt: removedAt,
         windows: windows,
         readAt: readAt,
         accountWindows: accountWindows,
         plan: plan,
         planAskedAt: planAskedAt,
         planQuestionId: planQuestionId,
       );

  /// Returns a shallow copy of this [AgentSubscription]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AgentSubscription copyWith({
    Object? id = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    String? name,
    String? token,
    Object? loginFile = _Undefined,
    DateTime? addedAt,
    DateTime? tokenEndsAt = const _is.$UndefinedDateTime(),
    DateTime? unconfirmedSince = const _is.$UndefinedDateTime(),
    DateTime? refusedAt = const _is.$UndefinedDateTime(),
    Object? refusedWith = _Undefined,
    DateTime? removedAt = const _is.$UndefinedDateTime(),
    List<_iig8yivk.UsageWindow>? windows =
        const _is.$UndefinedList<_iig8yivk.UsageWindow>(),
    DateTime? readAt = const _is.$UndefinedDateTime(),
    List<_iig8yivk.UsageWindow>? accountWindows =
        const _is.$UndefinedList<_iig8yivk.UsageWindow>(),
    Object? plan = _Undefined,
    DateTime? planAskedAt = const _is.$UndefinedDateTime(),
    Object? planQuestionId = _Undefined,
  }) {
    return AgentSubscription(
      id: id is int? ? id : this.id,
      agentKind: agentKind ?? this.agentKind,
      name: name ?? this.name,
      token: token ?? this.token,
      loginFile: loginFile is String? ? loginFile : this.loginFile,
      addedAt: addedAt ?? this.addedAt,
      tokenEndsAt: tokenEndsAt is _is.UndefinedSentinel
          ? this.tokenEndsAt
          : tokenEndsAt,
      unconfirmedSince: unconfirmedSince is _is.UndefinedSentinel
          ? this.unconfirmedSince
          : unconfirmedSince,
      refusedAt: refusedAt is _is.UndefinedSentinel
          ? this.refusedAt
          : refusedAt,
      refusedWith: refusedWith is int? ? refusedWith : this.refusedWith,
      removedAt: removedAt is _is.UndefinedSentinel
          ? this.removedAt
          : removedAt,
      windows: windows is _is.UndefinedSentinel
          ? this.windows?.map((e0) => e0.copyWith()).toList()
          : windows,
      readAt: readAt is _is.UndefinedSentinel ? this.readAt : readAt,
      accountWindows: accountWindows is _is.UndefinedSentinel
          ? this.accountWindows?.map((e0) => e0.copyWith()).toList()
          : accountWindows,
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

class AgentSubscriptionUpdateTable
    extends _is.UpdateTable<AgentSubscriptionTable> {
  AgentSubscriptionUpdateTable(super.table);

  _is.ColumnValue<_i36msw6e.AgentKind, _i36msw6e.AgentKind> agentKind(
    _i36msw6e.AgentKind value,
  ) => _is.ColumnValue(
    table.agentKind,
    value,
  );

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> token(String value) => _is.ColumnValue(
    table.token,
    value,
  );

  _is.ColumnValue<String, String> loginFile(String? value) => _is.ColumnValue(
    table.loginFile,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> addedAt(DateTime value) =>
      _is.ColumnValue(
        table.addedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> tokenEndsAt(DateTime? value) =>
      _is.ColumnValue(
        table.tokenEndsAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> unconfirmedSince(DateTime? value) =>
      _is.ColumnValue(
        table.unconfirmedSince,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> refusedAt(DateTime? value) =>
      _is.ColumnValue(
        table.refusedAt,
        value,
      );

  _is.ColumnValue<int, int> refusedWith(int? value) => _is.ColumnValue(
    table.refusedWith,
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

  _is.ColumnValue<List<_iig8yivk.UsageWindow>, List<_iig8yivk.UsageWindow>>
  accountWindows(List<_iig8yivk.UsageWindow>? value) => _is.ColumnValue(
    table.accountWindows,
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

class AgentSubscriptionTable extends _is.Table<int?> {
  AgentSubscriptionTable({super.tableRelation})
    : super(tableName: 'claude_subscription') {
    updateTable = AgentSubscriptionUpdateTable(this);
    agentKind = _is.ColumnEnum(
      'agentKind',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    token = _is.ColumnString(
      'token',
      this,
    );
    loginFile = _is.ColumnString(
      'loginFile',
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
    unconfirmedSince = _is.ColumnDateTime(
      'unconfirmedSince',
      this,
    );
    refusedAt = _is.ColumnDateTime(
      'refusedAt',
      this,
    );
    refusedWith = _is.ColumnInt(
      'refusedWith',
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
    accountWindows = _is.ColumnSerializable<List<_iig8yivk.UsageWindow>>(
      'accountWindows',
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

  late final AgentSubscriptionUpdateTable updateTable;

  /// The agent whose subscription it is (S319): Claude's, as each was
  /// before, or another's whose program takes one
  /// (AgentProgram.credentialVariable), as Grok's.
  late final _is.ColumnEnum<_i36msw6e.AgentKind> agentKind;

  /// Its name, as you gave it, such as Second: one of its agent's own,
  /// never Main.
  late final _is.ColumnString name;

  /// Its token, a secret, server-only as the class is: never sent, logged
  /// or put in a mail; empty once it's removed, and for one whose
  /// credential is a login file ([loginFile]).
  late final _is.ColumnString token;

  /// The path of its login file, for an agent whose subscriptions are
  /// login files (AgentProgram.credentialIsFile; S319), as Grok's: in the
  /// server's own folder, readable by you alone; null for a token's, and
  /// once it's removed.
  late final _is.ColumnString loginFile;

  /// When it was added, its credential checked.
  late final _is.ColumnDateTime addedAt;

  /// When its token ends: a year after it was added, as `claude
  /// setup-token`'s tokens last; null for a login file, which its agent
  /// refreshes itself.
  late final _is.ColumnDateTime tokenEndsAt;

  /// When it was kept with its token not confirmed (S779): Claude hadn't
  /// answered its check as Add had to answer you. Null once Claude took
  /// it, for a login file, which its own login confirms, and for one from
  /// before S779.
  late final _is.ColumnDateTime unconfirmedSince;

  /// When Claude refused its token after it was kept unconfirmed (S779):
  /// it's removed from then ([removedAt]), and Providers says why in its
  /// place, until you remove that too or add one again under its name.
  /// Null for any other.
  late final _is.ColumnDateTime refusedAt;

  /// The status Claude refused its token with, as 401 (S779); null as
  /// [refusedAt] is.
  late final _is.ColumnInt refusedWith;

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

  /// The account's or subscription look's last reading of each window that
  /// can start its pace over, with its own time and early restart. Chat
  /// readings leave these alone. Null before the first such reading.
  late final _is.ColumnSerializable<List<_iig8yivk.UsageWindow>> accountWindows;

  /// Its plan (S222), as you gave it at Add or on its row, or answered the
  /// server's question; null while unset, as for one added before S222.
  /// Add guesses nothing.
  late final _is.ColumnEnum<_idjx4ap3.SubscriptionPlan> plan;

  /// When the server asked its plan (S222): the time of the first reading
  /// of an unset one, so a restart never asks for it again; null for none
  /// asked. No reading asks a set one (S245).
  late final _is.ColumnDateTime planAskedAt;

  /// The server's decision that asked its plan (S222), whose answer sets
  /// it, and sets it again after your note reopened it (A383); null while
  /// none was asked. Its row setting the plan withdraws it while it's open.
  late final _is.ColumnInt planQuestionId;

  @override
  List<_is.Column> get columns => [
    id,
    agentKind,
    name,
    token,
    loginFile,
    addedAt,
    tokenEndsAt,
    unconfirmedSince,
    refusedAt,
    refusedWith,
    removedAt,
    windows,
    readAt,
    accountWindows,
    plan,
    planAskedAt,
    planQuestionId,
  ];
}

class AgentSubscriptionInclude extends _is.IncludeObject {
  AgentSubscriptionInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => AgentSubscription.t;
}

class AgentSubscriptionIncludeList extends _is.IncludeList {
  AgentSubscriptionIncludeList._({
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AgentSubscription.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AgentSubscription.t;
}

class AgentSubscriptionRepository {
  const AgentSubscriptionRepository._();

  /// Returns a list of [AgentSubscription]s matching the given query parameters.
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
  Future<List<AgentSubscription>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AgentSubscription>(
      where: where?.call(AgentSubscription.t),
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [AgentSubscription]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `AgentSubscription.t`.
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
  _ida.Stream<List<AgentSubscription>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<AgentSubscription>(
      where: where?.call(AgentSubscription.t),
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [AgentSubscription] matching the given query parameters.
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
  Future<AgentSubscription?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? where,
    int? offset,
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AgentSubscription>(
      where: where?.call(AgentSubscription.t),
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AgentSubscription] by its [id] or null if no such row exists.
  Future<AgentSubscription?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AgentSubscription>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AgentSubscription]s in the list and returns the inserted rows.
  ///
  /// The returned [AgentSubscription]s will have their `id` fields set.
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
  Future<List<AgentSubscription>> insert(
    _is.DatabaseSession session,
    List<AgentSubscription> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AgentSubscription>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AgentSubscription] and returns the inserted row.
  ///
  /// The returned [AgentSubscription] will have its `id` field set.
  Future<AgentSubscription> insertRow(
    _is.DatabaseSession session,
    AgentSubscription row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AgentSubscription>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [AgentSubscription]s in the list and returns the resulting rows.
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
  /// The returned [AgentSubscription]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AgentSubscription>> upsert(
    _is.DatabaseSession session,
    List<AgentSubscription> rows, {
    required _is.ColumnSelections<AgentSubscriptionTable> conflictColumns,
    _is.ColumnSelections<AgentSubscriptionTable>? updateColumns,
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AgentSubscription>(
      rows,
      conflictColumns: conflictColumns(AgentSubscription.t),
      updateColumns: updateColumns?.call(AgentSubscription.t),
      updateWhere: updateWhere?.call(AgentSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AgentSubscription] and returns the resulting row.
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
  /// The returned [AgentSubscription] will have its `id` field set.
  Future<AgentSubscription?> upsertRow(
    _is.DatabaseSession session,
    AgentSubscription row, {
    required _is.ColumnSelections<AgentSubscriptionTable> conflictColumns,
    _is.ColumnSelections<AgentSubscriptionTable>? updateColumns,
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AgentSubscription>(
      row,
      conflictColumns: conflictColumns(AgentSubscription.t),
      updateColumns: updateColumns?.call(AgentSubscription.t),
      updateWhere: updateWhere?.call(AgentSubscription.t),
      transaction: transaction,
    );
  }

  /// Updates all [AgentSubscription]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AgentSubscription>> update(
    _is.DatabaseSession session,
    List<AgentSubscription> rows, {
    _is.ColumnSelections<AgentSubscriptionTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AgentSubscription>(
      rows,
      columns: columns?.call(AgentSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AgentSubscription]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AgentSubscription> updateRow(
    _is.DatabaseSession session,
    AgentSubscription row, {
    _is.ColumnSelections<AgentSubscriptionTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AgentSubscription>(
      row,
      columns: columns?.call(AgentSubscription.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AgentSubscription] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AgentSubscription?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AgentSubscriptionUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AgentSubscription>(
      id,
      columnValues: columnValues(AgentSubscription.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AgentSubscription]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AgentSubscription>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AgentSubscriptionUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<AgentSubscriptionTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AgentSubscription>(
      columnValues: columnValues(AgentSubscription.t.updateTable),
      where: where(AgentSubscription.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AgentSubscription]s in the list and returns the deleted rows.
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
  Future<List<AgentSubscription>> delete(
    _is.DatabaseSession session,
    List<AgentSubscription> rows, {
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AgentSubscription>(
      rows,
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AgentSubscription].
  Future<AgentSubscription> deleteRow(
    _is.DatabaseSession session,
    AgentSubscription row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AgentSubscription>(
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
  Future<List<AgentSubscription>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AgentSubscriptionTable> where,
    _is.OrderByBuilder<AgentSubscriptionTable>? orderBy,
    _is.OrderByListBuilder<AgentSubscriptionTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AgentSubscription>(
      where: where(AgentSubscription.t),
      orderBy: orderBy?.call(AgentSubscription.t),
      orderByList: orderByList?.call(AgentSubscription.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AgentSubscriptionTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AgentSubscription>(
      where: where?.call(AgentSubscription.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AgentSubscription] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AgentSubscriptionTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AgentSubscription>(
      where: where(AgentSubscription.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
