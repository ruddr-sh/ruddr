import 'package:flutter/foundation.dart';

import 'chat.dart';
import 'decision.dart';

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
}

/// How an app shows a call, as the server routes it (calls.md, *Rule*):
/// its quiet toast while it's in front, a system notification while it's
/// behind.
enum CallShow { toast, notification }

/// What a call names, as its push carries it (SPEC §24): its kind, its chat,
/// and its decision or Allow? when it has one. One call is made per item.
@immutable
class CallItem {
  const CallItem(this.type, this.chat, {this.decision, this.approval});

  final CallType type;
  final ChatId chat;
  final DecisionId? decision;
  final String? approval;

  /// The item a push's data names, its values as strings, or null for one
  /// whose kind or chat the app doesn't know.
  static CallItem? fromData(Map<String, Object?> data) {
    final type = CallType.values
        .where((type) => type.name == data['type'])
        .firstOrNull;
    final chat = int.tryParse('${data['chatId']}');
    if (type == null || chat == null) return null;
    return CallItem(
      type,
      ChatId(chat),
      decision: switch (int.tryParse('${data['decisionId']}')) {
        final id? => DecisionId(id),
        null => null,
      },
      approval: switch (data['approvalId']) {
        final String approval when approval.isNotEmpty => approval,
        _ => null,
      },
    );
  }

  /// Its data as a push carries it, and as the app's notifications keep it.
  Map<String, String> get data => {
    'type': type.name,
    'chatId': '${chat.value}',
    if (decision case final decision?) 'decisionId': '${decision.value}',
    'approvalId': ?approval,
  };

  /// What it is, in words, before its title is known (the shell page's
  /// Calls): a check's own words need its decision read.
  String get kind => kindOf(type);

  @override
  bool operator ==(Object other) =>
      other is CallItem &&
      other.type == type &&
      other.chat == chat &&
      other.decision == decision &&
      other.approval == approval;

  @override
  int get hashCode => Object.hash(type, chat, decision, approval);

  @override
  String toString() => 'CallItem(${data.values.join(', ')})';
}

/// [type]'s words (the shell page's Calls; A42's answers): Decision, Allow?,
/// Stopped, Reply and Finished, and Review and GitHub, which don't call yet.
String kindOf(CallType type, [DecisionKind? decision]) => switch (type) {
  CallType.decision when decision == DecisionKind.check => 'Ready to check',
  CallType.decision => 'Decision',
  CallType.approval => 'Allow?',
  CallType.stopped => 'Stopped',
  CallType.reply => 'Reply',
  CallType.finished => 'Finished',
  CallType.review => 'Review',
  CallType.github => 'GitHub',
};

/// A call (SPEC §24; calls.md, *S51's answers*): its item, how this app
/// shows it, and its words as the server read them when it made it.
@immutable
class Call {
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
    this.titleChats = const {},
  });

  /// Its call's row: one per item.
  final int id;

  final CallItem item;

  /// When it was made.
  final DateTime at;

  /// How this app shows it; null for one read for the phone's notification.
  final CallShow? showAs;

  /// Its chat's name, as the rail names it, and its avatar's seed.
  final String? chatName;
  final String avatarSeed;

  /// Its chat's project's name.
  final String? project;

  /// Its decision's kind, a check's words differing from a decision's.
  final DecisionKind? decisionKind;

  /// Its item's title: the decision's question, the Allow?'s summary, the
  /// stop, or the reply's or the turn's first line.
  final String? title;

  /// The names of the chats its [title] numbers, as `chat 26`, by their
  /// numbers, as the server read them when it sent it (S376), null for one
  /// with no name yet: what a device with no list of chats, as the phone's
  /// push behind the app, names them by, as its rail does (chatNameOf).
  final Map<int, String?> titleChats;

  ChatId get chat => item.chat;

  /// What it is, in words: Ready to check for a check.
  String get kind => kindOf(item.type, decisionKind);

  /// Whether its [title] is words an agent wrote, in Markdown: a decision's
  /// question, or a reply's or a turn's first line. An Allow?'s summary, a
  /// stop's and the rest are a command or the app's words, as written.
  bool get titleWritten => switch (item.type) {
    CallType.decision || CallType.reply || CallType.finished => true,
    _ => false,
  };

  /// What a system notification of it is titled: its chat and its kind
  /// (calls.md, *A42's answers*), or the kind alone for a chat with no name.
  String get heading => switch (chatName) {
    final name? when name.isNotEmpty => '$name · $kind',
    _ => kind,
  };
}

/// Where an app is (calls.md, *S51's answers*): what it runs on, whether
/// it's in front, and the chat it shows, if any. The server routes each call
/// by every app's.
@immutable
class AppPlace {
  const AppPlace({required this.platform, required this.front, this.chat});

  /// What it runs on: Windows, macOS or Linux on a desktop, Android or iOS
  /// on a phone (platform.md, *macOS*).
  final TargetPlatform platform;

  /// On a desktop, its window has focus, and on Windows the PC had input
  /// in the last 5 minutes, unlocked; on a phone, the app shows.
  final bool front;

  /// The chat it shows, in front or behind.
  final ChatId? chat;

  @override
  bool operator ==(Object other) =>
      other is AppPlace &&
      other.platform == platform &&
      other.front == front &&
      other.chat == chat;

  @override
  int get hashCode => Object.hash(platform, front, chat);

  @override
  String toString() =>
      'AppPlace(${platform.name}, ${front ? 'front' : 'behind'}, '
      '${chat?.value})';
}
