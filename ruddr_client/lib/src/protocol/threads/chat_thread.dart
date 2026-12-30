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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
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
@_isc.immutable
abstract class ChatThread
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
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
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['fromAt']),
      words: jsonSerialization['words'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ie4r0r7s.QuotedWords>(
              jsonSerialization['words'],
            ),
      byAgent: _isc.BoolJsonExtension.fromJson(jsonSerialization['byAgent']),
      openedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      replies: jsonSerialization['replies'] as int?,
      lastAt: jsonSerialization['lastAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['lastAt']),
      lastByAgent: jsonSerialization['lastByAgent'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['lastByAgent']),
      yoursIn: jsonSerialization['yoursIn'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['yoursIn']),
      agentAt: jsonSerialization['agentAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['agentAt']),
      readAt: jsonSerialization['readAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['readAt']),
      resolvedAt: jsonSerialization['resolvedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['resolvedAt'],
            ),
      resolvedByAgent: jsonSerialization['resolvedByAgent'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['resolvedByAgent'],
            ),
      folder: jsonSerialization['folder'] as String?,
      path: jsonSerialization['path'] as String?,
      firstLine: jsonSerialization['firstLine'] as int?,
      lastLine: jsonSerialization['lastLine'] as int?,
      waitsOnYou: jsonSerialization['waitsOnYou'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['waitsOnYou']),
      unread: jsonSerialization['unread'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['unread']),
      sendId: jsonSerialization['sendId'] as String?,
      resolveSendId: jsonSerialization['resolveSendId'] as String?,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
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

  /// Returns a shallow copy of this [ChatThread]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatThread copyWith({
    int? id,
    int? chatId,
    int? number,
    String? topic,
    String? fromItem,
    DateTime? fromAt = const _isc.$UndefinedDateTime(),
    _ie4r0r7s.QuotedWords? words = const _UndefinedChatThread$words(),
    bool? byAgent,
    DateTime? openedAt,
    int? replies,
    DateTime? lastAt = const _isc.$UndefinedDateTime(),
    bool? lastByAgent,
    bool? yoursIn,
    DateTime? agentAt = const _isc.$UndefinedDateTime(),
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    DateTime? resolvedAt = const _isc.$UndefinedDateTime(),
    bool? resolvedByAgent,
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

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatThread$words extends _isc.UndefinedSentinel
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
  @_isc.useResult
  @override
  ChatThread copyWith({
    Object? id = _Undefined,
    int? chatId,
    int? number,
    String? topic,
    Object? fromItem = _Undefined,
    DateTime? fromAt = const _isc.$UndefinedDateTime(),
    _ie4r0r7s.QuotedWords? words = const _UndefinedChatThread$words(),
    bool? byAgent,
    DateTime? openedAt,
    int? replies,
    DateTime? lastAt = const _isc.$UndefinedDateTime(),
    bool? lastByAgent,
    bool? yoursIn,
    DateTime? agentAt = const _isc.$UndefinedDateTime(),
    DateTime? readAt = const _isc.$UndefinedDateTime(),
    DateTime? resolvedAt = const _isc.$UndefinedDateTime(),
    Object? resolvedByAgent = _Undefined,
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
      fromAt: fromAt is _isc.UndefinedSentinel ? this.fromAt : fromAt,
      words: words is _isc.UndefinedSentinel ? this.words?.copyWith() : words,
      byAgent: byAgent ?? this.byAgent,
      openedAt: openedAt ?? this.openedAt,
      replies: replies ?? this.replies,
      lastAt: lastAt is _isc.UndefinedSentinel ? this.lastAt : lastAt,
      lastByAgent: lastByAgent ?? this.lastByAgent,
      yoursIn: yoursIn ?? this.yoursIn,
      agentAt: agentAt is _isc.UndefinedSentinel ? this.agentAt : agentAt,
      readAt: readAt is _isc.UndefinedSentinel ? this.readAt : readAt,
      resolvedAt: resolvedAt is _isc.UndefinedSentinel
          ? this.resolvedAt
          : resolvedAt,
      resolvedByAgent: resolvedByAgent is bool?
          ? resolvedByAgent
          : this.resolvedByAgent,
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
