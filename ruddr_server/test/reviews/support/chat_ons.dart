import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../hc/support/waits.dart';

/// What a device that shows chat [chatId] is told it's on (S1027), followed until
/// the test or group ends, its first list waited for.
Future<List<ChatOn>> followingOn(DecisionWorld world, int chatId) async {
  final told = <ChatOn>[];
  final watching = world.reviews.chatOn(chatId).listen(told.add);
  addTearDown(watching.cancel);
  await until(() => told.isNotEmpty, what: 'what chat $chatId is on');
  return told;
}

/// Has the words of every chat in [world] stay unread, as those of a record of
/// gigabytes do a while (S1050), until what it gives completes, or the test is over.
Completer<void> longToRead(DecisionWorld world) {
  final isRead = Completer<void>();
  final read = world.decisions.chatAddresses!;
  world.decisions.chatAddresses = (chatId) async {
    await isRead.future;
    return read(chatId);
  };
  addTearDown(() {
    if (!isRead.isCompleted) isRead.complete();
  });
  return isRead;
}

/// Waits until the last of [told] is as [asked] says; one that never is fails with
/// what the chat was last told.
Future<void> untilTold(
  List<ChatOn> told,
  bool Function(ChatOn on) asked, {
  required String what,
}) async {
  try {
    await until(() => asked(told.last), what: what);
  } on TimeoutException {
    fail('waited for $what; it was last on:\n${linesOn(told.last).join('\n')}');
  }
}

/// [untilTold] that it's on [pulls] and [issues], those apart from its pull
/// requests, by their numbers, in their order.
Future<void> untilOn(
  List<ChatOn> told, {
  List<int> pulls = const [],
  List<int> issues = const [],
}) => untilTold(
  told,
  (on) =>
      '${[for (final pull in on.pulls) pull.number]}' == '$pulls' &&
      '${[for (final issue in on.issues) issue.number]}' == '$issues',
  what: 'a chat on the pull requests $pulls and the issues $issues',
);

/// [on] in lines, as [pullLine] and [issueLine] have them: its pull requests,
/// each with the issues it closes under it, then its other issues.
List<String> linesOn(ChatOn on) => [
  for (final pull in on.pulls) ...[
    pullLine(pull),
    for (final issue in pull.issues) '  ${issueLine(issue)}',
  ],
  for (final issue in on.issues) issueLine(issue),
];

/// [pull] in a line: its number and title, its state, and what else is so of it.
String pullLine(ChatPull pull) => [
  '#${pull.number} ${pull.title ?? 'with no title'}',
  pull.pull?.state.name ?? 'not read',
  if (pull.leads) 'leads',
  if (pull.waitsOnYou) 'waits on you',
  if (pull.linked) 'linked by you',
].join(' · ');

/// [issue] in a line: its number and title, whether it's open, and what else is
/// so of it.
String issueLine(ChatIssue issue) => [
  '#${issue.number} ${issue.title ?? 'with no title'}',
  switch (issue.open) {
    true => 'open',
    false => 'closed',
    null => 'not read',
  },
  if (issue.openedHere) 'opened here',
  if (issue.linked) 'linked by you',
].join(' · ');
