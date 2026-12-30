import 'package:flutter/foundation.dart';

import 'chat.dart' show ChatId;

// Find in a chat (A550, S758; design page 129): what the server finds of
// what was said in it, as it reads back; and in every chat (A630, S836;
// design page 133).

/// What a Find found in a chat is.
enum FoundKind {
  /// A message of yours.
  yours,

  /// The chat's agent's words.
  agent,

  /// A message another agent sent its agent.
  mailIn,

  /// A message its agent sent another.
  mailOut,

  /// A decision, a page, an issue or a thread of the chat's, by its name.
  decision,
  page,
  issue,
  thread,

  /// A file or an image a message of yours carried, by its name.
  attached,
}

/// Something in a chat that holds the words looked for: the thread's item it
/// is, by its id, when, and what of it stands round them.
@immutable
class FoundItem {
  const FoundItem({
    required this.itemId,
    required this.kind,
    required this.at,
    required this.text,
    this.name,
    this.seed,
  });

  final String itemId;
  final FoundKind kind;
  final DateTime at;

  /// The words round the first it holds, a line or two of them.
  final String text;

  /// Another agent's name, whose message it is or whom it went to, or a
  /// decision's or a thread's code, as P4.
  final String? name;

  /// The seed of another agent's face.
  final String? seed;

  @override
  bool operator ==(Object other) =>
      other is FoundItem &&
      other.itemId == itemId &&
      other.kind == kind &&
      other.at == at &&
      other.text == text &&
      other.name == name &&
      other.seed == seed;

  @override
  int get hashCode => Object.hash(itemId, kind, at, text, name, seed);
}

/// What a Find in a chat found since it last said, the newest first, and
/// how far back it has read.
@immutable
class ChatFound {
  const ChatFound({
    this.items = const [],
    this.readBackTo,
    this.done = false,
    this.more = false,
  });

  final List<FoundItem> items;

  /// The time it has read back to; null before it says.
  final DateTime? readBackTo;

  /// Whether it's its last: it read the whole chat, or found as many as it
  /// says, [more] of them left unread.
  final bool done;
  final bool more;
}

/// A chat where what a Find among your chats looks for was said: its
/// [newest] message that says it, as the chat's own Find has it, when it was
/// said and [by] whom, and how many of them say it.
@immutable
class MessagesIn {
  const MessagesIn({
    required this.chat,
    required this.newest,
    required this.at,
    required this.by,
    required this.count,
  });

  final ChatId chat;

  /// What the chat's own Find goes to: of what was said in a thread, the
  /// thread's line in the chat, with the message's words.
  final FoundItem newest;

  /// The message's own time and side, a thread's too: yours, an agent's, or a
  /// mail in or out.
  final DateTime at;
  final FoundKind by;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is MessagesIn &&
      other.chat == chat &&
      other.newest == newest &&
      other.at == at &&
      other.by == by &&
      other.count == count;

  @override
  int get hashCode => Object.hash(chat, newest, at, by, count);
}

/// What a Find among your chats found in their messages since it last said:
/// the chats, the latest first as far as each is read. One said again takes
/// its own place, as its count grows.
@immutable
class MessagesFound {
  const MessagesFound({this.chats = const [], this.done = false});

  final List<MessagesIn> chats;

  /// Whether it's its last: it looked in every chat.
  final bool done;
}
