import 'package:flutter/foundation.dart';

// Find in a chat (A550, S758; design page 129): what the server finds of
// what was said in it, as it reads back.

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

  /// A decision, a page or a thread of the chat's, by its name.
  decision,
  page,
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
