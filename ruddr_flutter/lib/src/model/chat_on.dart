import 'package:flutter/foundation.dart';

import 'chat.dart' show ChatId;
import 'page.dart' show PageId;
import 'pull_standing.dart' show PullState, ReviewPull;

// What a chat is on, on GitHub (S1027; review.md, *What a chat is on*;
// beside-chat/p1 D): its pull requests and its issues, each once, whichever ways
// it's on it.

/// What a chat is on: its [pulls], then the [issues] none of them closes, the
/// one it came to last first in each.
@immutable
class ChatOn {
  const ChatOn({this.pulls = const [], this.issues = const []});

  /// What a chat on nothing is on, and any chat from a server before S1027.
  static const nothing = ChatOn();

  final List<ChatPull> pulls;
  final List<ChatIssue> issues;

  bool get isEmpty => pulls.isEmpty && issues.isEmpty;

  /// Its pull requests that go on, those that wait on you first, then its open
  /// issues, its pull requests that are over, and its closed issues: the order all
  /// of it is read in.
  Iterable<ChatPull> get pullsGoingOn => [
    ...pulls.where((pull) => !pull.ended && pull.waitsOnYou),
    ...pulls.where((pull) => !pull.ended && !pull.waitsOnYou),
  ];
  Iterable<ChatIssue> get issuesOpen => issues.where((issue) => !issue.ended);
  Iterable<ChatPull> get pullsOver => pulls.where((pull) => pull.ended);
  Iterable<ChatIssue> get issuesOver => issues.where((issue) => issue.ended);

  /// The first of it in that order, a pull request or an issue; neither for none.
  (ChatPull?, ChatIssue?) get first {
    if (pullsGoingOn.firstOrNull case final pull?) return (pull, null);
    if (issuesOpen.firstOrNull case final issue?) return (null, issue);
    if (pullsOver.firstOrNull case final pull?) return (pull, null);
    return (null, issuesOver.firstOrNull);
  }

  /// The one whose checks its Code door wears: the first that waits on you, else
  /// the first that's open or a draft, as the server says; null for none.
  ChatPull? get leads => pulls.where((pull) => pull.leads).firstOrNull;

  @override
  bool operator ==(Object other) =>
      other is ChatOn &&
      listEquals(other.pulls, pulls) &&
      listEquals(other.issues, issues);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(pulls), Object.hashAll(issues));
}

/// A pull request a chat is on: one its agent opened, one under review in it, or
/// one you linked.
@immutable
class ChatPull {
  const ChatPull({
    required this.repository,
    required this.number,
    this.title,
    this.page,
    this.pull,
    this.waitsOnYou = false,
    this.leads = false,
    this.member,
    this.linked = false,
    this.issues = const [],
    required this.at,
    this.endedAt,
  });

  /// Its repository, as `owner/name`, and its number: its address.
  final String repository;
  final int number;

  /// Null while nobody read it.
  final String? title;

  /// Its review's page, the chat's or its team's member's; null for none.
  final PageId? page;

  /// How it stands, as its review's card says it; null while nobody read it.
  final ReviewPull? pull;

  /// Whether it waits on you, as its review's row in Work says; of one with no
  /// review, whether it's your move on GitHub.
  final bool waitsOnYou;

  /// Whether it's the one [ChatOn.leads] is.
  final bool leads;

  /// In a coordinator's chat, the member whose it is; null for its own.
  final ChatId? member;

  /// Whether you linked it, and nothing else has the chat on it: what
  /// `Backend.unlink` takes off.
  final bool linked;

  /// The issues it closes, in the order it names them.
  final List<ChatIssue> issues;

  /// When the chat came to it.
  final DateTime at;

  /// When it merged or closed, whose day it stays for; null while it's open.
  final DateTime? endedAt;

  /// Whether it's over: merged or closed.
  bool get ended =>
      endedAt != null ||
      switch (pull?.state) {
        PullState.merged || PullState.closed => true,
        PullState.open || PullState.draft || null => false,
      };

  @override
  bool operator ==(Object other) =>
      other is ChatPull &&
      other.repository == repository &&
      other.number == number &&
      other.title == title &&
      other.page == page &&
      other.pull == pull &&
      other.waitsOnYou == waitsOnYou &&
      other.leads == leads &&
      other.member == member &&
      other.linked == linked &&
      listEquals(other.issues, issues) &&
      other.at == at &&
      other.endedAt == endedAt;

  @override
  int get hashCode => Object.hash(
    repository,
    number,
    title,
    page,
    pull,
    waitsOnYou,
    leads,
    member,
    linked,
    Object.hashAll(issues),
    at,
    endedAt,
  );
}

/// An issue a chat is on: one that a pull request of its closes, one you gave it,
/// one you linked, or one its agent opened.
@immutable
class ChatIssue {
  const ChatIssue({
    required this.repository,
    required this.number,
    this.title,
    this.open,
    this.onIt,
    this.openedHere = false,
    this.linked = false,
    required this.at,
    this.endedAt,
  });

  /// Its repository, as `owner/name`, and its number: its address.
  final String repository;
  final int number;

  /// Null while nobody read it.
  final String? title;

  /// Null while nobody read it.
  final bool? open;

  /// The chat that's on it, this one before any other, as its row in Issues
  /// shows it; null for none.
  final ChatId? onIt;

  /// Whether the chat's agent opened it.
  final bool openedHere;

  /// Whether you linked it, and nothing else has the chat on it: what
  /// `Backend.unlink` takes off.
  final bool linked;

  /// When the chat came to it.
  final DateTime at;

  /// When it closed, whose day it stays for; null while it's open.
  final DateTime? endedAt;

  /// Whether it's over: closed.
  bool get ended => endedAt != null || open == false;

  @override
  bool operator ==(Object other) =>
      other is ChatIssue &&
      other.repository == repository &&
      other.number == number &&
      other.title == title &&
      other.open == open &&
      other.onIt == onIt &&
      other.openedHere == openedHere &&
      other.linked == linked &&
      other.at == at &&
      other.endedAt == endedAt;

  @override
  int get hashCode => Object.hash(
    repository,
    number,
    title,
    open,
    onIt,
    openedHere,
    linked,
    at,
    endedAt,
  );
}
