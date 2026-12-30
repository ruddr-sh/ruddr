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
import '../threads/quoted_words.dart' as _ie4r0r7s;

/// A thread of a chat's (S94; docs/features/threads.md): a topic, started
/// from one of its messages or from nothing, by you or its agent. Its
/// messages are yours, tagged with it as they go to its agent
/// (`[thread t4 · <topic>]` before your words), the turns they start, and
/// its agent's replies through `ruddr thread`. This row points at them and
/// never holds their words (SPEC §6): its lines are its spans in the chat's
/// transcripts ([ThreadSpan]), its agent's replies, and the words of its
/// message it started on ([words]), its file in the server's data
/// directory, `threads/<chat>/t<number>.jsonl`.
@_is.immutable
abstract class ChatThread
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  const ChatThread._({
    this.id,
    required this.chatId,
    required this.number,
    required this.topic,
    this.fromItem,
    this.fromAt,
    this.words,
    required this.byAgent,
    required this.openedAt,
    int? replies,
    this.lastAt,
    bool? lastByAgent,
    bool? yoursIn,
    this.agentAt,
    this.readAt,
    this.resolvedAt,
    this.resolvedByAgent,
    this.lastIn,
    this.agentIn,
    this.resolvedIn,
    this.folder,
    this.path,
    this.firstLine,
    this.lastLine,
    this.waitsOnYou,
    this.unread,
    this.sendId,
    this.resolveSendId,
  }) : replies = replies ?? 0,
       lastByAgent = lastByAgent ?? false,
       yoursIn = yoursIn ?? false;

  const factory ChatThread({
    int? id,
    required int chatId,
    required int number,
    required String topic,
    String? fromItem,
    DateTime? fromAt,
    _ie4r0r7s.QuotedWords? words,
    required bool byAgent,
    required DateTime openedAt,
    int? replies,
    DateTime? lastAt,
    bool? lastByAgent,
    bool? yoursIn,
    DateTime? agentAt,
    DateTime? readAt,
    DateTime? resolvedAt,
    bool? resolvedByAgent,
    String? lastIn,
    String? agentIn,
    String? resolvedIn,
    String? folder,
    String? path,
    int? firstLine,
    int? lastLine,
    bool? waitsOnYou,
    bool? unread,
    String? sendId,
    String? resolveSendId,
  }) = _ChatThreadImpl;

  factory ChatThread.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatThread(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      number: jsonSerialization['number'] as int,
      topic: jsonSerialization['topic'] as String,
      fromItem: jsonSerialization['fromItem'] as String?,
      fromAt: jsonSerialization['fromAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['fromAt']),
      words: jsonSerialization['words'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ie4r0r7s.QuotedWords>(
              jsonSerialization['words'],
            ),
      byAgent: _is.BoolJsonExtension.fromJson(jsonSerialization['byAgent']),
      openedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      replies: jsonSerialization['replies'] as int?,
      lastAt: jsonSerialization['lastAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lastAt']),
      lastByAgent: jsonSerialization['lastByAgent'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['lastByAgent']),
      yoursIn: jsonSerialization['yoursIn'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['yoursIn']),
      agentAt: jsonSerialization['agentAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['agentAt']),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      resolvedAt: jsonSerialization['resolvedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['resolvedAt']),
      resolvedByAgent: jsonSerialization['resolvedByAgent'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(
              jsonSerialization['resolvedByAgent'],
            ),
      lastIn: jsonSerialization['lastIn'] as String?,
      agentIn: jsonSerialization['agentIn'] as String?,
      resolvedIn: jsonSerialization['resolvedIn'] as String?,
      folder: jsonSerialization['folder'] as String?,
      path: jsonSerialization['path'] as String?,
      firstLine: jsonSerialization['firstLine'] as int?,
      lastLine: jsonSerialization['lastLine'] as int?,
      waitsOnYou: jsonSerialization['waitsOnYou'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['waitsOnYou']),
      unread: jsonSerialization['unread'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['unread']),
      sendId: jsonSerialization['sendId'] as String?,
      resolveSendId: jsonSerialization['resolveSendId'] as String?,
    );
  }

  static final t = ChatThreadTable();

  static const db = ChatThreadRepository._();

  @override
  final int? id;

  /// The chat it is in, whose agent answers in it.
  final int chatId;

  /// Its number in its chat, as 4 for `t4`: one more each new one, never
  /// reused.
  final int number;

  /// Its topic: the title you gave it, else your first words; its agent's
  /// `--topic`.
  final String topic;

  /// The chat's item it started from (Reply in thread), by its id; null
  /// for one started from nothing.
  final String? fromItem;

  /// When that item came: its line in the chat stands under it there.
  /// Null for one started from nothing, whose line stands at [openedAt].
  final DateTime? fromAt;

  /// The words you selected in that item that it started on (S409;
  /// docs.md, A note on words): its card's head quotes them, and its
  /// first message to its agent did. Null for one started from a whole
  /// message or from nothing, and for one started before S409. They are
  /// the message's words, which the database never holds (SPEC §6): they
  /// are kept in its file, `threads/<chat>/t<number>.jsonl`, and read
  /// from there into the row each time it is sent.
  final _ie4r0r7s.QuotedWords? words;

  /// Whether its agent started it (`ruddr thread open`), else you did.
  final bool byAgent;

  /// When it was started, in UTC.
  final DateTime openedAt;

  /// How many messages it holds after where it started: yours, each turn
  /// of its agent's that answered in it, and each of its agent's replies.
  final int replies;

  /// When its latest message came, in UTC; null for none.
  final DateTime? lastAt;

  /// Whether its latest message is its agent's.
  final bool lastByAgent;

  /// Whether you wrote in it: started it, or sent a message in it.
  final bool yoursIn;

  /// When its agent's latest message in it came, in UTC; null for none.
  final DateTime? agentAt;

  /// Up to when you read its agent's messages (threads.read): the time of
  /// the latest one when the app showed it whole; null for none.
  final DateTime? readAt;

  /// When it was resolved, in UTC; null while it is open. Writing in it,
  /// yours or its agent's, opens it again.
  final DateTime? resolvedAt;

  /// Whether its agent resolved it, else you did; null while it is open.
  final bool? resolvedByAgent;

  /// Its latest message's, [lastAt].
  final String? lastIn;

  /// Its agent's latest message's, [agentAt].
  final String? agentIn;

  /// Its resolving's, [resolvedAt].
  final String? resolvedIn;

  /// Files' note on lines (S132; review.md, Round 3, Files): the
  /// worktree it's on, by its full path, its file from there, and its
  /// first and last line, from 1, as the file had them as you wrote.
  /// Null for a thread on no file's lines.
  final String? folder;

  final String? path;

  final int? firstLine;

  final int? lastLine;

  /// Whether it waits on you, as the Threads door counts it: open, you
  /// wrote in it, and its latest message is its agent's, one you haven't
  /// read ([unread]; L163). Read from the row each time it is sent, never
  /// kept.
  final bool? waitsOnYou;

  /// Whether a message of its agent's in it is newer than [readAt] and
  /// than your last one there. Read from the row each time it is sent,
  /// never kept.
  final bool? unread;

  /// The id the app sent your start of it with (S629; threads.start):
  /// a start of that id sent again starts no other, and the app knows by
  /// it the thread it already shows. Null for one its agent started, one
  /// started with no id, and one from before it. Last, as a migration
  /// adds its column.
  final String? sendId;

  /// The id the app sent your latest Resolve of it with (S629;
  /// threads.resolve), through its opening again: a Resolve of that id
  /// sent again changes nothing. Null for none sent with one. Last, as a
  /// migration adds its column.
  final String? resolveSendId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatThread]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatThread copyWith({
    int? id,
    int? chatId,
    int? number,
    String? topic,
    String? fromItem,
    DateTime? fromAt = const _is.$UndefinedDateTime(),
    _ie4r0r7s.QuotedWords? words = const _UndefinedChatThread$words(),
    bool? byAgent,
    DateTime? openedAt,
    int? replies,
    DateTime? lastAt = const _is.$UndefinedDateTime(),
    bool? lastByAgent,
    bool? yoursIn,
    DateTime? agentAt = const _is.$UndefinedDateTime(),
    DateTime? readAt = const _is.$UndefinedDateTime(),
    DateTime? resolvedAt = const _is.$UndefinedDateTime(),
    bool? resolvedByAgent,
    String? lastIn,
    String? agentIn,
    String? resolvedIn,
    String? folder,
    String? path,
    int? firstLine,
    int? lastLine,
    bool? waitsOnYou,
    bool? unread,
    String? sendId,
    String? resolveSendId,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ChatThread &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.chatId,
                  chatId,
                ) ||
                other.chatId == chatId) &&
            (identical(
                  other.number,
                  number,
                ) ||
                other.number == number) &&
            (identical(
                  other.topic,
                  topic,
                ) ||
                other.topic == topic) &&
            (identical(
                  other.fromItem,
                  fromItem,
                ) ||
                other.fromItem == fromItem) &&
            (identical(
                  other.fromAt,
                  fromAt,
                ) ||
                other.fromAt == fromAt) &&
            (identical(
                  other.words,
                  words,
                ) ||
                other.words == words) &&
            (identical(
                  other.byAgent,
                  byAgent,
                ) ||
                other.byAgent == byAgent) &&
            (identical(
                  other.openedAt,
                  openedAt,
                ) ||
                other.openedAt == openedAt) &&
            (identical(
                  other.replies,
                  replies,
                ) ||
                other.replies == replies) &&
            (identical(
                  other.lastAt,
                  lastAt,
                ) ||
                other.lastAt == lastAt) &&
            (identical(
                  other.lastByAgent,
                  lastByAgent,
                ) ||
                other.lastByAgent == lastByAgent) &&
            (identical(
                  other.yoursIn,
                  yoursIn,
                ) ||
                other.yoursIn == yoursIn) &&
            (identical(
                  other.agentAt,
                  agentAt,
                ) ||
                other.agentAt == agentAt) &&
            (identical(
                  other.readAt,
                  readAt,
                ) ||
                other.readAt == readAt) &&
            (identical(
                  other.resolvedAt,
                  resolvedAt,
                ) ||
                other.resolvedAt == resolvedAt) &&
            (identical(
                  other.resolvedByAgent,
                  resolvedByAgent,
                ) ||
                other.resolvedByAgent == resolvedByAgent) &&
            (identical(
                  other.lastIn,
                  lastIn,
                ) ||
                other.lastIn == lastIn) &&
            (identical(
                  other.agentIn,
                  agentIn,
                ) ||
                other.agentIn == agentIn) &&
            (identical(
                  other.resolvedIn,
                  resolvedIn,
                ) ||
                other.resolvedIn == resolvedIn) &&
            (identical(
                  other.folder,
                  folder,
                ) ||
                other.folder == folder) &&
            (identical(
                  other.path,
                  path,
                ) ||
                other.path == path) &&
            (identical(
                  other.firstLine,
                  firstLine,
                ) ||
                other.firstLine == firstLine) &&
            (identical(
                  other.lastLine,
                  lastLine,
                ) ||
                other.lastLine == lastLine) &&
            (identical(
                  other.waitsOnYou,
                  waitsOnYou,
                ) ||
                other.waitsOnYou == waitsOnYou) &&
            (identical(
                  other.unread,
                  unread,
                ) ||
                other.unread == unread) &&
            (identical(
                  other.sendId,
                  sendId,
                ) ||
                other.sendId == sendId) &&
            (identical(
                  other.resolveSendId,
                  resolveSendId,
                ) ||
                other.resolveSendId == resolveSendId);
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      id,
      chatId,
      number,
      topic,
      fromItem,
      fromAt,
      words,
      byAgent,
      openedAt,
      replies,
      lastAt,
      lastByAgent,
      yoursIn,
      agentAt,
      readAt,
      resolvedAt,
      resolvedByAgent,
      lastIn,
      agentIn,
      resolvedIn,
      folder,
      path,
      firstLine,
      lastLine,
      waitsOnYou,
      unread,
      sendId,
      resolveSendId,
    ]);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatThread',
      if (id != null) 'id': id,
      'chatId': chatId,
      'number': number,
      'topic': topic,
      if (fromItem != null) 'fromItem': fromItem,
      if (fromAt != null) 'fromAt': fromAt?.toJson(),
      if (words != null) 'words': words?.toJson(),
      'byAgent': byAgent,
      'openedAt': openedAt.toJson(),
      'replies': replies,
      if (lastAt != null) 'lastAt': lastAt?.toJson(),
      'lastByAgent': lastByAgent,
      'yoursIn': yoursIn,
      if (agentAt != null) 'agentAt': agentAt?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (resolvedAt != null) 'resolvedAt': resolvedAt?.toJson(),
      if (resolvedByAgent != null) 'resolvedByAgent': resolvedByAgent,
      if (lastIn != null) 'lastIn': lastIn,
      if (agentIn != null) 'agentIn': agentIn,
      if (resolvedIn != null) 'resolvedIn': resolvedIn,
      if (folder != null) 'folder': folder,
      if (path != null) 'path': path,
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
      if (waitsOnYou != null) 'waitsOnYou': waitsOnYou,
      if (unread != null) 'unread': unread,
      if (sendId != null) 'sendId': sendId,
      if (resolveSendId != null) 'resolveSendId': resolveSendId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatThread',
      if (id != null) 'id': id,
      'chatId': chatId,
      'number': number,
      'topic': topic,
      if (fromItem != null) 'fromItem': fromItem,
      if (fromAt != null) 'fromAt': fromAt?.toJson(),
      if (words != null) 'words': words?.toJsonForProtocol(),
      'byAgent': byAgent,
      'openedAt': openedAt.toJson(),
      'replies': replies,
      if (lastAt != null) 'lastAt': lastAt?.toJson(),
      'lastByAgent': lastByAgent,
      'yoursIn': yoursIn,
      if (agentAt != null) 'agentAt': agentAt?.toJson(),
      if (readAt != null) 'readAt': readAt?.toJson(),
      if (resolvedAt != null) 'resolvedAt': resolvedAt?.toJson(),
      if (resolvedByAgent != null) 'resolvedByAgent': resolvedByAgent,
      if (folder != null) 'folder': folder,
      if (path != null) 'path': path,
      if (firstLine != null) 'firstLine': firstLine,
      if (lastLine != null) 'lastLine': lastLine,
      if (waitsOnYou != null) 'waitsOnYou': waitsOnYou,
      if (unread != null) 'unread': unread,
      if (sendId != null) 'sendId': sendId,
      if (resolveSendId != null) 'resolveSendId': resolveSendId,
    };
  }

  static ChatThreadInclude include() {
    return ChatThreadInclude._();
  }

  static ChatThreadIncludeList includeList({
    _is.WhereExpressionBuilder<ChatThreadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    ChatThreadInclude? include,
  }) {
    return ChatThreadIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatThread$words extends _is.UndefinedSentinel
    implements _ie4r0r7s.QuotedWords {
  const _UndefinedChatThread$words();
}

class _ChatThreadImpl extends ChatThread {
  const _ChatThreadImpl({
    int? id,
    required int chatId,
    required int number,
    required String topic,
    String? fromItem,
    DateTime? fromAt,
    _ie4r0r7s.QuotedWords? words,
    required bool byAgent,
    required DateTime openedAt,
    int? replies,
    DateTime? lastAt,
    bool? lastByAgent,
    bool? yoursIn,
    DateTime? agentAt,
    DateTime? readAt,
    DateTime? resolvedAt,
    bool? resolvedByAgent,
    String? lastIn,
    String? agentIn,
    String? resolvedIn,
    String? folder,
    String? path,
    int? firstLine,
    int? lastLine,
    bool? waitsOnYou,
    bool? unread,
    String? sendId,
    String? resolveSendId,
  }) : super._(
         id: id,
         chatId: chatId,
         number: number,
         topic: topic,
         fromItem: fromItem,
         fromAt: fromAt,
         words: words,
         byAgent: byAgent,
         openedAt: openedAt,
         replies: replies,
         lastAt: lastAt,
         lastByAgent: lastByAgent,
         yoursIn: yoursIn,
         agentAt: agentAt,
         readAt: readAt,
         resolvedAt: resolvedAt,
         resolvedByAgent: resolvedByAgent,
         lastIn: lastIn,
         agentIn: agentIn,
         resolvedIn: resolvedIn,
         folder: folder,
         path: path,
         firstLine: firstLine,
         lastLine: lastLine,
         waitsOnYou: waitsOnYou,
         unread: unread,
         sendId: sendId,
         resolveSendId: resolveSendId,
       );

  /// Returns a shallow copy of this [ChatThread]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatThread copyWith({
    Object? id = _Undefined,
    int? chatId,
    int? number,
    String? topic,
    Object? fromItem = _Undefined,
    DateTime? fromAt = const _is.$UndefinedDateTime(),
    _ie4r0r7s.QuotedWords? words = const _UndefinedChatThread$words(),
    bool? byAgent,
    DateTime? openedAt,
    int? replies,
    DateTime? lastAt = const _is.$UndefinedDateTime(),
    bool? lastByAgent,
    bool? yoursIn,
    DateTime? agentAt = const _is.$UndefinedDateTime(),
    DateTime? readAt = const _is.$UndefinedDateTime(),
    DateTime? resolvedAt = const _is.$UndefinedDateTime(),
    Object? resolvedByAgent = _Undefined,
    Object? lastIn = _Undefined,
    Object? agentIn = _Undefined,
    Object? resolvedIn = _Undefined,
    Object? folder = _Undefined,
    Object? path = _Undefined,
    Object? firstLine = _Undefined,
    Object? lastLine = _Undefined,
    Object? waitsOnYou = _Undefined,
    Object? unread = _Undefined,
    Object? sendId = _Undefined,
    Object? resolveSendId = _Undefined,
  }) {
    return ChatThread(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      number: number ?? this.number,
      topic: topic ?? this.topic,
      fromItem: fromItem is String? ? fromItem : this.fromItem,
      fromAt: fromAt is _is.UndefinedSentinel ? this.fromAt : fromAt,
      words: words is _is.UndefinedSentinel ? this.words?.copyWith() : words,
      byAgent: byAgent ?? this.byAgent,
      openedAt: openedAt ?? this.openedAt,
      replies: replies ?? this.replies,
      lastAt: lastAt is _is.UndefinedSentinel ? this.lastAt : lastAt,
      lastByAgent: lastByAgent ?? this.lastByAgent,
      yoursIn: yoursIn ?? this.yoursIn,
      agentAt: agentAt is _is.UndefinedSentinel ? this.agentAt : agentAt,
      readAt: readAt is _is.UndefinedSentinel ? this.readAt : readAt,
      resolvedAt: resolvedAt is _is.UndefinedSentinel
          ? this.resolvedAt
          : resolvedAt,
      resolvedByAgent: resolvedByAgent is bool?
          ? resolvedByAgent
          : this.resolvedByAgent,
      lastIn: lastIn is String? ? lastIn : this.lastIn,
      agentIn: agentIn is String? ? agentIn : this.agentIn,
      resolvedIn: resolvedIn is String? ? resolvedIn : this.resolvedIn,
      folder: folder is String? ? folder : this.folder,
      path: path is String? ? path : this.path,
      firstLine: firstLine is int? ? firstLine : this.firstLine,
      lastLine: lastLine is int? ? lastLine : this.lastLine,
      waitsOnYou: waitsOnYou is bool? ? waitsOnYou : this.waitsOnYou,
      unread: unread is bool? ? unread : this.unread,
      sendId: sendId is String? ? sendId : this.sendId,
      resolveSendId: resolveSendId is String?
          ? resolveSendId
          : this.resolveSendId,
    );
  }
}

class ChatThreadUpdateTable extends _is.UpdateTable<ChatThreadTable> {
  ChatThreadUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<String, String> topic(String value) => _is.ColumnValue(
    table.topic,
    value,
  );

  _is.ColumnValue<String, String> fromItem(String? value) => _is.ColumnValue(
    table.fromItem,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> fromAt(DateTime? value) =>
      _is.ColumnValue(
        table.fromAt,
        value,
      );

  _is.ColumnValue<bool, bool> byAgent(bool value) => _is.ColumnValue(
    table.byAgent,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<int, int> replies(int value) => _is.ColumnValue(
    table.replies,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> lastAt(DateTime? value) =>
      _is.ColumnValue(
        table.lastAt,
        value,
      );

  _is.ColumnValue<bool, bool> lastByAgent(bool value) => _is.ColumnValue(
    table.lastByAgent,
    value,
  );

  _is.ColumnValue<bool, bool> yoursIn(bool value) => _is.ColumnValue(
    table.yoursIn,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> agentAt(DateTime? value) =>
      _is.ColumnValue(
        table.agentAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> readAt(DateTime? value) =>
      _is.ColumnValue(
        table.readAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> resolvedAt(DateTime? value) =>
      _is.ColumnValue(
        table.resolvedAt,
        value,
      );

  _is.ColumnValue<bool, bool> resolvedByAgent(bool? value) => _is.ColumnValue(
    table.resolvedByAgent,
    value,
  );

  _is.ColumnValue<String, String> lastIn(String? value) => _is.ColumnValue(
    table.lastIn,
    value,
  );

  _is.ColumnValue<String, String> agentIn(String? value) => _is.ColumnValue(
    table.agentIn,
    value,
  );

  _is.ColumnValue<String, String> resolvedIn(String? value) => _is.ColumnValue(
    table.resolvedIn,
    value,
  );

  _is.ColumnValue<String, String> folder(String? value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<String, String> path(String? value) => _is.ColumnValue(
    table.path,
    value,
  );

  _is.ColumnValue<int, int> firstLine(int? value) => _is.ColumnValue(
    table.firstLine,
    value,
  );

  _is.ColumnValue<int, int> lastLine(int? value) => _is.ColumnValue(
    table.lastLine,
    value,
  );

  _is.ColumnValue<String, String> sendId(String? value) => _is.ColumnValue(
    table.sendId,
    value,
  );

  _is.ColumnValue<String, String> resolveSendId(String? value) =>
      _is.ColumnValue(
        table.resolveSendId,
        value,
      );
}

class ChatThreadTable extends _is.Table<int?> {
  ChatThreadTable({super.tableRelation}) : super(tableName: 'chat_thread') {
    updateTable = ChatThreadUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    topic = _is.ColumnString(
      'topic',
      this,
    );
    fromItem = _is.ColumnString(
      'fromItem',
      this,
    );
    fromAt = _is.ColumnDateTime(
      'fromAt',
      this,
    );
    byAgent = _is.ColumnBool(
      'byAgent',
      this,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    replies = _is.ColumnInt(
      'replies',
      this,
      hasDefault: true,
    );
    lastAt = _is.ColumnDateTime(
      'lastAt',
      this,
    );
    lastByAgent = _is.ColumnBool(
      'lastByAgent',
      this,
      hasDefault: true,
    );
    yoursIn = _is.ColumnBool(
      'yoursIn',
      this,
      hasDefault: true,
    );
    agentAt = _is.ColumnDateTime(
      'agentAt',
      this,
    );
    readAt = _is.ColumnDateTime(
      'readAt',
      this,
    );
    resolvedAt = _is.ColumnDateTime(
      'resolvedAt',
      this,
    );
    resolvedByAgent = _is.ColumnBool(
      'resolvedByAgent',
      this,
    );
    lastIn = _is.ColumnString(
      'lastIn',
      this,
    );
    agentIn = _is.ColumnString(
      'agentIn',
      this,
    );
    resolvedIn = _is.ColumnString(
      'resolvedIn',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    path = _is.ColumnString(
      'path',
      this,
    );
    firstLine = _is.ColumnInt(
      'firstLine',
      this,
    );
    lastLine = _is.ColumnInt(
      'lastLine',
      this,
    );
    sendId = _is.ColumnString(
      'sendId',
      this,
    );
    resolveSendId = _is.ColumnString(
      'resolveSendId',
      this,
    );
  }

  late final ChatThreadUpdateTable updateTable;

  /// The chat it is in, whose agent answers in it.
  late final _is.ColumnInt chatId;

  /// Its number in its chat, as 4 for `t4`: one more each new one, never
  /// reused.
  late final _is.ColumnInt number;

  /// Its topic: the title you gave it, else your first words; its agent's
  /// `--topic`.
  late final _is.ColumnString topic;

  /// The chat's item it started from (Reply in thread), by its id; null
  /// for one started from nothing.
  late final _is.ColumnString fromItem;

  /// When that item came: its line in the chat stands under it there.
  /// Null for one started from nothing, whose line stands at [openedAt].
  late final _is.ColumnDateTime fromAt;

  /// Whether its agent started it (`ruddr thread open`), else you did.
  late final _is.ColumnBool byAgent;

  /// When it was started, in UTC.
  late final _is.ColumnDateTime openedAt;

  /// How many messages it holds after where it started: yours, each turn
  /// of its agent's that answered in it, and each of its agent's replies.
  late final _is.ColumnInt replies;

  /// When its latest message came, in UTC; null for none.
  late final _is.ColumnDateTime lastAt;

  /// Whether its latest message is its agent's.
  late final _is.ColumnBool lastByAgent;

  /// Whether you wrote in it: started it, or sent a message in it.
  late final _is.ColumnBool yoursIn;

  /// When its agent's latest message in it came, in UTC; null for none.
  late final _is.ColumnDateTime agentAt;

  /// Up to when you read its agent's messages (threads.read): the time of
  /// the latest one when the app showed it whole; null for none.
  late final _is.ColumnDateTime readAt;

  /// When it was resolved, in UTC; null while it is open. Writing in it,
  /// yours or its agent's, opens it again.
  late final _is.ColumnDateTime resolvedAt;

  /// Whether its agent resolved it, else you did; null while it is open.
  late final _is.ColumnBool resolvedByAgent;

  /// Its latest message's, [lastAt].
  late final _is.ColumnString lastIn;

  /// Its agent's latest message's, [agentAt].
  late final _is.ColumnString agentIn;

  /// Its resolving's, [resolvedAt].
  late final _is.ColumnString resolvedIn;

  /// Files' note on lines (S132; review.md, Round 3, Files): the
  /// worktree it's on, by its full path, its file from there, and its
  /// first and last line, from 1, as the file had them as you wrote.
  /// Null for a thread on no file's lines.
  late final _is.ColumnString folder;

  late final _is.ColumnString path;

  late final _is.ColumnInt firstLine;

  late final _is.ColumnInt lastLine;

  /// The id the app sent your start of it with (S629; threads.start):
  /// a start of that id sent again starts no other, and the app knows by
  /// it the thread it already shows. Null for one its agent started, one
  /// started with no id, and one from before it. Last, as a migration
  /// adds its column.
  late final _is.ColumnString sendId;

  /// The id the app sent your latest Resolve of it with (S629;
  /// threads.resolve), through its opening again: a Resolve of that id
  /// sent again changes nothing. Null for none sent with one. Last, as a
  /// migration adds its column.
  late final _is.ColumnString resolveSendId;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    number,
    topic,
    fromItem,
    fromAt,
    byAgent,
    openedAt,
    replies,
    lastAt,
    lastByAgent,
    yoursIn,
    agentAt,
    readAt,
    resolvedAt,
    resolvedByAgent,
    lastIn,
    agentIn,
    resolvedIn,
    folder,
    path,
    firstLine,
    lastLine,
    sendId,
    resolveSendId,
  ];
}

class ChatThreadInclude extends _is.IncludeObject {
  ChatThreadInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatThread.t;
}

class ChatThreadIncludeList extends _is.IncludeList {
  ChatThreadIncludeList._({
    _is.WhereExpressionBuilder<ChatThreadTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatThread.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatThread.t;
}

class ChatThreadRepository {
  const ChatThreadRepository._();

  /// Returns a list of [ChatThread]s matching the given query parameters.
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
  Future<List<ChatThread>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatThreadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatThread>(
      where: where?.call(ChatThread.t),
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatThread]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatThread.t`.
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
  _ida.Stream<List<ChatThread>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatThreadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatThread>(
      where: where?.call(ChatThread.t),
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatThread] matching the given query parameters.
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
  Future<ChatThread?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatThreadTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatThread>(
      where: where?.call(ChatThread.t),
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatThread] by its [id] or null if no such row exists.
  Future<ChatThread?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatThread>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatThread]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatThread]s will have their `id` fields set.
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
  Future<List<ChatThread>> insert(
    _is.DatabaseSession session,
    List<ChatThread> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatThread>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatThread] and returns the inserted row.
  ///
  /// The returned [ChatThread] will have its `id` field set.
  Future<ChatThread> insertRow(
    _is.DatabaseSession session,
    ChatThread row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatThread>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatThread]s in the list and returns the resulting rows.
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
  /// The returned [ChatThread]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatThread>> upsert(
    _is.DatabaseSession session,
    List<ChatThread> rows, {
    required _is.ColumnSelections<ChatThreadTable> conflictColumns,
    _is.ColumnSelections<ChatThreadTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatThreadTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatThread>(
      rows,
      conflictColumns: conflictColumns(ChatThread.t),
      updateColumns: updateColumns?.call(ChatThread.t),
      updateWhere: updateWhere?.call(ChatThread.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatThread] and returns the resulting row.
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
  /// The returned [ChatThread] will have its `id` field set.
  Future<ChatThread?> upsertRow(
    _is.DatabaseSession session,
    ChatThread row, {
    required _is.ColumnSelections<ChatThreadTable> conflictColumns,
    _is.ColumnSelections<ChatThreadTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatThreadTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatThread>(
      row,
      conflictColumns: conflictColumns(ChatThread.t),
      updateColumns: updateColumns?.call(ChatThread.t),
      updateWhere: updateWhere?.call(ChatThread.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatThread]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatThread>> update(
    _is.DatabaseSession session,
    List<ChatThread> rows, {
    _is.ColumnSelections<ChatThreadTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatThread>(
      rows,
      columns: columns?.call(ChatThread.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatThread]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatThread> updateRow(
    _is.DatabaseSession session,
    ChatThread row, {
    _is.ColumnSelections<ChatThreadTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatThread>(
      row,
      columns: columns?.call(ChatThread.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatThread] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatThread?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatThreadUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatThread>(
      id,
      columnValues: columnValues(ChatThread.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatThread]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatThread>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatThreadUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatThreadTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatThread>(
      columnValues: columnValues(ChatThread.t.updateTable),
      where: where(ChatThread.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatThread]s in the list and returns the deleted rows.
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
  Future<List<ChatThread>> delete(
    _is.DatabaseSession session,
    List<ChatThread> rows, {
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatThread>(
      rows,
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatThread].
  Future<ChatThread> deleteRow(
    _is.DatabaseSession session,
    ChatThread row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatThread>(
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
  Future<List<ChatThread>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatThreadTable> where,
    _is.OrderByBuilder<ChatThreadTable>? orderBy,
    _is.OrderByListBuilder<ChatThreadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatThread>(
      where: where(ChatThread.t),
      orderBy: orderBy?.call(ChatThread.t),
      orderByList: orderByList?.call(ChatThread.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatThreadTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatThread>(
      where: where?.call(ChatThread.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatThread] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatThreadTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatThread>(
      where: where(ChatThread.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
