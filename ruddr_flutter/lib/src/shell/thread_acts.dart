import 'dart:math' as math;

import 'package:ruddr_client/message_words.dart' show lineWordsOf;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/files.dart' show FilesLines;
import '../model/quoted_words.dart';

// What your acts on a chat's threads make of them, as the server will once
// it takes them (A425): a thread you start, one you write in, and one you
// resolve, each in the frame of the press ([Acts]).

/// [thread], as you resolve it [at] under [sendId], the id it's sent with,
/// as the server will (S94): resolved by you, waiting on you no more. The
/// server's row brings it once it carries that id (S629; A445), or, from a
/// server that gives a Resolve none, as it's resolved, by you or by its
/// agent meanwhile, whose word stands.
Touch<ChatThread> resolving(
  ChatThreadId thread, {
  required DateTime at,
  required String sendId,
}) => Touch(
  chatThreadActs,
  thread,
  makes: (held) => !held.open
      ? held
      : held.copyWith(
          resolvedAt: () => at,
          resolvedByAgent: () => false,
          waitsOnYou: false,
        ),
  shows: (held) => switch (held.resolveSendId) {
    final id? => id == sendId,
    null => !held.open,
  },
);

/// [row], as your acts on their way make it, as your words written in it
/// [at] make it, as the server will (S94): a reply more, yours the last
/// word, open again if it was resolved (threads.md: "Writing opens it
/// again"). A word of its agent's the server tells since stands as the last,
/// and its words before yours are new to you no more. It counts one more than
/// what it's laid over, each act on the thread counting its own reply (A425),
/// until the server's count reaches [counted], the count the server's answer
/// gave it, or, before the answer comes, the count it would make over [row];
/// the server's row brings it then. An act before it that the server refused
/// counts nothing, and this one counts its own reply alone.
Touch<ChatThread> writing(
  ChatThread row, {
  required DateTime at,
  int? counted,
}) {
  final replies = counted ?? row.replies + 1;
  return Touch(
    chatThreadActs,
    row.id,
    makes: (held) {
      final since = held.lastAt != null && held.lastAt!.isAfter(at);
      return held.copyWith(
        replies: held.replies >= replies ? held.replies : held.replies + 1,
        lastAt: since ? null : () => at,
        lastByAgent: since ? null : false,
        yoursIn: true,
        resolvedAt: () => null,
        resolvedByAgent: () => null,
        waitsOnYou: since ? null : false,
        unread: since ? null : false,
      );
    },
    shows: (held) => held.replies >= replies,
  );
}

/// How many threads you started from this window, which numbers each one's
/// id on its way, below every id the server gives.
var _started = 0;

/// A thread of [chat]'s you start [at] with your first words, [text], and
/// how many [pictures] they carry,
/// titled [title], from its message [fromItem] at [fromAt] or on the [words]
/// you selected in it, or on a file's [lines], beside its threads [known],
/// under [sendId], the id it's sent with, as the server will start it (S94):
/// numbered after them, on your title or else your first line, counting the
/// message it's from as its first reply. It stands under an id of its own,
/// below every id the server gives, until the server's answer names it, or,
/// before the answer comes, the thread the server tells carrying [sendId]
/// (S629; A445). From a server before it, whose threads carry none, it's the
/// first thread of [chat]'s that none of [known] is, from the same message,
/// on the same topic: its first words.
Touch<ChatThread> starting(
  ChatId chat, {
  required DateTime at,
  required String text,
  int pictures = 0,
  required String title,
  required List<ChatThread> known,
  required String sendId,
  String? fromItem,
  DateTime? fromAt,
  QuotedWords? words,
  FilesLines? lines,
}) {
  final id = ChatThreadId(-++_started);
  final topic = title.trim().isNotEmpty
      ? title.trim()
      : untitledTopicOf(text, pictures);
  final added = ChatThread(
    id: id,
    chat: chat,
    number: known.fold(0, (most, each) => math.max(most, each.number)) + 1,
    topic: topic,
    openedAt: at,
    fromItem: fromItem,
    fromAt: fromAt,
    words: fromItem == null ? null : words,
    replies: fromItem == null ? 0 : 1,
    lastAt: at,
    yoursIn: true,
    lines: lines,
  );
  final ids = {for (final each in known) each.id};
  return Touch(
    chatThreadActs,
    id,
    adds: added,
    makes: (held) => held,
    shows: (held) => true,
    finds: (held) => switch (held.sendId) {
      final id? => id == sendId,
      null =>
        held.chat == chat &&
            !ids.contains(held.id) &&
            !held.byAgent &&
            held.fromItem == fromItem &&
            held.topic == topic,
    },
  );
}

/// What the server titles a thread started with [text] and its [pictures]
/// and no title of its own (S94): its first line, at most 80 characters, or
/// with none that it's a picture, or how many (L684), else Thread.
String untitledTopicOf(String text, [int pictures = 0]) {
  final line = lineWordsOf(text, pictures).trim().split('\n').first.trim();
  return line.isEmpty
      ? 'Thread'
      : line.length > 80
      ? line.substring(0, 80)
      : line;
}

/// Whether [thread] is one you started that the server hasn't named yet
/// ([starting]).
bool onItsWay(ChatThreadId thread) => thread.value < 0;
