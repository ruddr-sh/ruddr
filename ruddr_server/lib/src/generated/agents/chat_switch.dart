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
import '../chats/limit_wait.dart' as _izyc8b3z;
import '../machine/usage_window_kind.dart' as _i5itut1t;

/// One line of a chat's subscription (S204, S221; subscriptions.md, The
/// switch, at the limit), from the server's records as its pauses', picks'
/// and Start freshes' are: a usage limit that stopped its turn on the
/// subscription it ran on ([ranOut]), drawn in place of Claude's own line
/// of it; its process restarted on another that has room, its session
/// as it ran; or, with none that has room, its limit's question answered
/// for you ([answer]; S182). Their lines read "Claude's week ran out on
/// Main · resets Mon 09:00", "Switched session to `Second` subscription ·
/// Opus, high" and "Answered for you: Wait here, then continue
/// automatically when the limit resets".
abstract class ChatSwitch
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatSwitch._({
    this.id,
    required this.chatId,
    required this.at,
    required this.ranOut,
    required this.subscription,
    this.line,
    this.window,
    this.resetsAt,
    this.model,
    this.effort,
    this.answer,
    this.pinned,
    this.picked,
    this.removed,
    this.refused,
    this.goesOnWith,
    this.by,
    this.waitsFor,
    this.goesOnAt,
    this.threadId,
    this.limitId,
    this.answersYou,
  });

  factory ChatSwitch({
    int? id,
    required int chatId,
    required DateTime at,
    required bool ranOut,
    required String subscription,
    String? line,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt,
    String? model,
    String? effort,
    String? answer,
    bool? pinned,
    bool? picked,
    bool? removed,
    bool? refused,
    String? goesOnWith,
    String? by,
    _izyc8b3z.LimitWait? waitsFor,
    DateTime? goesOnAt,
    int? threadId,
    int? limitId,
    bool? answersYou,
  }) = _ChatSwitchImpl;

  factory ChatSwitch.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatSwitch(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      ranOut: _is.BoolJsonExtension.fromJson(jsonSerialization['ranOut']),
      subscription: jsonSerialization['subscription'] as String,
      line: jsonSerialization['line'] as String?,
      window: jsonSerialization['window'] == null
          ? null
          : _i5itut1t.UsageWindowKind.fromJson(
              (jsonSerialization['window'] as String),
            ),
      resetsAt: jsonSerialization['resetsAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['resetsAt']),
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      answer: jsonSerialization['answer'] as String?,
      pinned: jsonSerialization['pinned'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['pinned']),
      picked: jsonSerialization['picked'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['picked']),
      removed: jsonSerialization['removed'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['removed']),
      refused: jsonSerialization['refused'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['refused']),
      goesOnWith: jsonSerialization['goesOnWith'] as String?,
      by: jsonSerialization['by'] as String?,
      waitsFor: jsonSerialization['waitsFor'] == null
          ? null
          : _izyc8b3z.LimitWait.fromJson(
              (jsonSerialization['waitsFor'] as String),
            ),
      goesOnAt: jsonSerialization['goesOnAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['goesOnAt']),
      threadId: jsonSerialization['threadId'] as int?,
      limitId: jsonSerialization['limitId'] as int?,
      answersYou: jsonSerialization['answersYou'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['answersYou']),
    );
  }

  static final t = ChatSwitchTable();

  static const db = ChatSwitchRepository._();

  @override
  int? id;

  int chatId;

  /// When its usage limit was read, when its new process came back, or
  /// when its question was answered, in UTC.
  DateTime at;

  /// Whether it's the limit's line; false for the switch's and the
  /// answer's.
  bool ranOut;

  /// The subscription by its name: the one that ran out, or the one it
  /// runs on from here.
  String subscription;

  /// The limit's: the id of the transcript's line it stands in place of,
  /// Claude's own words of its limit; null for none.
  String? line;

  /// The limit's: which of its windows ran out, as the subscription's
  /// windows read then; null when none matched, a usage limit alone. A
  /// wait's (S221): the window it waits for, of [subscription]; null for
  /// room, or while not known.
  _i5itut1t.UsageWindowKind? window;

  /// The limit's: when it resets, as the agent named it or its windows
  /// read; null for none known.
  DateTime? resetsAt;

  /// The switch's: the model, by its card's name, and the effort its
  /// session came back on. The limit's or a wait's, with a [window] of
  /// `model` (S502): the model whose own week it is, by the same name, as
  /// Fable, with no effort.
  String? model;

  String? effort;

  /// The answer's: the option Ruddr answered the limit's question with,
  /// in the agent's own words as its screen showed them (S182); null for
  /// the limit's and the switch's lines.
  String? answer;

  /// A pin's (S221; subscriptions.md, Pin a subscription): true where you
  /// pinned its chat to [subscription], false where you unpinned it; null
  /// for every other line.
  bool? pinned;

  /// A pick's (S221): true where its chat was picked to move to
  /// [subscription] at its next rest; null for every other line. Its
  /// move's own line, once it came back there, is a switch's.
  bool? picked;

  /// A removal's (S779): true where [subscription] went while its chat was
  /// on it, removed by you with the chat pinned there, or [refused]; the
  /// chat's pin went with it, [pinned] false for one that had one. Null for
  /// every other line.
  bool? removed;

  /// A removal's: true where the subscription went as Claude refused its
  /// token, added before Claude answered; null where you removed it.
  bool? refused;

  /// A removal's: the subscription its chat runs on from its next launch,
  /// by its name; null while a usage limit holds it, whose rules move it,
  /// or have it wait, in a line of their own.
  String? goesOnWith;

  /// A pin's or a pick's: who chose it, `coordinator` for a member's
  /// coordinator; null for you.
  String? by;

  /// A wait's (S221; the limits page's `#desk`): what a usage limit's
  /// hold waits for, as its rules decided it then, the subscription it
  /// names in [subscription], the one it runs on for room: "Waits for
  /// `Second`'s 5 hours · resumes at 11:01", "No subscription has usage left ·
  /// waits until Sun 01:01". Null for every other line.
  _izyc8b3z.LimitWait? waitsFor;

  /// A wait's: the minute its agent resumes at, Ruddr's try past the reset
  /// it waits for, or that reset where its question was answered (L619);
  /// null for none known.
  DateTime? goesOnAt;

  /// The chat's thread whose turn it came in (S549; threads.md), by its
  /// row's id: a limit's, a wait's, an answer's or a switch's, met while
  /// a message of yours in the thread had its agent's turn going. Its line
  /// is that thread's too, in its pages and its live stream, the chat's
  /// own kept. Null for a turn of the chat's, and for a pin and a pick,
  /// which you made.
  int? threadId;

  /// A refusal's: the usage limit it's of (S855), by the id of the row of
  /// that limit's first refusal, its own for that one: a limit is one from
  /// there to its reset, a switch or your word, and its chat draws its first
  /// refusal alone. Null for any other line, and for a refusal kept before
  /// S855, whose limit is read from the lines around it (limitsNamed).
  int? limitId;

  /// A refusal's: true where it refused your message, or the Resume you
  /// asked (S855): each limit before it is over, and what refused you is said
  /// under what you did. Null for any other.
  bool? answersYou;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatSwitch]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatSwitch copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    bool? ranOut,
    String? subscription,
    String? line,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt = const _is.$UndefinedDateTime(),
    String? model,
    String? effort,
    String? answer,
    bool? pinned,
    bool? picked,
    bool? removed,
    bool? refused,
    String? goesOnWith,
    String? by,
    _izyc8b3z.LimitWait? waitsFor,
    DateTime? goesOnAt = const _is.$UndefinedDateTime(),
    int? threadId,
    int? limitId,
    bool? answersYou,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatSwitch',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'ranOut': ranOut,
      'subscription': subscription,
      if (line != null) 'line': line,
      if (window != null) 'window': window?.toJson(),
      if (resetsAt != null) 'resetsAt': resetsAt?.toJson(),
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (answer != null) 'answer': answer,
      if (pinned != null) 'pinned': pinned,
      if (picked != null) 'picked': picked,
      if (removed != null) 'removed': removed,
      if (refused != null) 'refused': refused,
      if (goesOnWith != null) 'goesOnWith': goesOnWith,
      if (by != null) 'by': by,
      if (waitsFor != null) 'waitsFor': waitsFor?.toJson(),
      if (goesOnAt != null) 'goesOnAt': goesOnAt?.toJson(),
      if (threadId != null) 'threadId': threadId,
      if (limitId != null) 'limitId': limitId,
      if (answersYou != null) 'answersYou': answersYou,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChatSwitchInclude include() {
    return ChatSwitchInclude._();
  }

  static ChatSwitchIncludeList includeList({
    _is.WhereExpressionBuilder<ChatSwitchTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    ChatSwitchInclude? include,
  }) {
    return ChatSwitchIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatSwitchImpl extends ChatSwitch {
  _ChatSwitchImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required bool ranOut,
    required String subscription,
    String? line,
    _i5itut1t.UsageWindowKind? window,
    DateTime? resetsAt,
    String? model,
    String? effort,
    String? answer,
    bool? pinned,
    bool? picked,
    bool? removed,
    bool? refused,
    String? goesOnWith,
    String? by,
    _izyc8b3z.LimitWait? waitsFor,
    DateTime? goesOnAt,
    int? threadId,
    int? limitId,
    bool? answersYou,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         ranOut: ranOut,
         subscription: subscription,
         line: line,
         window: window,
         resetsAt: resetsAt,
         model: model,
         effort: effort,
         answer: answer,
         pinned: pinned,
         picked: picked,
         removed: removed,
         refused: refused,
         goesOnWith: goesOnWith,
         by: by,
         waitsFor: waitsFor,
         goesOnAt: goesOnAt,
         threadId: threadId,
         limitId: limitId,
         answersYou: answersYou,
       );

  /// Returns a shallow copy of this [ChatSwitch]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatSwitch copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    bool? ranOut,
    String? subscription,
    Object? line = _Undefined,
    Object? window = _Undefined,
    DateTime? resetsAt = const _is.$UndefinedDateTime(),
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? answer = _Undefined,
    Object? pinned = _Undefined,
    Object? picked = _Undefined,
    Object? removed = _Undefined,
    Object? refused = _Undefined,
    Object? goesOnWith = _Undefined,
    Object? by = _Undefined,
    Object? waitsFor = _Undefined,
    DateTime? goesOnAt = const _is.$UndefinedDateTime(),
    Object? threadId = _Undefined,
    Object? limitId = _Undefined,
    Object? answersYou = _Undefined,
  }) {
    return ChatSwitch(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      ranOut: ranOut ?? this.ranOut,
      subscription: subscription ?? this.subscription,
      line: line is String? ? line : this.line,
      window: window is _i5itut1t.UsageWindowKind? ? window : this.window,
      resetsAt: resetsAt is _is.UndefinedSentinel ? this.resetsAt : resetsAt,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      answer: answer is String? ? answer : this.answer,
      pinned: pinned is bool? ? pinned : this.pinned,
      picked: picked is bool? ? picked : this.picked,
      removed: removed is bool? ? removed : this.removed,
      refused: refused is bool? ? refused : this.refused,
      goesOnWith: goesOnWith is String? ? goesOnWith : this.goesOnWith,
      by: by is String? ? by : this.by,
      waitsFor: waitsFor is _izyc8b3z.LimitWait? ? waitsFor : this.waitsFor,
      goesOnAt: goesOnAt is _is.UndefinedSentinel ? this.goesOnAt : goesOnAt,
      threadId: threadId is int? ? threadId : this.threadId,
      limitId: limitId is int? ? limitId : this.limitId,
      answersYou: answersYou is bool? ? answersYou : this.answersYou,
    );
  }
}

class ChatSwitchUpdateTable extends _is.UpdateTable<ChatSwitchTable> {
  ChatSwitchUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<bool, bool> ranOut(bool value) => _is.ColumnValue(
    table.ranOut,
    value,
  );

  _is.ColumnValue<String, String> subscription(String value) => _is.ColumnValue(
    table.subscription,
    value,
  );

  _is.ColumnValue<String, String> line(String? value) => _is.ColumnValue(
    table.line,
    value,
  );

  _is.ColumnValue<_i5itut1t.UsageWindowKind, _i5itut1t.UsageWindowKind> window(
    _i5itut1t.UsageWindowKind? value,
  ) => _is.ColumnValue(
    table.window,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> resetsAt(DateTime? value) =>
      _is.ColumnValue(
        table.resetsAt,
        value,
      );

  _is.ColumnValue<String, String> model(String? value) => _is.ColumnValue(
    table.model,
    value,
  );

  _is.ColumnValue<String, String> effort(String? value) => _is.ColumnValue(
    table.effort,
    value,
  );

  _is.ColumnValue<String, String> answer(String? value) => _is.ColumnValue(
    table.answer,
    value,
  );

  _is.ColumnValue<bool, bool> pinned(bool? value) => _is.ColumnValue(
    table.pinned,
    value,
  );

  _is.ColumnValue<bool, bool> picked(bool? value) => _is.ColumnValue(
    table.picked,
    value,
  );

  _is.ColumnValue<bool, bool> removed(bool? value) => _is.ColumnValue(
    table.removed,
    value,
  );

  _is.ColumnValue<bool, bool> refused(bool? value) => _is.ColumnValue(
    table.refused,
    value,
  );

  _is.ColumnValue<String, String> goesOnWith(String? value) => _is.ColumnValue(
    table.goesOnWith,
    value,
  );

  _is.ColumnValue<String, String> by(String? value) => _is.ColumnValue(
    table.by,
    value,
  );

  _is.ColumnValue<_izyc8b3z.LimitWait, _izyc8b3z.LimitWait> waitsFor(
    _izyc8b3z.LimitWait? value,
  ) => _is.ColumnValue(
    table.waitsFor,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> goesOnAt(DateTime? value) =>
      _is.ColumnValue(
        table.goesOnAt,
        value,
      );

  _is.ColumnValue<int, int> threadId(int? value) => _is.ColumnValue(
    table.threadId,
    value,
  );

  _is.ColumnValue<int, int> limitId(int? value) => _is.ColumnValue(
    table.limitId,
    value,
  );

  _is.ColumnValue<bool, bool> answersYou(bool? value) => _is.ColumnValue(
    table.answersYou,
    value,
  );
}

class ChatSwitchTable extends _is.Table<int?> {
  ChatSwitchTable({super.tableRelation}) : super(tableName: 'chat_switch') {
    updateTable = ChatSwitchUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    ranOut = _is.ColumnBool(
      'ranOut',
      this,
    );
    subscription = _is.ColumnString(
      'subscription',
      this,
    );
    line = _is.ColumnString(
      'line',
      this,
    );
    window = _is.ColumnEnum(
      'window',
      this,
      _is.EnumSerialization.byName,
    );
    resetsAt = _is.ColumnDateTime(
      'resetsAt',
      this,
    );
    model = _is.ColumnString(
      'model',
      this,
    );
    effort = _is.ColumnString(
      'effort',
      this,
    );
    answer = _is.ColumnString(
      'answer',
      this,
    );
    pinned = _is.ColumnBool(
      'pinned',
      this,
    );
    picked = _is.ColumnBool(
      'picked',
      this,
    );
    removed = _is.ColumnBool(
      'removed',
      this,
    );
    refused = _is.ColumnBool(
      'refused',
      this,
    );
    goesOnWith = _is.ColumnString(
      'goesOnWith',
      this,
    );
    by = _is.ColumnString(
      'by',
      this,
    );
    waitsFor = _is.ColumnEnum(
      'waitsFor',
      this,
      _is.EnumSerialization.byName,
    );
    goesOnAt = _is.ColumnDateTime(
      'goesOnAt',
      this,
    );
    threadId = _is.ColumnInt(
      'threadId',
      this,
    );
    limitId = _is.ColumnInt(
      'limitId',
      this,
    );
    answersYou = _is.ColumnBool(
      'answersYou',
      this,
    );
  }

  late final ChatSwitchUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// When its usage limit was read, when its new process came back, or
  /// when its question was answered, in UTC.
  late final _is.ColumnDateTime at;

  /// Whether it's the limit's line; false for the switch's and the
  /// answer's.
  late final _is.ColumnBool ranOut;

  /// The subscription by its name: the one that ran out, or the one it
  /// runs on from here.
  late final _is.ColumnString subscription;

  /// The limit's: the id of the transcript's line it stands in place of,
  /// Claude's own words of its limit; null for none.
  late final _is.ColumnString line;

  /// The limit's: which of its windows ran out, as the subscription's
  /// windows read then; null when none matched, a usage limit alone. A
  /// wait's (S221): the window it waits for, of [subscription]; null for
  /// room, or while not known.
  late final _is.ColumnEnum<_i5itut1t.UsageWindowKind> window;

  /// The limit's: when it resets, as the agent named it or its windows
  /// read; null for none known.
  late final _is.ColumnDateTime resetsAt;

  /// The switch's: the model, by its card's name, and the effort its
  /// session came back on. The limit's or a wait's, with a [window] of
  /// `model` (S502): the model whose own week it is, by the same name, as
  /// Fable, with no effort.
  late final _is.ColumnString model;

  late final _is.ColumnString effort;

  /// The answer's: the option Ruddr answered the limit's question with,
  /// in the agent's own words as its screen showed them (S182); null for
  /// the limit's and the switch's lines.
  late final _is.ColumnString answer;

  /// A pin's (S221; subscriptions.md, Pin a subscription): true where you
  /// pinned its chat to [subscription], false where you unpinned it; null
  /// for every other line.
  late final _is.ColumnBool pinned;

  /// A pick's (S221): true where its chat was picked to move to
  /// [subscription] at its next rest; null for every other line. Its
  /// move's own line, once it came back there, is a switch's.
  late final _is.ColumnBool picked;

  /// A removal's (S779): true where [subscription] went while its chat was
  /// on it, removed by you with the chat pinned there, or [refused]; the
  /// chat's pin went with it, [pinned] false for one that had one. Null for
  /// every other line.
  late final _is.ColumnBool removed;

  /// A removal's: true where the subscription went as Claude refused its
  /// token, added before Claude answered; null where you removed it.
  late final _is.ColumnBool refused;

  /// A removal's: the subscription its chat runs on from its next launch,
  /// by its name; null while a usage limit holds it, whose rules move it,
  /// or have it wait, in a line of their own.
  late final _is.ColumnString goesOnWith;

  /// A pin's or a pick's: who chose it, `coordinator` for a member's
  /// coordinator; null for you.
  late final _is.ColumnString by;

  /// A wait's (S221; the limits page's `#desk`): what a usage limit's
  /// hold waits for, as its rules decided it then, the subscription it
  /// names in [subscription], the one it runs on for room: "Waits for
  /// `Second`'s 5 hours · resumes at 11:01", "No subscription has usage left ·
  /// waits until Sun 01:01". Null for every other line.
  late final _is.ColumnEnum<_izyc8b3z.LimitWait> waitsFor;

  /// A wait's: the minute its agent resumes at, Ruddr's try past the reset
  /// it waits for, or that reset where its question was answered (L619);
  /// null for none known.
  late final _is.ColumnDateTime goesOnAt;

  /// The chat's thread whose turn it came in (S549; threads.md), by its
  /// row's id: a limit's, a wait's, an answer's or a switch's, met while
  /// a message of yours in the thread had its agent's turn going. Its line
  /// is that thread's too, in its pages and its live stream, the chat's
  /// own kept. Null for a turn of the chat's, and for a pin and a pick,
  /// which you made.
  late final _is.ColumnInt threadId;

  /// A refusal's: the usage limit it's of (S855), by the id of the row of
  /// that limit's first refusal, its own for that one: a limit is one from
  /// there to its reset, a switch or your word, and its chat draws its first
  /// refusal alone. Null for any other line, and for a refusal kept before
  /// S855, whose limit is read from the lines around it (limitsNamed).
  late final _is.ColumnInt limitId;

  /// A refusal's: true where it refused your message, or the Resume you
  /// asked (S855): each limit before it is over, and what refused you is said
  /// under what you did. Null for any other.
  late final _is.ColumnBool answersYou;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    at,
    ranOut,
    subscription,
    line,
    window,
    resetsAt,
    model,
    effort,
    answer,
    pinned,
    picked,
    removed,
    refused,
    goesOnWith,
    by,
    waitsFor,
    goesOnAt,
    threadId,
    limitId,
    answersYou,
  ];
}

class ChatSwitchInclude extends _is.IncludeObject {
  ChatSwitchInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatSwitch.t;
}

class ChatSwitchIncludeList extends _is.IncludeList {
  ChatSwitchIncludeList._({
    _is.WhereExpressionBuilder<ChatSwitchTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatSwitch.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatSwitch.t;
}

class ChatSwitchRepository {
  const ChatSwitchRepository._();

  /// Returns a list of [ChatSwitch]s matching the given query parameters.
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
  Future<List<ChatSwitch>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatSwitchTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatSwitch>(
      where: where?.call(ChatSwitch.t),
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatSwitch]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatSwitch.t`.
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
  _ida.Stream<List<ChatSwitch>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatSwitchTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatSwitch>(
      where: where?.call(ChatSwitch.t),
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatSwitch] matching the given query parameters.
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
  Future<ChatSwitch?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatSwitchTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatSwitch>(
      where: where?.call(ChatSwitch.t),
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatSwitch] by its [id] or null if no such row exists.
  Future<ChatSwitch?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatSwitch>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatSwitch]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatSwitch]s will have their `id` fields set.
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
  Future<List<ChatSwitch>> insert(
    _is.DatabaseSession session,
    List<ChatSwitch> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatSwitch>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatSwitch] and returns the inserted row.
  ///
  /// The returned [ChatSwitch] will have its `id` field set.
  Future<ChatSwitch> insertRow(
    _is.DatabaseSession session,
    ChatSwitch row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatSwitch>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatSwitch]s in the list and returns the resulting rows.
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
  /// The returned [ChatSwitch]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatSwitch>> upsert(
    _is.DatabaseSession session,
    List<ChatSwitch> rows, {
    required _is.ColumnSelections<ChatSwitchTable> conflictColumns,
    _is.ColumnSelections<ChatSwitchTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatSwitchTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatSwitch>(
      rows,
      conflictColumns: conflictColumns(ChatSwitch.t),
      updateColumns: updateColumns?.call(ChatSwitch.t),
      updateWhere: updateWhere?.call(ChatSwitch.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatSwitch] and returns the resulting row.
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
  /// The returned [ChatSwitch] will have its `id` field set.
  Future<ChatSwitch?> upsertRow(
    _is.DatabaseSession session,
    ChatSwitch row, {
    required _is.ColumnSelections<ChatSwitchTable> conflictColumns,
    _is.ColumnSelections<ChatSwitchTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatSwitchTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatSwitch>(
      row,
      conflictColumns: conflictColumns(ChatSwitch.t),
      updateColumns: updateColumns?.call(ChatSwitch.t),
      updateWhere: updateWhere?.call(ChatSwitch.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatSwitch]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatSwitch>> update(
    _is.DatabaseSession session,
    List<ChatSwitch> rows, {
    _is.ColumnSelections<ChatSwitchTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatSwitch>(
      rows,
      columns: columns?.call(ChatSwitch.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatSwitch]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatSwitch> updateRow(
    _is.DatabaseSession session,
    ChatSwitch row, {
    _is.ColumnSelections<ChatSwitchTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatSwitch>(
      row,
      columns: columns?.call(ChatSwitch.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatSwitch] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatSwitch?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatSwitchUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatSwitch>(
      id,
      columnValues: columnValues(ChatSwitch.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatSwitch]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatSwitch>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatSwitchUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatSwitchTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatSwitch>(
      columnValues: columnValues(ChatSwitch.t.updateTable),
      where: where(ChatSwitch.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatSwitch]s in the list and returns the deleted rows.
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
  Future<List<ChatSwitch>> delete(
    _is.DatabaseSession session,
    List<ChatSwitch> rows, {
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatSwitch>(
      rows,
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatSwitch].
  Future<ChatSwitch> deleteRow(
    _is.DatabaseSession session,
    ChatSwitch row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatSwitch>(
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
  Future<List<ChatSwitch>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatSwitchTable> where,
    _is.OrderByBuilder<ChatSwitchTable>? orderBy,
    _is.OrderByListBuilder<ChatSwitchTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatSwitch>(
      where: where(ChatSwitch.t),
      orderBy: orderBy?.call(ChatSwitch.t),
      orderByList: orderByList?.call(ChatSwitch.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatSwitchTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatSwitch>(
      where: where?.call(ChatSwitch.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatSwitch] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatSwitchTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatSwitch>(
      where: where(ChatSwitch.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
