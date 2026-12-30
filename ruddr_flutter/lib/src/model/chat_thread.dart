import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'files.dart';
import 'quoted_words.dart';

/// A chat's thread, by its row's id on the server (S94).
extension type const ChatThreadId(int value) {}

/// A thread of a chat's (threads.md; S94): a topic, started from one of the
/// chat's messages or from nothing, by you or its agent; its messages, which
/// its pages bring, and where it stands: how many replies, whose word is the
/// last, what of its agent's you haven't read, and who resolved it and when.
/// A thread holds messages alone, never a decision or a thread of its own.
@immutable
class ChatThread {
  const ChatThread({
    required this.id,
    required this.chat,
    required this.number,
    required this.topic,
    required this.openedAt,
    this.fromItem,
    this.fromAt,
    this.words,
    this.byAgent = false,
    this.replies = 0,
    this.lastAt,
    this.lastByAgent = false,
    this.yoursIn = false,
    this.agentAt,
    this.readAt,
    this.resolvedAt,
    this.resolvedByAgent,
    this.waitsOnYou = false,
    this.unread = false,
    this.lines,
    this.sendId,
    this.resolveSendId,
  });

  final ChatThreadId id;

  /// The chat it is in, whose agent answers in it.
  final ChatId chat;

  /// Its number in its chat, as 4 for `t4`.
  final int number;

  /// Its topic: the title you gave it, else your first words, or its
  /// agent's.
  final String topic;

  /// When it was started.
  final DateTime openedAt;

  /// The chat's item it started from (Reply in thread), by its id, and when
  /// that came; null for one started from nothing.
  final String? fromItem;
  final DateTime? fromAt;

  /// The words you selected in that item that it started on (S409; docs.md,
  /// *A note on words*): its card's head quotes them, and they stay marked
  /// in the message while it's open; null for one on a whole message or on
  /// nothing.
  final QuotedWords? words;

  /// Whether its agent started it, else you did.
  final bool byAgent;

  /// How many messages it holds after where it started: yours, each turn of
  /// its agent's that answered in it, and each of its agent's replies.
  final int replies;

  /// When its latest message came, and whether it is its agent's.
  final DateTime? lastAt;
  final bool lastByAgent;

  /// Whether you wrote in it: started it, or sent a message in it.
  final bool yoursIn;

  /// When its agent's latest message in it came, and up to when you read
  /// them; null for none.
  final DateTime? agentAt;
  final DateTime? readAt;

  /// When it was resolved, and whether its agent resolved it, else you;
  /// null while it is open. Writing in it opens it again.
  final DateTime? resolvedAt;
  final bool? resolvedByAgent;

  /// Whether it waits on you, as the Threads door counts it: open, you wrote
  /// in it, and its latest message is its agent's.
  final bool waitsOnYou;

  /// Whether a message of its agent's in it, after your last one there, is
  /// one you haven't read.
  final bool unread;

  /// The lines of a worktree's file it's on, a note of Files' (S132; A118);
  /// none for a thread on no file's lines.
  final FilesLines? lines;

  /// The id the app sent your start of it with (S629; A445): by it a
  /// window knows the thread it shows as you start it. None for one its
  /// agent started, one started with none, and from a server before it.
  final String? sendId;

  /// The id the app sent your latest Resolve of it with (S629; A445),
  /// through its opening again since; none for none sent with one.
  final String? resolveSendId;

  bool get open => resolvedAt == null;

  /// What a screen reader calls it, as its card's name.
  String get called => 'Thread $topic';

  /// Its tag, as its agent knows it: `t4`.
  String get code => 't$number';

  /// When it last moved, as its list orders it, the latest first: its
  /// latest message, or else when it was started.
  DateTime get movedAt => lastAt ?? openedAt;

  /// It once its agent answered in it [at] that time: its latest word is
  /// that answer, which you haven't read, and which waits on you where you
  /// wrote in it.
  ChatThread answeredAt(DateTime at) => ChatThread(
    id: id,
    chat: chat,
    number: number,
    topic: topic,
    openedAt: openedAt,
    fromItem: fromItem,
    fromAt: fromAt,
    words: words,
    byAgent: byAgent,
    replies: replies + 1,
    lastAt: at,
    lastByAgent: true,
    yoursIn: yoursIn,
    agentAt: at,
    readAt: readAt,
    resolvedAt: resolvedAt,
    resolvedByAgent: resolvedByAgent,
    waitsOnYou: yoursIn && resolvedAt == null,
    unread: true,
    lines: lines,
    sendId: sendId,
    resolveSendId: resolveSendId,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatThread &&
      other.id == id &&
      other.chat == chat &&
      other.number == number &&
      other.topic == topic &&
      other.openedAt == openedAt &&
      other.fromItem == fromItem &&
      other.fromAt == fromAt &&
      other.words == words &&
      other.byAgent == byAgent &&
      other.replies == replies &&
      other.lastAt == lastAt &&
      other.lastByAgent == lastByAgent &&
      other.yoursIn == yoursIn &&
      other.agentAt == agentAt &&
      other.readAt == readAt &&
      other.resolvedAt == resolvedAt &&
      other.resolvedByAgent == resolvedByAgent &&
      other.waitsOnYou == waitsOnYou &&
      other.unread == unread &&
      other.lines == lines &&
      other.sendId == sendId &&
      other.resolveSendId == resolveSendId;

  @override
  int get hashCode => Object.hash(
    id,
    chat,
    number,
    topic,
    openedAt,
    fromItem,
    Object.hash(fromAt, words),
    byAgent,
    replies,
    lastAt,
    lastByAgent,
    yoursIn,
    agentAt,
    readAt,
    resolvedAt,
    resolvedByAgent,
    waitsOnYou,
    unread,
    Object.hash(lines, sendId, resolveSendId),
  );

  /// It with what's given changed, the rest as it is, as an act of yours
  /// makes it until the server tells it so (A425): a value getter sets a
  /// part that can be none.
  ChatThread copyWith({
    int? replies,
    ValueGetter<DateTime?>? lastAt,
    bool? lastByAgent,
    bool? yoursIn,
    ValueGetter<DateTime?>? resolvedAt,
    ValueGetter<bool?>? resolvedByAgent,
    bool? waitsOnYou,
    bool? unread,
  }) => ChatThread(
    id: id,
    chat: chat,
    number: number,
    topic: topic,
    openedAt: openedAt,
    fromItem: fromItem,
    fromAt: fromAt,
    words: words,
    byAgent: byAgent,
    replies: replies ?? this.replies,
    lastAt: lastAt == null ? this.lastAt : lastAt(),
    lastByAgent: lastByAgent ?? this.lastByAgent,
    yoursIn: yoursIn ?? this.yoursIn,
    agentAt: agentAt,
    readAt: readAt,
    resolvedAt: resolvedAt == null ? this.resolvedAt : resolvedAt(),
    resolvedByAgent: resolvedByAgent == null
        ? this.resolvedByAgent
        : resolvedByAgent(),
    waitsOnYou: waitsOnYou ?? this.waitsOnYou,
    unread: unread ?? this.unread,
    lines: lines,
    sendId: sendId,
    resolveSendId: resolveSendId,
  );

  @override
  String toString() => 'ChatThread($code, $topic)';
}
