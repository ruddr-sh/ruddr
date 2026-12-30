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
import '../agents/held_state.dart' as _il0p7wqe;
import '../agents/message_chip.dart' as _ilm8ku4h;

/// A message waiting for a chat's agent that isn't ready (SPEC §6, §21): a
/// new chat's first message, its launch's task (§8.3), one for a paused
/// agent, which resumes it, or one for an agent that waits on you, on an
/// Allow? or a question, which goes in once you answered (S755, S916); each
/// alike.
/// Typed in once, in order, when the agent is ready, and deleted once the
/// transcript holds it: the one row with a message's text the database
/// keeps. One whose agent ended first stays, [notSent] (S766).
abstract class HeldMessage
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  HeldMessage._({
    this.id,
    required this.chatId,
    required this.text,
    this.chips,
    this.caller,
    this.fromChatId,
    this.fromName,
    required this.at,
    required this.seq,
    _il0p7wqe.HeldState? state,
    this.sentAt,
    this.sentAfter,
    this.sentReports,
    this.sentMidTurn,
    this.forChatId,
    bool? wakes,
    bool? pulledBack,
    this.sendId,
    this.notSent,
  }) : state = state ?? _il0p7wqe.HeldState.waiting,
       wakes = wakes ?? true,
       pulledBack = pulledBack ?? false;

  factory HeldMessage({
    int? id,
    required int chatId,
    required String text,
    List<_ilm8ku4h.MessageChip>? chips,
    String? caller,
    int? fromChatId,
    String? fromName,
    required DateTime at,
    required int seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt,
    String? sentAfter,
    int? sentReports,
    String? sentMidTurn,
    int? forChatId,
    bool? wakes,
    bool? pulledBack,
    String? sendId,
    String? notSent,
  }) = _HeldMessageImpl;

  factory HeldMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return HeldMessage(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      text: jsonSerialization['text'] as String,
      chips: jsonSerialization['chips'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      caller: jsonSerialization['caller'] as String?,
      fromChatId: jsonSerialization['fromChatId'] as int?,
      fromName: jsonSerialization['fromName'] as String?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      seq: jsonSerialization['seq'] as int,
      state: jsonSerialization['state'] == null
          ? null
          : _il0p7wqe.HeldState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      sentAt: jsonSerialization['sentAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['sentAt']),
      sentAfter: jsonSerialization['sentAfter'] as String?,
      sentReports: jsonSerialization['sentReports'] as int?,
      sentMidTurn: jsonSerialization['sentMidTurn'] as String?,
      forChatId: jsonSerialization['forChatId'] as int?,
      wakes: jsonSerialization['wakes'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['wakes']),
      pulledBack: jsonSerialization['pulledBack'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['pulledBack']),
      sendId: jsonSerialization['sendId'] as String?,
      notSent: jsonSerialization['notSent'] as String?,
    );
  }

  static final t = HeldMessageTable();

  static const db = HeldMessageRepository._();

  @override
  int? id;

  int chatId;

  String text;

  /// The skills, commands and files you picked in it (S757), where each
  /// stands in [text], written in the form of the agent it goes to: once
  /// that's another, as its chat moves to one, it's written again in that
  /// one's (S804). Null for none, and for one held from before S757.
  List<_ilm8ku4h.MessageChip>? chips;

  /// Where it was sent from, or null for yours: its sender's terminal
  /// then, `t7`, or its chat's own address, `chat:7`, for one with none
  /// (SPEC §9.4, §20).
  String? caller;

  /// The chat that sent it (S684), whose live terminal as it's typed names
  /// it, whatever terminal it was sent from: hc's restart ends that one.
  /// Null for yours, for a terminal no chat's agent ran in, and for one
  /// held from before S684. No relation: it outlives its sender's delete.
  int? fromChatId;

  /// The name its sender's chat showed as it sent it, which names it once
  /// that chat is deleted; null for yours and for a chat that showed none.
  String? fromName;

  /// When it was sent.
  DateTime at;

  /// Its place in the order the server received its chat's messages
  /// (§21): they go in, and come back after a restart, in that order,
  /// whenever their inserts land.
  int seq;

  /// Where it is: waiting, going in, or typed and not yet in the
  /// transcript (§21).
  _il0p7wqe.HeldState state;

  /// When it was marked going: the transcript's lines from then on can
  /// hold it.
  DateTime? sentAt;

  /// Where its chat's transcript was read to as it was marked going (S674;
  /// TranscriptPlace), as `<offset>:<path>`: the lines past it can hold it,
  /// whatever their dates. Null for one a server before S674 marked, which
  /// goes by [sentAt].
  String? sentAfter;

  /// How many status reports its agent's terminal had given as it was marked
  /// going (S750): a working one since tells its agent worked after it. Null
  /// for one a server before S750 marked.
  int? sentReports;

  /// The newest line its agent's record held as it was marked going with a
  /// turn under way (S750), as [sentAfter] is kept: that turn's end comes
  /// past it, and past its own line. Null for one marked at rest.
  String? sentMidTurn;

  /// The paused team member an @ in it named (§21), which resumed for it:
  /// it waits until that one is ready, then goes into its own chat.
  int? forChatId;

  /// Whether it resumes its paused agent: not another agent's message to
  /// one of a pausing coordinator's team, which waits for that one's next
  /// resume (§21).
  bool wakes;

  /// Whether Up pulled it back out of Claude's queue with yours (S57):
  /// another agent's message, the server's typed note or hc's notice, its
  /// text whole, wrapper and all, typed back as it is. It never shows, as
  /// in Claude's queue, and goes once hc takes it; but one that names its
  /// sender ([caller]) has its words alone, and stays until its agent took it,
  /// so that its sender hears where it never went in (S934).
  bool pulledBack;

  /// The id the app sent it with (S307): its line, once the transcript
  /// holds it, proves that send typed.
  String? sendId;

  /// Why it never went in (S766): its agent ended first. Yours stands in
  /// its chat as Not sent, and goes only by your hand; another agent's
  /// waits for its sender to be told. Null while it waits or goes in.
  String? notSent;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [HeldMessage]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  HeldMessage copyWith({
    int? id,
    int? chatId,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    String? caller,
    int? fromChatId,
    String? fromName,
    DateTime? at,
    int? seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt = const _is.$UndefinedDateTime(),
    String? sentAfter,
    int? sentReports,
    String? sentMidTurn,
    int? forChatId,
    bool? wakes,
    bool? pulledBack,
    String? sendId,
    String? notSent,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HeldMessage',
      if (id != null) 'id': id,
      'chatId': chatId,
      'text': text,
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (caller != null) 'caller': caller,
      if (fromChatId != null) 'fromChatId': fromChatId,
      if (fromName != null) 'fromName': fromName,
      'at': at.toJson(),
      'seq': seq,
      'state': state.toJson(),
      if (sentAt != null) 'sentAt': sentAt?.toJson(),
      if (sentAfter != null) 'sentAfter': sentAfter,
      if (sentReports != null) 'sentReports': sentReports,
      if (sentMidTurn != null) 'sentMidTurn': sentMidTurn,
      if (forChatId != null) 'forChatId': forChatId,
      'wakes': wakes,
      'pulledBack': pulledBack,
      if (sendId != null) 'sendId': sendId,
      if (notSent != null) 'notSent': notSent,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'HeldMessage',
      if (id != null) 'id': id,
      'chatId': chatId,
      'text': text,
      if (caller != null) 'caller': caller,
      'at': at.toJson(),
      'seq': seq,
      'state': state.toJson(),
      if (sentAt != null) 'sentAt': sentAt?.toJson(),
      if (forChatId != null) 'forChatId': forChatId,
      'wakes': wakes,
      'pulledBack': pulledBack,
    };
  }

  static HeldMessageInclude include() {
    return HeldMessageInclude._();
  }

  static HeldMessageIncludeList includeList({
    _is.WhereExpressionBuilder<HeldMessageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    HeldMessageInclude? include,
  }) {
    return HeldMessageIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _HeldMessageImpl extends HeldMessage {
  _HeldMessageImpl({
    int? id,
    required int chatId,
    required String text,
    List<_ilm8ku4h.MessageChip>? chips,
    String? caller,
    int? fromChatId,
    String? fromName,
    required DateTime at,
    required int seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt,
    String? sentAfter,
    int? sentReports,
    String? sentMidTurn,
    int? forChatId,
    bool? wakes,
    bool? pulledBack,
    String? sendId,
    String? notSent,
  }) : super._(
         id: id,
         chatId: chatId,
         text: text,
         chips: chips,
         caller: caller,
         fromChatId: fromChatId,
         fromName: fromName,
         at: at,
         seq: seq,
         state: state,
         sentAt: sentAt,
         sentAfter: sentAfter,
         sentReports: sentReports,
         sentMidTurn: sentMidTurn,
         forChatId: forChatId,
         wakes: wakes,
         pulledBack: pulledBack,
         sendId: sendId,
         notSent: notSent,
       );

  /// Returns a shallow copy of this [HeldMessage]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  HeldMessage copyWith({
    Object? id = _Undefined,
    int? chatId,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? caller = _Undefined,
    Object? fromChatId = _Undefined,
    Object? fromName = _Undefined,
    DateTime? at,
    int? seq,
    _il0p7wqe.HeldState? state,
    DateTime? sentAt = const _is.$UndefinedDateTime(),
    Object? sentAfter = _Undefined,
    Object? sentReports = _Undefined,
    Object? sentMidTurn = _Undefined,
    Object? forChatId = _Undefined,
    bool? wakes,
    bool? pulledBack,
    Object? sendId = _Undefined,
    Object? notSent = _Undefined,
  }) {
    return HeldMessage(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      text: text ?? this.text,
      chips: chips is _is.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      caller: caller is String? ? caller : this.caller,
      fromChatId: fromChatId is int? ? fromChatId : this.fromChatId,
      fromName: fromName is String? ? fromName : this.fromName,
      at: at ?? this.at,
      seq: seq ?? this.seq,
      state: state ?? this.state,
      sentAt: sentAt is _is.UndefinedSentinel ? this.sentAt : sentAt,
      sentAfter: sentAfter is String? ? sentAfter : this.sentAfter,
      sentReports: sentReports is int? ? sentReports : this.sentReports,
      sentMidTurn: sentMidTurn is String? ? sentMidTurn : this.sentMidTurn,
      forChatId: forChatId is int? ? forChatId : this.forChatId,
      wakes: wakes ?? this.wakes,
      pulledBack: pulledBack ?? this.pulledBack,
      sendId: sendId is String? ? sendId : this.sendId,
      notSent: notSent is String? ? notSent : this.notSent,
    );
  }
}

class HeldMessageUpdateTable extends _is.UpdateTable<HeldMessageTable> {
  HeldMessageUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> text(String value) => _is.ColumnValue(
    table.text,
    value,
  );

  _is.ColumnValue<List<_ilm8ku4h.MessageChip>, List<_ilm8ku4h.MessageChip>>
  chips(List<_ilm8ku4h.MessageChip>? value) => _is.ColumnValue(
    table.chips,
    value,
  );

  _is.ColumnValue<String, String> caller(String? value) => _is.ColumnValue(
    table.caller,
    value,
  );

  _is.ColumnValue<int, int> fromChatId(int? value) => _is.ColumnValue(
    table.fromChatId,
    value,
  );

  _is.ColumnValue<String, String> fromName(String? value) => _is.ColumnValue(
    table.fromName,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<int, int> seq(int value) => _is.ColumnValue(
    table.seq,
    value,
  );

  _is.ColumnValue<_il0p7wqe.HeldState, _il0p7wqe.HeldState> state(
    _il0p7wqe.HeldState value,
  ) => _is.ColumnValue(
    table.state,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> sentAt(DateTime? value) =>
      _is.ColumnValue(
        table.sentAt,
        value,
      );

  _is.ColumnValue<String, String> sentAfter(String? value) => _is.ColumnValue(
    table.sentAfter,
    value,
  );

  _is.ColumnValue<int, int> sentReports(int? value) => _is.ColumnValue(
    table.sentReports,
    value,
  );

  _is.ColumnValue<String, String> sentMidTurn(String? value) => _is.ColumnValue(
    table.sentMidTurn,
    value,
  );

  _is.ColumnValue<int, int> forChatId(int? value) => _is.ColumnValue(
    table.forChatId,
    value,
  );

  _is.ColumnValue<bool, bool> wakes(bool value) => _is.ColumnValue(
    table.wakes,
    value,
  );

  _is.ColumnValue<bool, bool> pulledBack(bool value) => _is.ColumnValue(
    table.pulledBack,
    value,
  );

  _is.ColumnValue<String, String> sendId(String? value) => _is.ColumnValue(
    table.sendId,
    value,
  );

  _is.ColumnValue<String, String> notSent(String? value) => _is.ColumnValue(
    table.notSent,
    value,
  );
}

class HeldMessageTable extends _is.Table<int?> {
  HeldMessageTable({super.tableRelation}) : super(tableName: 'held_message') {
    updateTable = HeldMessageUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    text = _is.ColumnString(
      'text',
      this,
    );
    chips = _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>>(
      'chips',
      this,
    );
    caller = _is.ColumnString(
      'caller',
      this,
    );
    fromChatId = _is.ColumnInt(
      'fromChatId',
      this,
    );
    fromName = _is.ColumnString(
      'fromName',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    seq = _is.ColumnInt(
      'seq',
      this,
    );
    state = _is.ColumnEnum(
      'state',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    sentAt = _is.ColumnDateTime(
      'sentAt',
      this,
    );
    sentAfter = _is.ColumnString(
      'sentAfter',
      this,
    );
    sentReports = _is.ColumnInt(
      'sentReports',
      this,
    );
    sentMidTurn = _is.ColumnString(
      'sentMidTurn',
      this,
    );
    forChatId = _is.ColumnInt(
      'forChatId',
      this,
    );
    wakes = _is.ColumnBool(
      'wakes',
      this,
      hasDefault: true,
    );
    pulledBack = _is.ColumnBool(
      'pulledBack',
      this,
      hasDefault: true,
    );
    sendId = _is.ColumnString(
      'sendId',
      this,
    );
    notSent = _is.ColumnString(
      'notSent',
      this,
    );
  }

  late final HeldMessageUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  late final _is.ColumnString text;

  /// The skills, commands and files you picked in it (S757), where each
  /// stands in [text], written in the form of the agent it goes to: once
  /// that's another, as its chat moves to one, it's written again in that
  /// one's (S804). Null for none, and for one held from before S757.
  late final _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>> chips;

  /// Where it was sent from, or null for yours: its sender's terminal
  /// then, `t7`, or its chat's own address, `chat:7`, for one with none
  /// (SPEC §9.4, §20).
  late final _is.ColumnString caller;

  /// The chat that sent it (S684), whose live terminal as it's typed names
  /// it, whatever terminal it was sent from: hc's restart ends that one.
  /// Null for yours, for a terminal no chat's agent ran in, and for one
  /// held from before S684. No relation: it outlives its sender's delete.
  late final _is.ColumnInt fromChatId;

  /// The name its sender's chat showed as it sent it, which names it once
  /// that chat is deleted; null for yours and for a chat that showed none.
  late final _is.ColumnString fromName;

  /// When it was sent.
  late final _is.ColumnDateTime at;

  /// Its place in the order the server received its chat's messages
  /// (§21): they go in, and come back after a restart, in that order,
  /// whenever their inserts land.
  late final _is.ColumnInt seq;

  /// Where it is: waiting, going in, or typed and not yet in the
  /// transcript (§21).
  late final _is.ColumnEnum<_il0p7wqe.HeldState> state;

  /// When it was marked going: the transcript's lines from then on can
  /// hold it.
  late final _is.ColumnDateTime sentAt;

  /// Where its chat's transcript was read to as it was marked going (S674;
  /// TranscriptPlace), as `<offset>:<path>`: the lines past it can hold it,
  /// whatever their dates. Null for one a server before S674 marked, which
  /// goes by [sentAt].
  late final _is.ColumnString sentAfter;

  /// How many status reports its agent's terminal had given as it was marked
  /// going (S750): a working one since tells its agent worked after it. Null
  /// for one a server before S750 marked.
  late final _is.ColumnInt sentReports;

  /// The newest line its agent's record held as it was marked going with a
  /// turn under way (S750), as [sentAfter] is kept: that turn's end comes
  /// past it, and past its own line. Null for one marked at rest.
  late final _is.ColumnString sentMidTurn;

  /// The paused team member an @ in it named (§21), which resumed for it:
  /// it waits until that one is ready, then goes into its own chat.
  late final _is.ColumnInt forChatId;

  /// Whether it resumes its paused agent: not another agent's message to
  /// one of a pausing coordinator's team, which waits for that one's next
  /// resume (§21).
  late final _is.ColumnBool wakes;

  /// Whether Up pulled it back out of Claude's queue with yours (S57):
  /// another agent's message, the server's typed note or hc's notice, its
  /// text whole, wrapper and all, typed back as it is. It never shows, as
  /// in Claude's queue, and goes once hc takes it; but one that names its
  /// sender ([caller]) has its words alone, and stays until its agent took it,
  /// so that its sender hears where it never went in (S934).
  late final _is.ColumnBool pulledBack;

  /// The id the app sent it with (S307): its line, once the transcript
  /// holds it, proves that send typed.
  late final _is.ColumnString sendId;

  /// Why it never went in (S766): its agent ended first. Yours stands in
  /// its chat as Not sent, and goes only by your hand; another agent's
  /// waits for its sender to be told. Null while it waits or goes in.
  late final _is.ColumnString notSent;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    text,
    chips,
    caller,
    fromChatId,
    fromName,
    at,
    seq,
    state,
    sentAt,
    sentAfter,
    sentReports,
    sentMidTurn,
    forChatId,
    wakes,
    pulledBack,
    sendId,
    notSent,
  ];
}

class HeldMessageInclude extends _is.IncludeObject {
  HeldMessageInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => HeldMessage.t;
}

class HeldMessageIncludeList extends _is.IncludeList {
  HeldMessageIncludeList._({
    _is.WhereExpressionBuilder<HeldMessageTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(HeldMessage.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => HeldMessage.t;
}

class HeldMessageRepository {
  const HeldMessageRepository._();

  /// Returns a list of [HeldMessage]s matching the given query parameters.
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
  Future<List<HeldMessage>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldMessageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<HeldMessage>(
      where: where?.call(HeldMessage.t),
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [HeldMessage]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `HeldMessage.t`.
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
  _ida.Stream<List<HeldMessage>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldMessageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<HeldMessage>(
      where: where?.call(HeldMessage.t),
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [HeldMessage] matching the given query parameters.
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
  Future<HeldMessage?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldMessageTable>? where,
    int? offset,
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<HeldMessage>(
      where: where?.call(HeldMessage.t),
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [HeldMessage] by its [id] or null if no such row exists.
  Future<HeldMessage?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<HeldMessage>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [HeldMessage]s in the list and returns the inserted rows.
  ///
  /// The returned [HeldMessage]s will have their `id` fields set.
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
  Future<List<HeldMessage>> insert(
    _is.DatabaseSession session,
    List<HeldMessage> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<HeldMessage>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [HeldMessage] and returns the inserted row.
  ///
  /// The returned [HeldMessage] will have its `id` field set.
  Future<HeldMessage> insertRow(
    _is.DatabaseSession session,
    HeldMessage row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<HeldMessage>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [HeldMessage]s in the list and returns the resulting rows.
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
  /// The returned [HeldMessage]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HeldMessage>> upsert(
    _is.DatabaseSession session,
    List<HeldMessage> rows, {
    required _is.ColumnSelections<HeldMessageTable> conflictColumns,
    _is.ColumnSelections<HeldMessageTable>? updateColumns,
    _is.WhereExpressionBuilder<HeldMessageTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<HeldMessage>(
      rows,
      conflictColumns: conflictColumns(HeldMessage.t),
      updateColumns: updateColumns?.call(HeldMessage.t),
      updateWhere: updateWhere?.call(HeldMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [HeldMessage] and returns the resulting row.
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
  /// The returned [HeldMessage] will have its `id` field set.
  Future<HeldMessage?> upsertRow(
    _is.DatabaseSession session,
    HeldMessage row, {
    required _is.ColumnSelections<HeldMessageTable> conflictColumns,
    _is.ColumnSelections<HeldMessageTable>? updateColumns,
    _is.WhereExpressionBuilder<HeldMessageTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<HeldMessage>(
      row,
      conflictColumns: conflictColumns(HeldMessage.t),
      updateColumns: updateColumns?.call(HeldMessage.t),
      updateWhere: updateWhere?.call(HeldMessage.t),
      transaction: transaction,
    );
  }

  /// Updates all [HeldMessage]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HeldMessage>> update(
    _is.DatabaseSession session,
    List<HeldMessage> rows, {
    _is.ColumnSelections<HeldMessageTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<HeldMessage>(
      rows,
      columns: columns?.call(HeldMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [HeldMessage]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<HeldMessage> updateRow(
    _is.DatabaseSession session,
    HeldMessage row, {
    _is.ColumnSelections<HeldMessageTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<HeldMessage>(
      row,
      columns: columns?.call(HeldMessage.t),
      transaction: transaction,
    );
  }

  /// Updates a single [HeldMessage] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<HeldMessage?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<HeldMessageUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<HeldMessage>(
      id,
      columnValues: columnValues(HeldMessage.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [HeldMessage]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<HeldMessage>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<HeldMessageUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<HeldMessageTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<HeldMessage>(
      columnValues: columnValues(HeldMessage.t.updateTable),
      where: where(HeldMessage.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [HeldMessage]s in the list and returns the deleted rows.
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
  Future<List<HeldMessage>> delete(
    _is.DatabaseSession session,
    List<HeldMessage> rows, {
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<HeldMessage>(
      rows,
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [HeldMessage].
  Future<HeldMessage> deleteRow(
    _is.DatabaseSession session,
    HeldMessage row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<HeldMessage>(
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
  Future<List<HeldMessage>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HeldMessageTable> where,
    _is.OrderByBuilder<HeldMessageTable>? orderBy,
    _is.OrderByListBuilder<HeldMessageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<HeldMessage>(
      where: where(HeldMessage.t),
      orderBy: orderBy?.call(HeldMessage.t),
      orderByList: orderByList?.call(HeldMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<HeldMessageTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<HeldMessage>(
      where: where?.call(HeldMessage.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [HeldMessage] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<HeldMessageTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<HeldMessage>(
      where: where(HeldMessage.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
