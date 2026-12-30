import 'package:flutter/foundation.dart';
import 'package:ruddr_client/call_words.dart';

import 'chat.dart';
import 'chat_thread.dart';
import 'decision.dart';

// What a call is about, and its words, which the server writes into its
// push too (A386).
export 'package:ruddr_client/call_words.dart'
    show CallType, conversationNamed, decisionNamed, kindOf, sideThreadNamed;

/// How an app shows a call, as the server routes it (calls.md, *Rule*):
/// its quiet toast while it's in front, a system notification while it's
/// behind.
enum CallShow { toast, notification }

/// What a call names, as its push carries it (SPEC §24): its kind, its chat,
/// its decision, Allow? or side thread when it has one, and which [call] of
/// them it is. Your PC's disk's is of no chat (S749).
@immutable
class CallItem {
  const CallItem(
    this.type,
    this.chat, {
    this.decision,
    this.approval,
    this.thread,
    this.call,
    this.also = const [],
  });

  final CallType type;
  final ChatId? chat;
  final DecisionId? decision;
  final String? approval;

  /// The side thread whose answer it is (S834), which its tap opens.
  final ChatThreadId? thread;

  /// Its call's row on the server, which no other call has, as a push names
  /// it (S564); none for one read from the app's lists, or pushed by a
  /// server from before it.
  final int? call;

  /// The other questions of its page that its call stands for (S874), as items
  /// of their own: its notification goes once none of them waits. None where a
  /// push names it, whose notification the server takes down.
  final List<CallItem> also;

  /// The item a push's data names, its values as strings, or null for one
  /// whose kind or chat the app doesn't know, or of no chat but the disk's.
  static CallItem? fromData(Map<String, Object?> data) {
    final type = CallType.values
        .where((type) => type.name == data['type'])
        .firstOrNull;
    final chat = int.tryParse('${data['chatId']}');
    if (type == null || (chat == null && type != CallType.disk)) return null;
    return CallItem(
      type,
      chat == null ? null : ChatId(chat),
      decision: switch (int.tryParse('${data['decisionId']}')) {
        final id? => DecisionId(id),
        null => null,
      },
      approval: switch (data['approvalId']) {
        final String approval when approval.isNotEmpty => approval,
        _ => null,
      },
      thread: switch (int.tryParse('${data['threadId']}')) {
        final id? => ChatThreadId(id),
        null => null,
      },
      call: int.tryParse('${data['callId']}'),
      also: [
        for (final each in '${data['also'] ?? ''}'.split(','))
          if (each.split(':') case [final kind, final id])
            if ((CallType.values.asNameMap()[kind], int.tryParse(id)) case (
              final type?,
              final id?,
            ))
              CallItem(
                type,
                chat == null ? null : ChatId(chat),
                decision: DecisionId(id),
              ),
      ],
    );
  }

  /// It as the push of its [call] names it.
  CallItem numbered(int call) => CallItem(
    type,
    chat,
    decision: decision,
    approval: approval,
    thread: thread,
    call: call,
    also: also,
  );

  /// Its data as a push carries it, and as the app's notifications keep it.
  Map<String, String> get data => {
    'type': type.name,
    if (chat case final chat?) 'chatId': '${chat.value}',
    if (decision case final decision?) 'decisionId': '${decision.value}',
    'approvalId': ?approval,
    if (thread case final thread?) 'threadId': '${thread.value}',
    if (call case final call?) 'callId': '$call',
    if (also.isNotEmpty)
      'also': [
        for (final each in also) '${each.type.name}:${each.decision?.value}',
      ].join(','),
  };

  /// What it is, in words, before its title is known (the shell page's
  /// Calls): a check's own words need its decision read.
  String get kind => kindOf(type);

  /// Whether [other] is this very call, by its row: a chat's two finished
  /// turns, and two replies on one decision, are alike in all else. By all
  /// else where either names no row.
  bool isCallOf(CallItem other) => switch ((call, other.call)) {
    (final mine?, final theirs?) => mine == theirs,
    _ => _about == other._about,
  };

  /// The threads it's read in, by their names ([threadsOfCall]; A674).
  Set<String> get threads => threadsOfCall(
    chat: chat?.value,
    thread: thread?.value,
    decisions: [
      ?decision?.value,
      for (final each in also) ?each.decision?.value,
    ],
  );

  /// What it's about, whichever call of it this is, as a server from before
  /// S564 names it, which names no thread.
  (CallType, ChatId?, DecisionId?, String?) get _about =>
      (type, chat, decision, approval);

  @override
  bool operator ==(Object other) =>
      other is CallItem &&
      other._about == _about &&
      other.thread == thread &&
      other.call == call &&
      listEquals(other.also, also);

  @override
  int get hashCode => Object.hash(_about, thread, call, Object.hashAll(also));

  @override
  String toString() => 'CallItem(${data.values.join(', ')})';
}

/// What the server tells an app that watches the calls: a call it made
/// ([Call]), whether it says which have gone ([GonesTold]), and which have
/// ([CallsGone]).
sealed class CallNews {}

/// Whether the server says which of the calls the app asks about
/// ([AppPlace.asks]) have gone (A643); one from before it doesn't.
@immutable
class GonesTold implements CallNews {
  const GonesTold(this.told);

  final bool told;

  @override
  bool operator ==(Object other) => other is GonesTold && other.told == told;

  @override
  int get hashCode => told.hashCode;
}

/// Of the calls the app asked about ([AppPlace.asks]), those that have gone,
/// by their ids (A643): what each is about waits for you no more.
@immutable
class CallsGone implements CallNews {
  const CallsGone(this.ids);

  final List<int> ids;

  @override
  bool operator ==(Object other) =>
      other is CallsGone && listEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAll(ids);
}

/// A call (SPEC §24; calls.md, *S51's answers*): its item, how this app
/// shows it, and its words as the server read them when it made it.
@immutable
class Call implements CallNews {
  const Call({
    required this.id,
    required this.item,
    required this.at,
    this.showAs,
    this.chatName,
    required this.avatarSeed,
    this.project,
    this.decisionKind,
    this.title,
  });

  /// The call [id] of [item] as its push says it (S834), under its [heading]
  /// ([headingOf]) and over its [title], where nothing else told the app of
  /// it: [avatarSeed] and [project] as its chat's row has them.
  factory Call.pushed(
    int id,
    CallItem item, {
    required DateTime at,
    required String heading,
    required String? title,
    required String avatarSeed,
    required String? project,
  }) {
    final (:chatName, :decision) = headedBy(item.type, heading);
    return Call(
      id: id,
      item: item,
      at: at,
      showAs: CallShow.toast,
      chatName: chatName,
      avatarSeed: avatarSeed,
      project: project,
      decisionKind: decision,
      title: title,
    );
  }

  /// Its call's row: one per item.
  final int id;

  final CallItem item;

  /// When it was made.
  final DateTime at;

  /// How this app shows it; null for a way the app doesn't know.
  final CallShow? showAs;

  /// Its chat's name, as the rail names it, and its avatar's seed.
  final String? chatName;
  final String avatarSeed;

  /// Its chat's project's name.
  final String? project;

  /// Its decision's kind, a check's words differing from a decision's.
  final DecisionKind? decisionKind;

  /// Its item's title: the decision's question, the Allow?'s summary, why
  /// its agent stopped, or the reply's or the turn's first line.
  final String? title;

  ChatId? get chat => item.chat;

  /// What it is, in words: Ready to check for a check.
  String get kind => kindOf(item.type, decisionKind);

  /// Whether its [title] is words an agent wrote, in Markdown
  /// ([titleWrittenOf]).
  bool get titleWritten => titleWrittenOf(item.type);

  /// Its chat's name as it shows, including the same fallback as a push.
  String? get shownChatName =>
      chat == null ? chatName : callChatNameOf(chatName);

  /// The system notification's heading.
  String get heading =>
      headingOf(item.type, decision: decisionKind, chatName: shownChatName);
}

/// Where an app is (calls.md, *S51's answers*): what it runs on, whether
/// it's in front, the chat it shows, if any, and the calls it [shown] you, or
/// nobody ([unseen]).
/// The server routes each call by every app's.
@immutable
class AppPlace {
  const AppPlace({
    required this.platform,
    required this.front,
    this.chat,
    this.reads = const [],
    this.shown = const [],
    this.unseen = const [],
    this.asks = const [],
  });

  /// What it runs on: Windows, macOS or Linux on a desktop, Android or iOS
  /// on a phone (platform.md, *macOS*).
  final TargetPlatform platform;

  /// On a desktop, its window has focus, and the PC had input in the last
  /// 5 minutes, unlocked, as far as its system tells; on a phone, the app
  /// shows.
  final bool front;

  /// The chat it shows, in front or behind.
  final ChatId? chat;

  /// The threads whose newest words stand on its screen, in front or behind, by
  /// their names ([CallItem.threads]; A674): a server that knows of them goes
  /// by these alone, and an older one by [chat].
  final List<String> reads;

  /// Whether [item] is read there: in one of its threads.
  bool shows(CallItem item) => item.threads.any(reads.contains);

  /// The calls it showed you while in front, by their ids, the newest last
  /// (S834): one no app says it showed goes on to your phone.
  final List<int> shown;

  /// Those it showed with nobody there, none of them [shown], once you've left
  /// and until you're back (S838): the server passes a desktop's on, and a
  /// phone's stand as its silent notifications.
  final List<int> unseen;

  /// Those it asks about (A643): its notifications that stand, and those it
  /// showed with nobody there since. The server says which of them have gone,
  /// at once and as each goes ([CallsGone]).
  final List<int> asks;

  @override
  bool operator ==(Object other) =>
      other is AppPlace &&
      other.platform == platform &&
      other.front == front &&
      other.chat == chat &&
      listEquals(other.reads, reads) &&
      listEquals(other.shown, shown) &&
      listEquals(other.unseen, unseen) &&
      listEquals(other.asks, asks);

  @override
  int get hashCode => Object.hash(
    platform,
    front,
    chat,
    Object.hashAll(reads),
    Object.hashAll(shown),
    Object.hashAll(unseen),
    Object.hashAll(asks),
  );

  @override
  String toString() =>
      'AppPlace(${platform.name}, ${front ? 'front' : 'behind'}, '
      '${chat?.value}, reads $reads, shown $shown, unseen $unseen, '
      'asks $asks)';
}
