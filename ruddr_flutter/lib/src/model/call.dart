import 'package:flutter/foundation.dart';
import 'package:ruddr_client/call_words.dart';

import 'chat.dart';
import 'decision.dart';

// What a call is about, and its words, which the server writes into its
// push too (A386).
export 'package:ruddr_client/call_words.dart' show CallType, kindOf;

/// How an app shows a call, as the server routes it (calls.md, *Rule*):
/// its quiet toast while it's in front, a system notification while it's
/// behind.
enum CallShow { toast, notification }

/// What a call names, as its push carries it (SPEC §24): its kind, its chat,
/// its decision or Allow? when it has one, and which [call] of them it is.
/// Your PC's disk's is of no chat (S749), so its push has its words, [said],
/// as nothing can be read for them.
@immutable
class CallItem {
  const CallItem(
    this.type,
    this.chat, {
    this.decision,
    this.approval,
    this.call,
    this.said,
  });

  final CallType type;
  final ChatId? chat;
  final DecisionId? decision;
  final String? approval;

  /// Its call's row on the server, which no other call has, as a push names
  /// it (S564); none for one read from the app's lists, or pushed by a
  /// server from before it.
  final int? call;

  /// What its push says of itself, a heading over a line, where it's of no
  /// chat; none for one of a chat, whose words its [Call] has.
  final ({String heading, String? title})? said;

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
      call: int.tryParse('${data['callId']}'),
      said: switch ((chat, data['heading'], data['title'])) {
        (null, final String heading, final title) when heading.isNotEmpty => (
          heading: heading,
          title: title is String && title.isNotEmpty ? title : null,
        ),
        _ => null,
      },
    );
  }

  /// Its data as a push carries it, and as the app's notifications keep it.
  Map<String, String> get data => {
    'type': type.name,
    if (chat case final chat?) 'chatId': '${chat.value}',
    if (decision case final decision?) 'decisionId': '${decision.value}',
    'approvalId': ?approval,
    if (call case final call?) 'callId': '$call',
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

  /// What it's about, whichever call of it this is.
  (CallType, ChatId?, DecisionId?, String?) get _about =>
      (type, chat, decision, approval);

  @override
  bool operator ==(Object other) =>
      other is CallItem && other._about == _about && other.call == call;

  @override
  int get hashCode => Object.hash(_about, call);

  @override
  String toString() => 'CallItem(${data.values.join(', ')})';
}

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

  ChatId? get chat => item.chat;

  /// What it is, in words: Ready to check for a check.
  String get kind => kindOf(item.type, decisionKind);

  /// Whether its [title] is words an agent wrote, in Markdown
  /// ([titleWrittenOf]).
  bool get titleWritten => titleWrittenOf(item.type);

  /// What a system notification of it is titled: its chat and its kind, or
  /// the kind alone for a chat with no name ([headingOf]).
  String get heading =>
      headingOf(item.type, decision: decisionKind, chatName: chatName);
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

  /// On a desktop, its window has focus, and the PC had input in the last
  /// 5 minutes, unlocked, as far as its system tells; on a phone, the app
  /// shows.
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
