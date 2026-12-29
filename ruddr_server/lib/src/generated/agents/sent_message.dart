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

/// A message of yours the app sent with its id (S301; startup.md, A
/// message is on its way until a caught-up server confirms or refuses
/// it): the server types each id once, through a restart, and answers a
/// send of the same id again as the first was answered, typing nothing.
/// Its fate is the server's to say (S307): saved once the server took it,
/// typed once its own line proved it, refused, with why, canceled, or
/// none once it was left in its agent's box (S335). Kept a day, but for
/// one its chat's thread draws by, a clear of its goal among them (S534),
/// kept as long as its chat. So is
/// Ruddr's own `/loop` that sets a loop again on a resume, by an id of
/// the server's, its line drawn by it (S532; [setsLoopAgain]).
abstract class SentMessage
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  SentMessage._({
    this.id,
    required this.sendId,
    required this.chatId,
    required this.at,
    this.waits,
    this.given,
    bool? handed,
    this.typedItem,
    this.refused,
    bool? leftInBox,
    bool? canceled,
    this.draftVersion,
    bool? stopsLoop,
    this.stopLine,
    bool? setsLoopAgain,
    this.unseenAt,
    this.unseenAfter,
  }) : handed = handed ?? false,
       leftInBox = leftInBox ?? false,
       canceled = canceled ?? false,
       stopsLoop = stopsLoop ?? false,
       setsLoopAgain = setsLoopAgain ?? false;

  factory SentMessage({
    int? id,
    required String sendId,
    required int chatId,
    required DateTime at,
    bool? waits,
    String? given,
    bool? handed,
    String? typedItem,
    String? refused,
    bool? leftInBox,
    bool? canceled,
    int? draftVersion,
    bool? stopsLoop,
    String? stopLine,
    bool? setsLoopAgain,
    DateTime? unseenAt,
    String? unseenAfter,
  }) = _SentMessageImpl;

  factory SentMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return SentMessage(
      id: jsonSerialization['id'] as int?,
      sendId: jsonSerialization['sendId'] as String,
      chatId: jsonSerialization['chatId'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      waits: jsonSerialization['waits'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['waits']),
      given: jsonSerialization['given'] as String?,
      handed: jsonSerialization['handed'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['handed']),
      typedItem: jsonSerialization['typedItem'] as String?,
      refused: jsonSerialization['refused'] as String?,
      leftInBox: jsonSerialization['leftInBox'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['leftInBox']),
      canceled: jsonSerialization['canceled'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['canceled']),
      draftVersion: jsonSerialization['draftVersion'] as int?,
      stopsLoop: jsonSerialization['stopsLoop'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['stopsLoop']),
      stopLine: jsonSerialization['stopLine'] as String?,
      setsLoopAgain: jsonSerialization['setsLoopAgain'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['setsLoopAgain']),
      unseenAt: jsonSerialization['unseenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['unseenAt']),
      unseenAfter: jsonSerialization['unseenAfter'] as String?,
    );
  }

  static final t = SentMessageTable();

  static const db = SentMessageRepository._();

  @override
  int? id;

  /// The id the app gave the send.
  String sendId;

  int chatId;

  /// When the first send of it came, in UTC.
  DateTime at;

  /// Whether it waits, as the first send answered (agents.sendToChat):
  /// true alone, kept once that answer came; null for one that doesn't,
  /// a thread's message, one still going, one whose answer was lost and
  /// one a server that stopped meanwhile left, any of which may have been
  /// typed.
  bool? waits;

  /// What it gives its agent, saved once the server took it, before it
  /// goes (S307): its words, its chips and its images' paths, as JSON,
  /// which a start types again when its server stopped before it went.
  /// Null for one refused before it was saved.
  String? given;

  /// Whether it went to its agent's lane, its line's form stored with its
  /// turn ask, before hc types it (S307): a start types again only one
  /// that didn't, nor went to what the server holds for its agent.
  bool handed;

  /// The chat item its own line in the transcript became, once that line
  /// proved it typed (S307; S296's proof).
  String? typedItem;

  /// Why the server refused it (S307): nothing went, and a send of its id
  /// again goes as a first. Null for one it took.
  String? refused;

  /// Whether its agent's box still held it as the server stopped
  /// watching it go in (S335): it never went in, its fate is none, so the
  /// app says Not sent, and a send of its id again goes as a first,
  /// pressing Enter alone while the box still holds it.
  bool leftInBox;

  /// Whether you canceled it while it waited (§21, Cancel; S335): nothing
  /// went, its fate is canceled, which another of your devices tells from
  /// a refusal, and a send of its id again goes as a first.
  bool canceled;

  /// The number of its chat's draft as the server took it, which it empties
  /// (S802; [Chat.draftVersion]): kept with what it gives, so a start that
  /// finds that draft still there, its own write refused by a full disk,
  /// empties it. Null for one that empties none.
  int? draftVersion;

  /// Whether it stops its chat's loop, a send of `Stop the loop "<its
  /// words>".` from the strip's Stop (S531; goals.md): its own line draws
  /// nothing, neither your message nor a line. Kept as long as its chat,
  /// for its line to draw so.
  bool stopsLoop;

  /// A Stop's: its agent's own line of the loop's stop, by its item's id,
  /// made in the turn this Stop opened or went into, which draws as the
  /// stop by you (S531; goals.md); null while its agent made none.
  String? stopLine;

  /// Whether it's Ruddr's own `/loop <its words>`, which sets its chat's
  /// loop at its own pace again on a resume, as Claude drops it on one
  /// (S532; goals.md, A resume brings each back as it ran): its own line
  /// draws as the loop set again, Ruddr's, never as your message. Kept as
  /// long as its chat, for its line to draw so.
  bool setsLoopAgain;

  /// When it went in with no line in its agent's transcript that draws it
  /// (S752), as a command its agent ran itself: the server draws it, by its
  /// [typedItem], as your message, its words [given]'s, as they were typed.
  /// Kept as long as its chat, for its line. Null for any other.
  DateTime? unseenAt;

  /// Where in its chat's transcripts the line of one the server draws may
  /// come yet, late, as on a slow disk (S752; [unseenAt]): past this place.
  /// Null once a later line shows it never does.
  String? unseenAfter;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [SentMessage]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  SentMessage copyWith({
    int? id,
    String? sendId,
    int? chatId,
    DateTime? at,
    bool? waits,
    String? given,
    bool? handed,
    String? typedItem,
    String? refused,
    bool? leftInBox,
    bool? canceled,
    int? draftVersion,
    bool? stopsLoop,
    String? stopLine,
    bool? setsLoopAgain,
    DateTime? unseenAt = const _is.$UndefinedDateTime(),
    String? unseenAfter,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SentMessage',
      if (id != null) 'id': id,
      'sendId': sendId,
      'chatId': chatId,
      'at': at.toJson(),
      if (waits != null) 'waits': waits,
      if (given != null) 'given': given,
      'handed': handed,
      if (typedItem != null) 'typedItem': typedItem,
      if (refused != null) 'refused': refused,
      'leftInBox': leftInBox,
      'canceled': canceled,
      if (draftVersion != null) 'draftVersion': draftVersion,
      'stopsLoop': stopsLoop,
      if (stopLine != null) 'stopLine': stopLine,
      'setsLoopAgain': setsLoopAgain,
      if (unseenAt != null) 'unseenAt': unseenAt?.toJson(),
      if (unseenAfter != null) 'unseenAfter': unseenAfter,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static SentMessageInclude include() {
    return SentMessageInclude._();
  }

  static SentMessageIncludeList includeList({
    _is.WhereExpressionBuilder<SentMessageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    SentMessageInclude? include,
  }) {
    return SentMessageIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SentMessageImpl extends SentMessage {
  _SentMessageImpl({
    int? id,
    required String sendId,
    required int chatId,
    required DateTime at,
    bool? waits,
    String? given,
    bool? handed,
    String? typedItem,
    String? refused,
    bool? leftInBox,
    bool? canceled,
    int? draftVersion,
    bool? stopsLoop,
    String? stopLine,
    bool? setsLoopAgain,
    DateTime? unseenAt,
    String? unseenAfter,
  }) : super._(
         id: id,
         sendId: sendId,
         chatId: chatId,
         at: at,
         waits: waits,
         given: given,
         handed: handed,
         typedItem: typedItem,
         refused: refused,
         leftInBox: leftInBox,
         canceled: canceled,
         draftVersion: draftVersion,
         stopsLoop: stopsLoop,
         stopLine: stopLine,
         setsLoopAgain: setsLoopAgain,
         unseenAt: unseenAt,
         unseenAfter: unseenAfter,
       );

  /// Returns a shallow copy of this [SentMessage]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  SentMessage copyWith({
    Object? id = _Undefined,
    String? sendId,
    int? chatId,
    DateTime? at,
    Object? waits = _Undefined,
    Object? given = _Undefined,
    bool? handed,
    Object? typedItem = _Undefined,
    Object? refused = _Undefined,
    bool? leftInBox,
    bool? canceled,
    Object? draftVersion = _Undefined,
    bool? stopsLoop,
    Object? stopLine = _Undefined,
    bool? setsLoopAgain,
    DateTime? unseenAt = const _is.$UndefinedDateTime(),
    Object? unseenAfter = _Undefined,
  }) {
    return SentMessage(
      id: id is int? ? id : this.id,
      sendId: sendId ?? this.sendId,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      waits: waits is bool? ? waits : this.waits,
      given: given is String? ? given : this.given,
      handed: handed ?? this.handed,
      typedItem: typedItem is String? ? typedItem : this.typedItem,
      refused: refused is String? ? refused : this.refused,
      leftInBox: leftInBox ?? this.leftInBox,
      canceled: canceled ?? this.canceled,
      draftVersion: draftVersion is int? ? draftVersion : this.draftVersion,
      stopsLoop: stopsLoop ?? this.stopsLoop,
      stopLine: stopLine is String? ? stopLine : this.stopLine,
      setsLoopAgain: setsLoopAgain ?? this.setsLoopAgain,
      unseenAt: unseenAt is _is.UndefinedSentinel ? this.unseenAt : unseenAt,
      unseenAfter: unseenAfter is String? ? unseenAfter : this.unseenAfter,
    );
  }
}

class SentMessageUpdateTable extends _is.UpdateTable<SentMessageTable> {
  SentMessageUpdateTable(super.table);

  _is.ColumnValue<String, String> sendId(String value) => _is.ColumnValue(
    table.sendId,
    value,
  );

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<bool, bool> waits(bool? value) => _is.ColumnValue(
    table.waits,
    value,
  );

  _is.ColumnValue<String, String> given(String? value) => _is.ColumnValue(
    table.given,
    value,
  );

  _is.ColumnValue<bool, bool> handed(bool value) => _is.ColumnValue(
    table.handed,
    value,
  );

  _is.ColumnValue<String, String> typedItem(String? value) => _is.ColumnValue(
    table.typedItem,
    value,
  );

  _is.ColumnValue<String, String> refused(String? value) => _is.ColumnValue(
    table.refused,
    value,
  );

  _is.ColumnValue<bool, bool> leftInBox(bool value) => _is.ColumnValue(
    table.leftInBox,
    value,
  );

  _is.ColumnValue<bool, bool> canceled(bool value) => _is.ColumnValue(
    table.canceled,
    value,
  );

  _is.ColumnValue<int, int> draftVersion(int? value) => _is.ColumnValue(
    table.draftVersion,
    value,
  );

  _is.ColumnValue<bool, bool> stopsLoop(bool value) => _is.ColumnValue(
    table.stopsLoop,
    value,
  );

  _is.ColumnValue<String, String> stopLine(String? value) => _is.ColumnValue(
    table.stopLine,
    value,
  );

  _is.ColumnValue<bool, bool> setsLoopAgain(bool value) => _is.ColumnValue(
    table.setsLoopAgain,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> unseenAt(DateTime? value) =>
      _is.ColumnValue(
        table.unseenAt,
        value,
      );

  _is.ColumnValue<String, String> unseenAfter(String? value) => _is.ColumnValue(
    table.unseenAfter,
    value,
  );
}

class SentMessageTable extends _is.Table<int?> {
  SentMessageTable({super.tableRelation}) : super(tableName: 'sent_message') {
    updateTable = SentMessageUpdateTable(this);
    sendId = _is.ColumnString(
      'sendId',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    waits = _is.ColumnBool(
      'waits',
      this,
    );
    given = _is.ColumnString(
      'given',
      this,
    );
    handed = _is.ColumnBool(
      'handed',
      this,
      hasDefault: true,
    );
    typedItem = _is.ColumnString(
      'typedItem',
      this,
    );
    refused = _is.ColumnString(
      'refused',
      this,
    );
    leftInBox = _is.ColumnBool(
      'leftInBox',
      this,
      hasDefault: true,
    );
    canceled = _is.ColumnBool(
      'canceled',
      this,
      hasDefault: true,
    );
    draftVersion = _is.ColumnInt(
      'draftVersion',
      this,
    );
    stopsLoop = _is.ColumnBool(
      'stopsLoop',
      this,
      hasDefault: true,
    );
    stopLine = _is.ColumnString(
      'stopLine',
      this,
    );
    setsLoopAgain = _is.ColumnBool(
      'setsLoopAgain',
      this,
      hasDefault: true,
    );
    unseenAt = _is.ColumnDateTime(
      'unseenAt',
      this,
    );
    unseenAfter = _is.ColumnString(
      'unseenAfter',
      this,
    );
  }

  late final SentMessageUpdateTable updateTable;

  /// The id the app gave the send.
  late final _is.ColumnString sendId;

  late final _is.ColumnInt chatId;

  /// When the first send of it came, in UTC.
  late final _is.ColumnDateTime at;

  /// Whether it waits, as the first send answered (agents.sendToChat):
  /// true alone, kept once that answer came; null for one that doesn't,
  /// a thread's message, one still going, one whose answer was lost and
  /// one a server that stopped meanwhile left, any of which may have been
  /// typed.
  late final _is.ColumnBool waits;

  /// What it gives its agent, saved once the server took it, before it
  /// goes (S307): its words, its chips and its images' paths, as JSON,
  /// which a start types again when its server stopped before it went.
  /// Null for one refused before it was saved.
  late final _is.ColumnString given;

  /// Whether it went to its agent's lane, its line's form stored with its
  /// turn ask, before hc types it (S307): a start types again only one
  /// that didn't, nor went to what the server holds for its agent.
  late final _is.ColumnBool handed;

  /// The chat item its own line in the transcript became, once that line
  /// proved it typed (S307; S296's proof).
  late final _is.ColumnString typedItem;

  /// Why the server refused it (S307): nothing went, and a send of its id
  /// again goes as a first. Null for one it took.
  late final _is.ColumnString refused;

  /// Whether its agent's box still held it as the server stopped
  /// watching it go in (S335): it never went in, its fate is none, so the
  /// app says Not sent, and a send of its id again goes as a first,
  /// pressing Enter alone while the box still holds it.
  late final _is.ColumnBool leftInBox;

  /// Whether you canceled it while it waited (§21, Cancel; S335): nothing
  /// went, its fate is canceled, which another of your devices tells from
  /// a refusal, and a send of its id again goes as a first.
  late final _is.ColumnBool canceled;

  /// The number of its chat's draft as the server took it, which it empties
  /// (S802; [Chat.draftVersion]): kept with what it gives, so a start that
  /// finds that draft still there, its own write refused by a full disk,
  /// empties it. Null for one that empties none.
  late final _is.ColumnInt draftVersion;

  /// Whether it stops its chat's loop, a send of `Stop the loop "<its
  /// words>".` from the strip's Stop (S531; goals.md): its own line draws
  /// nothing, neither your message nor a line. Kept as long as its chat,
  /// for its line to draw so.
  late final _is.ColumnBool stopsLoop;

  /// A Stop's: its agent's own line of the loop's stop, by its item's id,
  /// made in the turn this Stop opened or went into, which draws as the
  /// stop by you (S531; goals.md); null while its agent made none.
  late final _is.ColumnString stopLine;

  /// Whether it's Ruddr's own `/loop <its words>`, which sets its chat's
  /// loop at its own pace again on a resume, as Claude drops it on one
  /// (S532; goals.md, A resume brings each back as it ran): its own line
  /// draws as the loop set again, Ruddr's, never as your message. Kept as
  /// long as its chat, for its line to draw so.
  late final _is.ColumnBool setsLoopAgain;

  /// When it went in with no line in its agent's transcript that draws it
  /// (S752), as a command its agent ran itself: the server draws it, by its
  /// [typedItem], as your message, its words [given]'s, as they were typed.
  /// Kept as long as its chat, for its line. Null for any other.
  late final _is.ColumnDateTime unseenAt;

  /// Where in its chat's transcripts the line of one the server draws may
  /// come yet, late, as on a slow disk (S752; [unseenAt]): past this place.
  /// Null once a later line shows it never does.
  late final _is.ColumnString unseenAfter;

  @override
  List<_is.Column> get columns => [
    id,
    sendId,
    chatId,
    at,
    waits,
    given,
    handed,
    typedItem,
    refused,
    leftInBox,
    canceled,
    draftVersion,
    stopsLoop,
    stopLine,
    setsLoopAgain,
    unseenAt,
    unseenAfter,
  ];
}

class SentMessageInclude extends _is.IncludeObject {
  SentMessageInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => SentMessage.t;
}

class SentMessageIncludeList extends _is.IncludeList {
  SentMessageIncludeList._({
    _is.WhereExpressionBuilder<SentMessageTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SentMessage.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => SentMessage.t;
}

class SentMessageRepository {
  const SentMessageRepository._();

  /// Returns a list of [SentMessage]s matching the given query parameters.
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
  Future<List<SentMessage>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SentMessageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SentMessage>(
      where: where?.call(SentMessage.t),
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SentMessage]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SentMessage.t`.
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
  _ida.Stream<List<SentMessage>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SentMessageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SentMessage>(
      where: where?.call(SentMessage.t),
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SentMessage] matching the given query parameters.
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
  Future<SentMessage?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SentMessageTable>? where,
    int? offset,
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SentMessage>(
      where: where?.call(SentMessage.t),
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SentMessage] by its [id] or null if no such row exists.
  Future<SentMessage?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SentMessage>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SentMessage]s in the list and returns the inserted rows.
  ///
  /// The returned [SentMessage]s will have their `id` fields set.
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
  Future<List<SentMessage>> insert(
    _is.DatabaseSession session,
    List<SentMessage> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SentMessage>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SentMessage] and returns the inserted row.
  ///
  /// The returned [SentMessage] will have its `id` field set.
  Future<SentMessage> insertRow(
    _is.DatabaseSession session,
    SentMessage row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<SentMessage>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [SentMessage]s in the list and returns the resulting rows.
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
  /// The returned [SentMessage]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SentMessage>> upsert(
    _is.DatabaseSession session,
    List<SentMessage> rows, {
    required _is.ColumnSelections<SentMessageTable> conflictColumns,
    _is.ColumnSelections<SentMessageTable>? updateColumns,
    _is.WhereExpressionBuilder<SentMessageTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SentMessage>(
      rows,
      conflictColumns: conflictColumns(SentMessage.t),
      updateColumns: updateColumns?.call(SentMessage.t),
      updateWhere: updateWhere?.call(SentMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SentMessage] and returns the resulting row.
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
  /// The returned [SentMessage] will have its `id` field set.
  Future<SentMessage?> upsertRow(
    _is.DatabaseSession session,
    SentMessage row, {
    required _is.ColumnSelections<SentMessageTable> conflictColumns,
    _is.ColumnSelections<SentMessageTable>? updateColumns,
    _is.WhereExpressionBuilder<SentMessageTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SentMessage>(
      row,
      conflictColumns: conflictColumns(SentMessage.t),
      updateColumns: updateColumns?.call(SentMessage.t),
      updateWhere: updateWhere?.call(SentMessage.t),
      transaction: transaction,
    );
  }

  /// Updates all [SentMessage]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SentMessage>> update(
    _is.DatabaseSession session,
    List<SentMessage> rows, {
    _is.ColumnSelections<SentMessageTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SentMessage>(
      rows,
      columns: columns?.call(SentMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SentMessage]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SentMessage> updateRow(
    _is.DatabaseSession session,
    SentMessage row, {
    _is.ColumnSelections<SentMessageTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<SentMessage>(
      row,
      columns: columns?.call(SentMessage.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SentMessage] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SentMessage?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<SentMessageUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<SentMessage>(
      id,
      columnValues: columnValues(SentMessage.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SentMessage]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SentMessage>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<SentMessageUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<SentMessageTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SentMessage>(
      columnValues: columnValues(SentMessage.t.updateTable),
      where: where(SentMessage.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SentMessage]s in the list and returns the deleted rows.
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
  Future<List<SentMessage>> delete(
    _is.DatabaseSession session,
    List<SentMessage> rows, {
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SentMessage>(
      rows,
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SentMessage].
  Future<SentMessage> deleteRow(
    _is.DatabaseSession session,
    SentMessage row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SentMessage>(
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
  Future<List<SentMessage>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SentMessageTable> where,
    _is.OrderByBuilder<SentMessageTable>? orderBy,
    _is.OrderByListBuilder<SentMessageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SentMessage>(
      where: where(SentMessage.t),
      orderBy: orderBy?.call(SentMessage.t),
      orderByList: orderByList?.call(SentMessage.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SentMessageTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<SentMessage>(
      where: where?.call(SentMessage.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SentMessage] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SentMessageTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SentMessage>(
      where: where(SentMessage.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
