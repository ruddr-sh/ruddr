/// A call's words, as its notification says them (SPEC §24; calls.md,
/// *A42's answers*; A386): its kind, its heading and its title, the one
/// reading the app shows and the server writes into a push. They take plain
/// values, the server's generated enums mapped onto these. Apart from the
/// client's main library, as it holds no protocol.
library;

import 'message_words.dart';

/// What a call is about (SPEC §24; calls.md, *Rule*): its item's kind, as
/// its push's `type` names it. Each kind keeps its own rule and words.
enum CallType {
  /// A decision or a check that waits for you.
  decision,

  /// A turn you started that ended, an output for you.
  finished,

  /// An Allow? card.
  approval,

  /// An agent stopped by a failure.
  stopped,

  /// A reply to your note on a decision that waits.
  reply,

  /// A review's notes that wait for you.
  review,

  /// The inbox's badge growing.
  github,

  /// Your PC's disk takes no writes, is full, or soon is (S749), a call of
  /// no chat, whose push has its words.
  disk,
}

/// How a decision is answered: with one of its options, lettered A, B…,
/// with any of them, numbered 1, 2…, or, for a check, with its one answer,
/// since it has no options (quiet.md, *A check is a decision whose one
/// answer is Done*).
enum DecisionKind { one, several, check }

/// [type]'s words (the shell page's Calls; A42's answers): Decision, Allow?,
/// Stopped, Reply and Finished, and Review and GitHub, which don't call yet;
/// Ready to check for a decision that's a check, [decision] its kind; and
/// the disk a call of no chat is about.
String kindOf(CallType type, [DecisionKind? decision]) => switch (type) {
  CallType.decision when decision == DecisionKind.check => 'Ready to check',
  CallType.decision => 'Decision',
  CallType.approval => 'Allow?',
  CallType.stopped => 'Stopped',
  CallType.reply => 'Reply',
  CallType.finished => 'Finished',
  CallType.review => 'Review',
  CallType.github => 'GitHub',
  CallType.disk => "Your PC's disk",
};

/// Whether the title of a call of [type] is words an agent wrote, in
/// Markdown: a decision's question, or a reply's or a turn's first line. An
/// Allow?'s summary, a stop's and the rest are a command or the app's
/// words, as written.
bool titleWrittenOf(CallType type) => switch (type) {
  CallType.decision || CallType.reply || CallType.finished => true,
  _ => false,
};

/// What the threads you read are named by, as an app tells its server which
/// stand on its screen (A674): chat [id]'s conversation, side thread [id]'s, a
/// decision's, by its [id], and note [note]'s on page [page].
String conversationNamed(int id) => 'chat:$id';
String sideThreadNamed(int id) => 'thread:$id';
String decisionNamed(int id) => 'decision:$id';
String pageNoteNamed(int page, String note) => 'page:$page/$note';

/// The threads a call is read in (A674; SPEC §24), by their names: [chat]'s
/// conversation, which says all its threads and its decisions do, or its own,
/// of the side [thread] whose answer it is, or of the [decisions] it's about.
/// None for a call of no chat.
Set<String> threadsOfCall({
  required int? chat,
  int? thread,
  Iterable<int> decisions = const [],
}) => {
  if (chat != null) conversationNamed(chat),
  if (thread != null) sideThreadNamed(thread),
  ...decisions.map(decisionNamed),
};

/// The name to show for a call associated with a chat.
String callChatNameOf(String? name) =>
    chatNameOf(title: name == '' ? null : name);

/// What a system notification of a call of [type] is titled: its chat,
/// [chatName], and its kind, [decision] the kind of its decision (calls.md,
/// *A42's answers*). For a call with a chat, [callChatNameOf] supplies its
/// name, including “New chat” for an untitled one. A call with no chat uses
/// the kind alone.
String headingOf(CallType type, {DecisionKind? decision, String? chatName}) =>
    switch (chatName) {
      final name? when name.isNotEmpty => '$name · ${kindOf(type, decision)}',
      _ => kindOf(type, decision),
    };

/// What [heading], a call of [type]'s as [headingOf] titled it, says
/// (S834): its chat's name, null for none, and that its decision is a check,
/// whose kind has words of its own; null for any other.
({String? chatName, DecisionKind? decision}) headedBy(
  CallType type,
  String heading,
) {
  final kind = kindOf(type, DecisionKind.check);
  final dot = heading.lastIndexOf(' · ');
  return (
    chatName: dot < 0 ? null : heading.substring(0, dot),
    decision: type == CallType.decision && heading.endsWith(kind)
        ? DecisionKind.check
        : null,
  );
}

/// The [title] of a call of [type] as a system notification says it, which
/// draws no marks: words its agent wrote ([titleWrittenOf]) as their first
/// line's words, as their bubble reads them (A69), each chat [chats] lists
/// written by its number `@name` (L181); any other as written. The server
/// names them as it writes a push, whose phone has no list of chats behind
/// the app (S376, S557: [ChatNames.byNumber]).
String? notifiedTitleOf(
  CallType type,
  String? title, {
  ChatNames chats = ChatNames.none,
}) => switch (title) {
  final title? when titleWrittenOf(type) => firstLineOf(title, chats: chats),
  final title => title,
};
